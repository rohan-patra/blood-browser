# Browser profiles

`pkg/profile/table.blood` is made from [tls-client](https://github.com/bogdanfinn/tls-client), the submodule in
`third_party/tls-client`. Only the library's Chrome profiles are taken; `chrome` in `main.go` drops the other names.
The table is in the repository, so building needs neither Go nor the submodule.

## Take what is new

```sh
tools/profiles/update.sh           # the newest commit, and Chrome's newest build numbers
tools/profiles/update.sh v1.18.1   # a tag or commit, with the build numbers in the repository
tools/profiles/update.sh --allow-older v1.17.0   # the same, when it is older than the commit checked out
```

It refuses to take tls-client back to an older commit without `--allow-older`, and to start while the submodule
has changed or untracked files.

It works in a copy of the checkout: there it moves tls-client and the Go modules, writes the tables, lists what is
new, changed, gone or left out, runs the tests and holds every hello against the one tls-client sends. Only when all
of that passes does it move the submodule here and replace the files, so a run that fails or is interrupted leaves
both as they were. It needs Git, Go, Python and Blood, and commits nothing. A new version of Chrome needs no code:
it gets a name, and `chrome` moves to it when it is the newest.

Chrome's build numbers come from the Chrome for Testing index. `chrome-versions.json` is what the repository has
taken from it: only `update.sh` without a commit asks the server, and the change shows in the diff.

When tls-client is behind, `same` in `main.go` can name a release and the older one it equals. Measure first: the
ClientHello of several starts, and the SETTINGS, WINDOW_UPDATE and HEADERS priority of an HTTP/2 connection.

## When something is left out

A profile that `pkg/tls12` couldn't carry through is left out; the others still come in. The head of the table says why.

| It says | Do |
|---|---|
| the name isn't one `main.go` can read | A new kind of Chrome name: teach `version` in `main.go` to read it, or add it to `skipped`. |
| sends the extension 0x... | If its body is the same on every connection and servers don't answer it, add the code to `canExtend`. Otherwise write it in `pkg/tls12/look.blood` first. |
| key share, cipher suite or compression that is lacking | Implement it in `pkg/tls12`, then add it to the list in `main.go`. |
| ClientProfile has a new field | This stops the generator, as it may concern every profile. The message says what to do. |

What only a server's choice would need (a group it asks for in a retry, a signature, a TLS 1.2 suite) doesn't
leave a profile out: the hello stays the browser's, and a server that picks it gets a clear error. The generator
lists these in [docs/PROFILES.md](../../docs/PROFILES.md). When `pkg/tls12` learns one, add it to the lists in
`main.go`; `pkg/tls12/gap_tests.blood` fails when the two disagree.

`User-Agent` and `Sec-CH-UA` follow from the version. The order and values of the other request headers don't come from
tls-client: they are in `pkg/netio/browser.blood`, and need a look when a browser changes them.

## Files

- `update.sh`: all of the above.
- `generate.sh`: only writes the table, the list of what's unsupported and `versions.blood`, from the submodule and
  `chrome-versions.json`. `--check` fails when one is out of date; CI runs that. `./install.sh build` runs it with
  `--keep-edits`, which stops rather than write over edits that aren't committed to a file it would change;
  `KEEP_PROFILES=1 ./install.sh build` builds with the files as they are (`tests/buildtime/profiles.sh`).
- `versions.py`: adds the newest builds in the index to `chrome-versions.json`.
- `replace.sh`: puts new files in place for the two scripts above.
- `update_test.sh`: a failed or interrupted update changes nothing. Needs only Git and Python; CI runs it.
- `compare.py`: our hellos against tls-client's.
