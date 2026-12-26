// The TLS server of loopback.py: Go's crypto/tls with the hooks of hooks.go.in.
//
//	server -gen DIR          make the certificates
//	server -dir DIR [...]    serve on a port of its own choosing, printed first; then a line for each connection
package main

import (
	"bufio"
	"bytes"
	"compress/zlib"
	"crypto"
	"crypto/ecdsa"
	"crypto/elliptic"
	"crypto/mldsa"
	"crypto/rand"
	"crypto/sha256"
	"crypto/tls"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/asn1"
	"encoding/binary"
	"encoding/pem"
	"flag"
	"fmt"
	"io"
	"math/big"
	"net"
	"os"
	"strings"
	"time"

	"github.com/andybalholm/brotli"
	"github.com/klauspost/compress/zstd"
)

const host = "site.example.test"

var delegationUsage = pkix.Extension{Id: asn1.ObjectIdentifier{1, 3, 6, 1, 4, 1, 44363, 44}, Value: []byte{5, 0}}

func must[T any](v T, err error) T {
	if err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
	return v
}

func p256() *ecdsa.PrivateKey { return must(ecdsa.GenerateKey(elliptic.P256(), rand.Reader)) }

// generate writes NAME.pem and NAME.key for every leaf, and root.pem, which signed them all but "untrusted".
func generate(dir string) {
	serial := int64(0)
	write := func(name string, der []byte, key crypto.Signer) {
		os.WriteFile(dir+"/"+name+".pem", pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: der}), 0o600)
		if key != nil {
			k := must(x509.MarshalPKCS8PrivateKey(key))
			os.WriteFile(dir+"/"+name+".key", pem.EncodeToMemory(&pem.Block{Type: "PRIVATE KEY", Bytes: k}), 0o600)
		}
	}
	template := func(cn string) *x509.Certificate {
		serial++
		return &x509.Certificate{SerialNumber: big.NewInt(serial), Subject: pkix.Name{CommonName: cn},
			NotBefore: time.Now().Add(-time.Hour), NotAfter: time.Now().Add(30 * 24 * time.Hour), BasicConstraintsValid: true}
	}
	authority := func(name string) (*x509.Certificate, *ecdsa.PrivateKey) {
		t, key := template(name), p256()
		t.IsCA, t.KeyUsage = true, x509.KeyUsageCertSign|x509.KeyUsageCRLSign
		der := must(x509.CreateCertificate(rand.Reader, t, t, key.Public(), key))
		write(name, der, nil)
		return must(x509.ParseCertificate(der)), key
	}
	root, rootKey := authority("root")
	other, otherKey := authority("other")
	leaf := func(name string, key crypto.Signer, ca *x509.Certificate, caKey crypto.Signer, change func(*x509.Certificate)) {
		t := template(name)
		t.DNSNames = []string{host}
		t.KeyUsage, t.ExtKeyUsage = x509.KeyUsageDigitalSignature, []x509.ExtKeyUsage{x509.ExtKeyUsageServerAuth}
		change(t)
		write(name, must(x509.CreateCertificate(rand.Reader, t, ca, key.Public(), caKey)), key)
	}
	same := func(*x509.Certificate) {}
	delegating := func(usage x509.KeyUsage) func(*x509.Certificate) {
		return func(t *x509.Certificate) { t.KeyUsage, t.ExtraExtensions = usage, []pkix.Extension{delegationUsage} }
	}
	leaf("good", p256(), root, rootKey, same)
	leaf("wrong", p256(), root, rootKey, func(t *x509.Certificate) { t.DNSNames = []string{"other.example.test"} })
	leaf("untrusted", p256(), other, otherKey, same)
	leaf("delegating", p256(), root, rootKey, delegating(x509.KeyUsageDigitalSignature))
	leaf("delegating-no-usage", p256(), root, rootKey, delegating(0))
	leaf("delegating-bad-usage", p256(), root, rootKey, delegating(x509.KeyUsageKeyEncipherment))
	leaf("p521", must(ecdsa.GenerateKey(elliptic.P521(), rand.Reader)), root, rootKey, same)
	leaf("mldsa", must(mldsa.GenerateKey(mldsa.MLDSA44())), root, rootKey, same)
}

// certificate is a TLS 1.3 Certificate message; extensions are those of the leaf.
func certificate(chain [][]byte, extensions []byte) []byte {
	u24 := func(b []byte, n int) []byte { return append(b, byte(n>>16), byte(n>>8), byte(n)) }
	var list []byte
	for i, der := range chain {
		list = append(u24(list, len(der)), der...)
		var ext []byte
		if i == 0 {
			ext = extensions
		}
		list = append(binary.BigEndian.AppendUint16(list, uint16(len(ext))), ext...)
	}
	body := append(u24([]byte{0}, len(list)), list...)
	return append(u24([]byte{11}, len(body)), body...)
}

// compressed turns a Certificate message into CompressedCertificate (RFC 8879). declare, when not zero, is the
// length it claims; inflate zero bytes are packed in after the message.
func compressed(msg []byte, how string, declare, inflate int) []byte {
	body := msg[4:]
	whole := append(bytes.Clone(body), make([]byte, inflate)...)
	var out bytes.Buffer
	var w io.WriteCloser
	alg := map[string]uint16{"zlib": 1, "brotli": 2, "zstd": 3}[how]
	switch how {
	case "zlib":
		w = zlib.NewWriter(&out)
	case "brotli":
		w = brotli.NewWriter(&out)
	case "zstd":
		w = must(zstd.NewWriter(&out))
	}
	must(w.Write(whole))
	must(0, w.Close())
	if declare == 0 {
		declare = len(body)
	}
	packed := out.Bytes()
	u24 := func(b []byte, n int) []byte { return append(b, byte(n>>16), byte(n>>8), byte(n)) }
	m := u24(binary.BigEndian.AppendUint16(nil, alg), declare)
	m = append(u24(m, len(packed)), packed...)
	return append(u24([]byte{25}, len(m)), m...)
}

// delegate makes a delegated credential (RFC 9345) for leaf, as the leaf's certificate extension.
func delegate(leaf tls.Certificate, fault string) ([]byte, *ecdsa.PrivateKey) {
	key := p256()
	cert := must(x509.ParseCertificate(leaf.Certificate[0]))
	life := time.Since(cert.NotBefore) + 24*time.Hour
	switch fault {
	case "expired":
		life = time.Since(cert.NotBefore) - time.Minute
	case "long":
		life = time.Since(cert.NotBefore) + 8*24*time.Hour
	}
	spki := must(x509.MarshalPKIXPublicKey(key.Public()))
	cred := binary.BigEndian.AppendUint32(nil, uint32(life/time.Second))
	cred = binary.BigEndian.AppendUint16(cred, 0x0403)
	cred = append(cred, byte(len(spki)>>16), byte(len(spki)>>8), byte(len(spki)))
	cred = append(cred, spki...)
	cred = binary.BigEndian.AppendUint16(cred, 0x0403)
	signed := bytes.Repeat([]byte{0x20}, 64)
	signed = append(signed, "TLS, server delegated credentials\x00"...)
	signed = append(append(signed, leaf.Certificate[0]...), cred...)
	digest := sha256.Sum256(signed)
	sig := must(leaf.PrivateKey.(*ecdsa.PrivateKey).Sign(rand.Reader, digest[:], crypto.SHA256))
	if fault == "signature" {
		sig[len(sig)-1] ^= 1
	}
	cred = append(binary.BigEndian.AppendUint16(cred, uint16(len(sig))), sig...)
	ext := binary.BigEndian.AppendUint16(nil, 34)
	return append(binary.BigEndian.AppendUint16(ext, uint16(len(cred))), cred...), key
}

func main() {
	gen := flag.String("gen", "", "make the certificates in this directory")
	dir := flag.String("dir", ".", "where the certificates are")
	name := flag.String("cert", "good", "the leaf to present")
	groups := flag.String("groups", "", "the only groups to accept: x25519,p256,p384,p521,mlkem")
	only12 := flag.Bool("tls12", false, "TLS 1.2 at most")
	compress := flag.String("compress", "", "send the certificate compressed: zlib, brotli or zstd")
	declare := flag.Int("declare", 0, "the length a compressed certificate claims")
	inflate := flag.Int("inflate", 0, "zero bytes packed after a compressed certificate")
	corrupt := flag.Bool("corrupt", false, "corrupt the ML-KEM ciphertext")
	alps := flag.Bool("alps", false, "negotiate ALPS")
	credential := flag.String("credential", "", "use a delegated credential: valid, expired, long or signature")
	flag.Parse()
	if *gen != "" {
		generate(*gen)
		return
	}

	leaf := must(tls.LoadX509KeyPair(*dir+"/"+*name+".pem", *dir+"/"+*name+".key"))
	config := &tls.Config{Certificates: []tls.Certificate{leaf}, NextProtos: []string{"h2", "http/1.1"}}
	if *only12 {
		config.MaxVersion = tls.VersionTLS12
	}
	for _, g := range strings.FieldsFunc(*groups, func(r rune) bool { return r == ',' }) {
		id, ok := map[string]tls.CurveID{"x25519": tls.X25519, "p256": tls.CurveP256, "p384": tls.CurveP384,
			"p521": tls.CurveP521, "mlkem": tls.X25519MLKEM768}[g]
		if !ok {
			must(0, fmt.Errorf("no group %q", g))
		}
		config.CurvePreferences = append(config.CurvePreferences, id)
	}
	var ext []byte
	if *credential != "" {
		var key *ecdsa.PrivateKey
		ext, key = delegate(leaf, *credential)
		tls.TestHooks.Signer, tls.TestHooks.SignerScheme = key, tls.ECDSAWithP256AndSHA256
	}
	if *credential != "" || *compress != "" {
		tls.TestHooks.Certificate = func(msg []byte) []byte {
			if ext != nil {
				msg = certificate(leaf.Certificate, ext)
			}
			if *compress != "" {
				msg = compressed(msg, *compress, *declare, *inflate)
			}
			return msg
		}
	}
	tls.TestHooks.Corrupt = *corrupt
	answered := ""
	if *alps {
		tls.TestHooks.Settings = []byte("test settings")
		tls.TestHooks.ALPS = func(code uint16, answer []byte) { answered = fmt.Sprintf("%04x:%x", code, answer) }
	}

	l := must(net.Listen("tcp", "127.0.0.1:0"))
	fmt.Println(l.Addr().(*net.TCPAddr).Port)
	// One at a time: the probe's connections come one after another, and ALPS writes to `answered`.
	for {
		raw := must(l.Accept())
		raw.SetDeadline(time.Now().Add(10 * time.Second))
		answered = ""
		c := tls.Server(raw, config)
		err := c.Handshake()
		if err == nil {
			r := bufio.NewReader(c)
			for {
				var line string
				if line, err = r.ReadString('\n'); err != nil || line == "\r\n" {
					break
				}
			}
			if err == nil {
				_, err = io.WriteString(c, "HTTP/1.1 200 OK\r\nContent-Length: 2\r\nConnection: close\r\n\r\nok")
			}
		}
		s := c.ConnectionState()
		fmt.Printf("group=%s hrr=%t resumed=%t alps=%s err=%q\n", s.CurveID, s.HelloRetryRequest, s.DidResume, answered, fmt.Sprint(err))
		c.Close()
	}
}
