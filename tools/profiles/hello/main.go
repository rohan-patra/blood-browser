// Command hello prints the ClientHello that tls-client sends for each profile named on the command
// line, as "NAME HEX". tools/profiles/compare.py holds ours against it.
package main

import (
	"encoding/hex"
	"fmt"
	"io"
	"net"
	"os"

	"github.com/bogdanfinn/tls-client/profiles"
	tls "github.com/bogdanfinn/utls"
)

func main() {
	for _, name := range os.Args[1:] {
		p, ok := profiles.MappedTLSClients[name]
		if !ok {
			// Profiles that tls-client only has with a session.
			p, ok = profiles.MappedTLSClients[name+"_PSK"]
		}
		if !ok {
			fmt.Fprintln(os.Stderr, "hello: tls-client has no", name)
			os.Exit(1)
		}
		record, err := capture(p)
		if err != nil {
			fmt.Fprintf(os.Stderr, "hello: %s: %v\n", name, err)
			os.Exit(1)
		}
		fmt.Println(name, hex.EncodeToString(record))
	}
}

func capture(p profiles.ClientProfile) ([]byte, error) {
	ours, theirs := net.Pipe()
	defer theirs.Close()
	failed := make(chan error, 1)
	go func() {
		config := &tls.Config{ServerName: "localhost", InsecureSkipVerify: true, OmitEmptyPsk: true}
		conn := tls.UClient(ours, config, p.GetClientHelloId(), false, false, false)
		failed <- conn.Handshake()
		ours.Close()
	}()
	head := make([]byte, 5)
	if _, err := io.ReadFull(theirs, head); err != nil {
		return nil, fmt.Errorf("no hello: %w", <-failed)
	}
	body := make([]byte, int(head[3])<<8|int(head[4]))
	if _, err := io.ReadFull(theirs, body); err != nil {
		return nil, err
	}
	return append(head, body...), nil
}
