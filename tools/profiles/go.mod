module blood-browser/tools/profiles

go 1.27

require (
	github.com/bogdanfinn/fhttp v0.7.4
	github.com/bogdanfinn/tls-client v0.0.0
	github.com/bogdanfinn/utls v1.8.3-barnius
)

require (
	github.com/andybalholm/brotli v1.2.7 // indirect
	github.com/klauspost/compress v1.20.1 // indirect
	github.com/molecule-man/go-brrr v1.2.0 // indirect
	golang.org/x/crypto v0.57.0 // indirect
	golang.org/x/net v0.59.0 // indirect
	golang.org/x/sys v0.48.0 // indirect
	golang.org/x/text v0.42.0 // indirect
)

replace github.com/bogdanfinn/tls-client => ../../third_party/tls-client
