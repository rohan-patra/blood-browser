# Connection profiles

A profile makes a session look like one release of Chrome, Brave, Firefox or
Safari to the server it talks to, and gives the page the same names. It is
off unless you choose one. Without it nothing changes: the browser says what
it is.

## Choose one

`blood-browser profiles` lists the names, one per line; `--json` adds the
family, version and `User-Agent` of each. A family alone (`chrome`, `brave`,
`firefox`, `safari`, `safari_ios`) is its newest release, so it moves when the
table is updated. Write the full name, such as `firefox_148`, to pin one.
`none` or an empty value means our own identity. An unknown name is an error.

| Where | How |
|---|---|
| Any command that loads pages, and `serve` | `--profile chrome` |
| The default for all of them | `BLOOD_PROFILE=chrome` (`--profile` wins, `none` too) |
| HTTP API and jobs | `"profile":"firefox"` in the body or `&profile=firefox` in the query; `GET /v1/profiles` lists them |
| DevTools | The server's `--profile`; `Target.createBrowserContext` with `bloodProfile`; `Blood.setProfile {profile}`; `Blood.getProfiles` |
| WebDriver | The capability `blood:profile` |
| WebDriver BiDi | `blood:profile` in the session's capabilities or in `browser.createUserContext` |
| MCP and the agent | `--profile`, or the `profile` argument of `goto`, `search` or `tabs` |

```sh
blood-browser markdown https://example.com --profile firefox
BLOOD_PROFILE=safari_27_2 blood-browser serve --cdp
```

What a request, session or context asks for wins over the server's default.

- `Blood.setProfile` takes effect at the page's **next navigation**, because
  the document shown has already seen the old names. It applies to that page.
  Its popups get the browser context's profile, and its history is dropped.
- An MCP or agent tool call can set the profile only while the browser has no
  tab, usually on the first call. One browser doesn't mix identities that a
  site could link.
- A user agent you set (`--user-agent`, `user_agent`, DevTools overrides) wins
  over the profile's, both in the header and in `navigator.userAgent`. The TLS
  and HTTP/2 behaviour stays the profile's. The profile's client hints are not
  sent with another agent, so the two don't contradict each other; give your
  own client hints if you want some.

## What it covers

- **TLS:** the ClientHello of that release: cipher suites, extensions and their
  order (shuffled per connection where Chrome shuffles), GREASE, groups, key
  shares, signature algorithms, certificate compression, and a placeholder
  Encrypted ClientHello.
- **HTTP/2:** settings and their order, window update, priority frames, the
  priority of requests, pseudo header order and header compression.
- **Request headers:** `User-Agent`, `Accept`, `Accept-Encoding`, `Priority`,
  [client hints](#client-hints) (Chrome and Brave only), `Sec-GPC` (Brave),
  and the order of headers, also for WebSocket upgrades.
- **The page:** `navigator.userAgent`, `appVersion`, `platform`, `vendor`,
  `productSub`, `oscpu` and `buildID` (Firefox only), `userAgentData` (Chrome
  and Brave only) and `window.chrome` (Chrome and Brave). The same in frames
  and workers.
- **PDF viewer:** the desktop profiles report one, as the HTML standard
  describes it: `navigator.pdfViewerEnabled`, five `plugins` and two
  `mimeTypes`. No PDF is shown, so a page that embeds one instead of linking
  it shows nothing. `safari_ios` and no profile report no viewer.

TLS, HTTP/2 and the names come from
[tls-client](https://github.com/bogdanfinn/tls-client) (see
[THIRD-PARTY](../THIRD-PARTY.md)). Header order and values are ours
(`pkg/netio/browser.blood`): from captures for Chrome, from public knowledge
for the others, so expect them to be less exact there.

## Client hints

Chrome and Brave profiles answer client hints as Chromium does. Firefox, Safari
and no profile send none. Headers, order and rules were measured on Chrome 159
on Linux.

- **Asked for:** `Accept-CH` of a secure top-level navigation is remembered for
  its origin. A later one replaces it, an empty one or `Clear-Site-Data`
  (`"cache"`, `"cookies"`, `"clientHints"`, `"*"`) forgets it. `<meta
  http-equiv="accept-ch">` counts for that document's own requests and isn't
  remembered. `Critical-CH` repeats the navigation once.
- **Who gets them:** the document's own origin. Other origins get `Sec-CH-UA`,
  `-Mobile` and `-Platform`, and what `Permissions-Policy: ch-ua-*` (and the
  other `ch-*` features) or `<meta http-equiv="delegate-ch">` hands them.
- **Values:** what the page's scripts read, from the same place:
  `userAgentData`, the viewport, `devicePixelRatio`, `deviceMemory`,
  `navigator.connection` and the `prefers-*` media features. `Width` is sent
  for images with `sizes`.
- **Remembered for:** as long as the page's I/O thread lives, like its HTTP
  cache. Service sessions carry it to their next job.

Where this differs from Chrome:

- `Device-Memory` is `navigator.deviceMemory`, always 8. Chrome 159 says what
  the machine has, up to 32.
- What origins asked for isn't shared between DevTools tabs, and the command
  line's cookie jar doesn't keep it. Chrome keeps it in the browser profile.
- `Save-Data` is never sent. `Downlink`, `RTT` and `ECT` aren't measured: they
  describe a good network unless one is emulated.
- An `<iframe allow="ch-…">` delegates nothing.
- A `delegate-ch` element added by script counts; in Chrome only the parser's
  does.
- Navigations answered by a service worker, or redirected under DevTools
  request interception, don't carry hints the same way. After a redirect, the
  `Critical-CH` repeat keeps the shortened `Referer`.

Brave and older Chrome releases are assumed to behave like Chrome 159.

## What it doesn't cover

A profile is about the connection and the names. **Page script can still tell
this browser from the one it names.** These stay ours:

- canvas, WebGL, audio and video;
- fonts, text measurement and layout;
- the JavaScript engine and which web APIs exist, apart from those listed
  above. A Firefox or Safari profile still has APIs that only Chrome has;
- screen, viewport and input. `safari_ios` doesn't turn on a small screen or
  touch; set those yourself;
- `navigator.webdriver`, which a profile doesn't change;
- HTTP/3, which we don't speak;
- the operating system: Chrome, Brave and Firefox profiles name Linux or macOS
  after the machine the browser was built for. Safari is always macOS or iOS.

A profile doesn't get you past a site's bot detection by itself, and using one
doesn't change what a site permits.

## Offered but not supported

A hello is the browser's own, so some of them offer more than this client can
do. A server that picks one of these gets no connection: the handshake fails at
once with an error that says which kind of thing is missing. Nothing is checked
less strictly, and we don't fall back to another hello. `--profile none` offers
only what we support.

The missing cipher suites use CBC, 3DES or finite field Diffie-Hellman.
Neither a P-521 nor an ML-DSA certificate can be verified, with or without a
profile. Some older profiles also offer TLS 1.1 and 1.0, which we refuse.

<!-- generated by tools/profiles: begin -->

| Profiles | Groups | Signatures | Cipher suites | Delegated credential keys |
|---|---|---|---|---|
| `chrome_103` `chrome_104` `chrome_105` `chrome_106` `chrome_107` `chrome_108` `chrome_109` `chrome_110` `chrome_111` `chrome_112` `chrome_116` `chrome_117` `chrome_120` `chrome_130` `chrome_131` `chrome_133` `chrome_144` `chrome_146` `brave_146` | none | none | 0xc013 0xc014 0x002f 0x0035 | none |
| `chrome_150` `chrome_152` `chrome_154` | none | 0x0904 0x0905 0x0906 | 0xc013 0xc014 0x002f 0x0035 | none |
| `firefox_102` `firefox_104` `firefox_105` `firefox_106` `firefox_108` `firefox_110` `firefox_117` `firefox_120` `firefox_123` `firefox_132` `firefox_133` `firefox_135` `firefox_146` | 0x0100 0x0101 | 0x0603 0x0203 0x0201 | 0xc00a 0xc009 0xc013 0xc014 0x002f 0x0035 | 0x0603 0x0203 |
| `firefox_147` | 0x0100 0x0101 | 0x0603 0x0201 | 0xc00a 0xc009 0xc013 0xc014 0x002f 0x0035 | 0x0603 |
| `firefox_148` | 0x0100 0x0101 | 0x0603 0x0203 0x0201 | 0xc00a 0xc009 0xc013 0xc014 0x0033 0x0039 0x002f 0x0035 | 0x0603 0x0203 |
| `safari_15_6_1` `safari_16_0` `safari_ios_15_5` `safari_ios_15_6` `safari_ios_16_0` `safari_ios_17_0` `safari_ios_18_0` | none | 0x0203 0x0201 | 0xc00a 0xc009 0xc014 0xc013 0x0035 0x002f 0xc008 0xc012 0x000a | none |
| `safari_27_2` `safari_ios_18_5` `safari_ios_26_0` | none | 0x0201 | 0xc00a 0xc009 0xc014 0xc013 0x0035 0x002f 0xc008 0xc012 0x000a | none |

- Groups: `0x0100` ffdhe2048, `0x0101` ffdhe3072.
- Signatures: `0x0201` rsa_pkcs1_sha1, `0x0203` ecdsa_sha1, `0x0603` ecdsa_secp521r1_sha512, `0x0904` mldsa44, `0x0905` mldsa65, `0x0906` mldsa87.
- Suites: `0x000a` RSA_3DES_EDE_CBC_SHA, `0x002f` RSA_AES_128_CBC_SHA, `0x0033` DHE_RSA_AES_128_CBC_SHA, `0x0035` RSA_AES_256_CBC_SHA, `0x0039` DHE_RSA_AES_256_CBC_SHA, `0xc008` ECDHE_ECDSA_3DES_EDE_CBC_SHA, `0xc009` ECDHE_ECDSA_AES_128_CBC_SHA, `0xc00a` ECDHE_ECDSA_AES_256_CBC_SHA, `0xc012` ECDHE_RSA_3DES_EDE_CBC_SHA, `0xc013` ECDHE_RSA_AES_128_CBC_SHA, `0xc014` ECDHE_RSA_AES_256_CBC_SHA.

<!-- generated by tools/profiles: end -->

## Update the profiles

`pkg/profile/table.blood` is generated from the `third_party/tls-client`
submodule. To take newer releases:

```sh
tools/profiles/update.sh          # needs Go 1.27 or later; --help for more
./install.sh build
```

It regenerates the table in a copy of the checkout, lists what changed and runs
the tests, and only then moves the submodule and replaces the files; it commits
nothing. A profile that needs something the browser can't do
yet is left out, with the reason at the head of the table. See
[tools/profiles](../tools/profiles/README.md). `tools/profiles/generate.sh
--check` fails when the table, or the list above, doesn't match the submodule.
Check the header values in `pkg/netio/browser.blood` when a browser changes
them, since they don't come from tls-client.
