#!/usr/bin/env python3
"""Try the tls12 probe, under browser profiles, against Go's crypto/tls: a second implementation of TLS that
has X25519MLKEM768, on loopback. Usage: loopback.py PROBE [-v] [-k TEXT]

matrix.py covers suites and certificates with no profile. This covers what a profile negotiates: the hybrid key
exchange, hello retry, compressed certificates, ALPS, delegated credentials, resumption, and certificates that
must be refused.

Needs Go 1.27 and, the first time, its two modules. The server is built here: what crypto/tls lacks (compressed
certificates, ALPS, delegated credentials, a corrupted ciphertext) is patched into a copy of it, see PATCHES.
"""
import json, os, re, subprocess, sys, tempfile, threading
from concurrent.futures import ThreadPoolExecutor

PROBE = os.path.abspath(sys.argv[1])
VERBOSE = "-v" in sys.argv
ONLY = sys.argv[sys.argv.index("-k") + 1] if "-k" in sys.argv else ""
HERE = os.path.dirname(os.path.abspath(__file__))
_temp = tempfile.TemporaryDirectory(prefix="tls12-loopback-")
D = _temp.name
HOST = "site.example.test"
# One profile of each family, and none.
FAMILIES = ["none", "chrome_154", "brave_146", "firefox_148", "safari_27_2", "safari_ios_26_0"]

# (text in crypto/tls/handshake_server_tls13.go, what replaces it). Each must be there exactly once.
PATCHES = [
    ("\techContext      *echServerContext\n}", "\techContext      *echServerContext\n\talps            uint16\n}"),
    ('\t\treturn errors.New("tls: invalid client key share")\n\t}\n',
     '\t\treturn errors.New("tls: invalid client key share")\n\t}\n'
     "\tif TestHooks.Corrupt && selectedGroup == X25519MLKEM768 {\n\t\ths.hello.serverShare.data[0] ^= 1\n\t}\n"),
    ("\tif _, err := hs.c.writeHandshakeRecord(encryptedExtensions, hs.transcript); err != nil {",
     """\tvar params handshakeMessage = encryptedExtensions
\tif TestHooks.Settings != nil && c.clientProtocol == "h2" {
\t\tfor _, e := range hs.clientHello.extensions {
\t\t\tif e == 0x44cd || e == 0x4469 {
\t\t\t\ths.alps = e
\t\t\t}
\t\t}
\t}
\tif hs.alps != 0 {
\t\tdata, err := encryptedExtensions.marshal()
\t\tif err != nil {
\t\t\treturn err
\t\t}
\t\tdata = append(data, byte(hs.alps>>8), byte(hs.alps), 0, byte(len(TestHooks.Settings)))
\t\tdata = append(data, TestHooks.Settings...)
\t\tn, ext := len(data)-4, len(data)-6
\t\tcopy(data[1:], []byte{byte(n >> 16), byte(n >> 8), byte(n), byte(ext >> 8), byte(ext)})
\t\tparams = rawMessage(data)
\t}
\tif _, err := hs.c.writeHandshakeRecord(params, hs.transcript); err != nil {"""),
    ("\tif _, err := hs.c.writeHandshakeRecord(certMsg, hs.transcript); err != nil {",
     """\tvar sent handshakeMessage = certMsg
\tif TestHooks.Certificate != nil {
\t\tdata, err := certMsg.marshal()
\t\tif err != nil {
\t\t\treturn err
\t\t}
\t\tsent = rawMessage(TestHooks.Certificate(data))
\t}
\tsigner := hs.cert.PrivateKey
\tif TestHooks.Signer != nil {
\t\tsigner, hs.sigAlg = TestHooks.Signer, TestHooks.SignerScheme
\t}
\tif _, err := hs.c.writeHandshakeRecord(sent, hs.transcript); err != nil {"""),
    ("crypto.SignMessage(hs.cert.PrivateKey.(crypto.Signer),", "crypto.SignMessage(signer.(crypto.Signer),"),
    # With ALPS the client sends its settings before Finished, so the tickets wait for them.
    ("\tif !hs.requestClientCert() {\n\t\tif err := hs.sendSessionTickets()",
     "\tif !hs.requestClientCert() && hs.alps == 0 {\n\t\tif err := hs.sendSessionTickets()"),
    ("\t// finishedMsg is not included in the transcript.\n",
     """\tif hs.alps != 0 {
\t\tif err := c.readHandshakeBytes(4); err != nil {
\t\t\treturn err
\t\t}
\t\thead := c.hand.Bytes()
\t\tn := int(head[1])<<16 | int(head[2])<<8 | int(head[3])
\t\tif err := c.readHandshakeBytes(4 + n); err != nil {
\t\t\treturn err
\t\t}
\t\tdata := append([]byte(nil), c.hand.Next(4+n)...)
\t\tif data[0] != typeEncryptedExtensions {
\t\t\tc.sendAlert(alertUnexpectedMessage)
\t\t\treturn errors.New("tls: no client settings")
\t\t}
\t\tTestHooks.ALPS(hs.alps, data[4:])
\t\ths.transcript.Write(data)
\t\tif err := hs.sendSessionTickets(); err != nil {
\t\t\treturn err
\t\t}
\t}
\t// finishedMsg is not included in the transcript.
"""),
]


def sh(*a, **k):
    k.setdefault("cwd", D)
    r = subprocess.run(a, capture_output=True, text=True, timeout=600, **k)
    if r.returncode:
        sys.exit(f"{' '.join(a)}\n{r.stderr}")
    return r.stdout


def build():
    src = os.path.join(sh("go", "env", "GOROOT", cwd=HERE).strip(), "src", "crypto", "tls")
    text = open(os.path.join(src, "handshake_server_tls13.go")).read()
    for old, new in PATCHES:
        if text.count(old) != 1:
            sys.exit(f"this Go's crypto/tls doesn't match a patch ({text.count(old)} places): {old!r}")
        text = text.replace(old, new)
    patched = os.path.join(D, "handshake_server_tls13.go")
    open(patched, "w").write(text)
    overlay = {"Replace": {os.path.join(src, "handshake_server_tls13.go"): patched,
                           os.path.join(src, "loopback_hooks.go"): os.path.join(HERE, "loopback", "hooks.go.in")}}
    open(f"{D}/overlay.json", "w").write(json.dumps(overlay))
    sh("go", "build", f"-overlay={D}/overlay.json", "-o", f"{D}/server", ".", cwd=os.path.join(HERE, "loopback"))


def run(server, probe, profile, expected):
    """One server, one probe run. Returns the probe's lines, the server's lines, and the probe's peak KiB."""
    s = subprocess.Popen([f"{D}/server", "-dir", D, *server], stdout=subprocess.PIPE, text=True)
    try:
        port = s.stdout.readline().strip()
        args = [PROBE, HOST, port, "--connect", "127.0.0.1", "--ca", f"{D}/root.pem", "--get", "/"]
        if profile != "none":
            args += ["--profile", profile]
        if "--alpn" not in probe:
            args += ["--alpn", "http/1.1"]
        with open(f"{D}/probe-{s.pid}", "w+") as out:
            p = subprocess.Popen(args + probe, stdout=out, stderr=subprocess.STDOUT)
            _, status, use = os.wait4(p.pid, 0)
            p.returncode = os.waitstatus_to_exitcode(status)
            out.seek(0)
            client = out.read().splitlines()
        # The server says what happened after the probe may already have left.
        timer = threading.Timer(15, s.kill)
        timer.start()
        seen = [s.stdout.readline().rstrip("\n") for _ in range(expected)]
        timer.cancel()
    finally:
        s.terminate()
        seen += s.communicate(timeout=30)[0].splitlines()
    return client, seen, use.ru_maxrss


CASES = []


def case(name, server, probe=[], profile="chrome_154", want=[], saw=[], most=None):
    """want and saw: one regular expression for each line of the probe's and the server's output."""
    CASES.append((name, server, probe, profile, want, saw, most))


OK = "^ok=yes .*version=Version.Tls13 "
for f in FAMILIES:
    hybrid = f in ("chrome_154", "brave_146", "firefox_148", "safari_27_2", "safari_ios_26_0")
    group, named = ("X25519MLKEM768", "X25519MLKEM768") if hybrid else ("x25519", "X25519")
    case(f"handshake {f}", [], profile=f, want=[OK + f".*group={group} "], saw=[f'group={named} hrr=false .*err="<nil>"'])
    case(f"retry to P-384 {f}", ["-groups", "p384"], profile=f, want=[OK + ".*group=secp384r1 "],
         saw=['group=CurveP384 hrr=true .*err="<nil>"'])
    for version, extra in (("1.3", []), ("1.2", ["-tls12"])):
        case(f"wrong host {version} {f}", ["-cert", "wrong", *extra], profile=f, want=["^ok=no .*kind=ErrorKind.WrongHost "])
        case(f"untrusted {version} {f}", ["-cert", "untrusted", *extra], profile=f, want=["^ok=no .*kind=ErrorKind.UnknownIssuer "])

# Chrome offers neither a P-521 key share nor P-521 signatures; Firefox offers both and only the first is here.
case("retry to P-521 chrome_154", ["-groups", "p521"], want=["^ok=no "])
case("P-521 certificate chrome_154", ["-cert", "p521"], want=["^ok=no .*kind=ErrorKind.Unsupported "])
case("retry to P-521 firefox_148", ["-groups", "p521"], profile="firefox_148", want=[OK + ".*group=secp521r1 "])
case("P-521 certificate firefox_148", ["-cert", "p521"], profile="firefox_148",
     want=["^ok=no .*kind=ErrorKind.BadCertificate "])
case("ML-DSA certificate", ["-cert", "mldsa"], want=["^ok=no .*kind=ErrorKind.BadCertificate "])
case("corrupted ML-KEM ciphertext", ["-corrupt"], want=["^ok=no .*kind=ErrorKind.Protocol .*integrity check"])

for f, algs in (("chrome_154", ["brotli"]), ("firefox_148", ["zlib", "brotli", "zstd"]), ("safari_27_2", ["zlib"])):
    for alg in algs:
        case(f"compressed certificate {alg} {f}", ["-compress", alg], profile=f, want=[OK], saw=['err="<nil>"'])
        case(f"compressed wrong host {alg} {f}", ["-compress", alg, "-cert", "wrong"], profile=f,
             want=["^ok=no .*kind=ErrorKind.WrongHost "])
        # 32 MiB packed into a few tens of KiB: refused for being more than it said, without being unpacked.
        case(f"compressed bomb {alg} {f}", ["-compress", alg, "-inflate", str(32 << 20)], profile=f,
             want=["^ok=no .*can't be unpacked"], most=24 * 1024)
        case(f"compressed claims 16 MiB {alg} {f}", ["-compress", alg, "-declare", str((1 << 24) - 1)], profile=f,
             want=["^ok=no .*certificate is too long"], most=24 * 1024)

# The code for ALPS changed from 4469 to 44cd in Chrome 133.
for f, code in (("chrome_154", "44cd"), ("brave_146", "44cd"), ("chrome_131", "4469")):
    case(f"ALPS {f}", ["-alps"], ["--alpn", "h2,http/1.1", "--times", "2"], profile=f,
         want=[OK + ".*alpn=h2 resumed=false", OK + ".*alpn=h2 resumed=true"],
         saw=[f'alps={code}:0004{code}0000 err="<nil>"'] * 2)

DC = "firefox_148"
case("delegated credential", ["-cert", "delegating", "-credential", "valid"], profile=DC, want=[OK], saw=['err="<nil>"'])
for name, cert, credential in (("without DelegationUsage", "good", "valid"),
                               ("from a certificate with no keyUsage", "delegating-no-usage", "valid"),
                               ("from a certificate without digitalSignature", "delegating-bad-usage", "valid"),
                               ("expired", "delegating", "expired"), ("valid too long", "delegating", "long"),
                               ("badly signed", "delegating", "signature")):
    case(f"delegated credential {name}", ["-cert", cert, "-credential", credential], profile=DC, want=["^ok=no "])
case("delegated credential not offered", ["-cert", "delegating", "-credential", "valid"], want=["^ok=no "])

YES, NO = [OK + ".*resumed=true"], [OK + ".*resumed=false"]
for f, then in (("chrome_154", "firefox_148"), ("firefox_148", "safari_27_2"), ("safari_27_2", "chrome_154")):
    case(f"resumption {f} then {then}", [], ["--times", "4", "--then", then], profile=f,
         want=NO + YES + NO + YES, saw=["resumed=false", "resumed=true", "resumed=false", "resumed=true"])


def judge(c):
    name, server, probe, profile, want, saw, most = c
    client, seen, peak = run(server, probe, profile, len(saw))
    wrong = None
    for what, lines, patterns in (("probe", client, want), ("server", seen, saw)):
        if patterns and (len(lines) != len(patterns) or not all(map(re.search, patterns, lines))):
            wrong = f"{what} wanted {patterns}"
    if most and peak > most:
        wrong = f"probe peaked at {peak} KiB, over {most}"
    return name, wrong, client, seen, peak


build()
sh(f"{D}/server", "-gen", D)
chosen = [c for c in CASES if ONLY in c[0]]
with ThreadPoolExecutor(6) as pool:
    results = list(pool.map(judge, chosen))
failed = 0
for name, wrong, client, seen, peak in results:
    failed += wrong is not None
    if wrong or VERBOSE:
        print(f"{'FAIL' if wrong else 'ok  '} {name}" + (f": {wrong}" if wrong else "") + f" ({peak} KiB)")
        print("".join(f"      probe  {l}\n" for l in client) + "".join(f"      server {l}\n" for l in seen), end="")
print(f"{len(results) - failed} passed, {failed} failed")
sys.exit(1 if failed else 0)
