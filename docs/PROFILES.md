# Connection profiles

A profile makes a session look like one release of Chrome to the server it
talks to, and gives the page the same names. It is off unless you choose one.
Without it nothing changes: the browser says what it is.

## Choose one

`blood-browser profiles` lists the names, one per line; `--json` adds the
version and `User-Agent` of each. `chrome` alone is the newest release, so it
moves when the table is updated. Write the full name, such as `chrome_133`, to
pin one. `none` or an empty value means our own identity. An unknown name is an
error.

| Where | How |
|---|---|
| Any command that loads pages, and `serve` | `--profile chrome` |
| The default for all of them | `BLOOD_PROFILE=chrome` (`--profile` wins, `none` too) |
| HTTP API and jobs | `"profile":"chrome"` in the body or `&profile=chrome` in the query; `GET /v1/profiles` lists them |
| DevTools | The server's `--profile`; `Target.createBrowserContext` with `bloodProfile`; `Blood.setProfile {profile}`; `Blood.getProfiles` |
| WebDriver | The capability `blood:profile` |
| WebDriver BiDi | `blood:profile` in the session's capabilities or in `browser.createUserContext`; only the latter in a [shared browser](WEBDRIVER.md#connection-profile) |
| MCP and the agent | `--profile`, or the `profile` argument of `goto`, `search` or `tabs` |

```sh
blood-browser markdown https://example.com --profile chrome
BLOOD_PROFILE=chrome_133 blood-browser serve --cdp
```

What a request, session or context asks for wins over the server's default.
Wherever a name is given (`profile`, `bloodProfile`, `blood:profile`) it is a
string; `null` is the same as leaving it out, and anything else is an error.

- `Blood.setProfile` takes effect when the page's **next document** replaces the
  one shown, because that one has already seen the old names. The request for
  the new document is already made as the new profile. A navigation that keeps
  the old document (204, a download, a failure) keeps its profile, and the
  change waits. It applies to that page, and its history is dropped. Popups get
  their opener's profile. The page then has the window and time zone of one that
  started with that profile, apart from what a client sized or set.
- An MCP or agent tool call can set the profile only while the browser has no
  tab, usually on the first call. One browser doesn't mix identities that a
  site could link.
- A user agent you set (`--user-agent`, `user_agent`, DevTools overrides) wins
  over the profile's, both in the header and in `navigator.userAgent`. The TLS
  and HTTP/2 behaviour stays the profile's. The profile's client hints are not
  sent with another agent, so the two don't contradict each other; give your
  own client hints if you want some.

## State is kept per profile

A site that sets a cookie under one name and reads it under another knows they
are the same visitor. So each profile of a browser context, named HTTP session,
`--cookie-jar` file or user data directory has its own:

- cookies;
- HTTP cache and CORS preflight permissions;
- open connections and TLS session tickets;
- what origins asked for with `Accept-CH`;
- `localStorage`, `sessionStorage`, IndexedDB, Cache Storage and service
  workers.

Switching back to an earlier profile finds what it left. **After a switch you
are logged out** wherever the new profile wasn't logged in before: log in
again. To carry cookies over on purpose, read them before the switch and set
them once the new document is there.

Cookies a client sets, reads or clears are those of the profile current at
that moment: the page's for a command to a page, and for one to the browser
the profile a page of the context last took. Clearing clears that profile
only. State saved before there were profiles loads as that of no profile, also
when the server now runs with `--profile`. A family name such as `chrome`
means a newer release after an update, which starts empty: pin the full name
to keep a login.

Not kept apart, so a site can still link two profiles by them:

- the DNS cache and fetched intermediate certificates;
- `window.name` and the session history of a popup (addresses and
  `history.state`);
- headers and other overrides a client set on the page;
- what you carry over yourself.

Windows that share their opener's process (`window.open`) also share its
network identity: a change in one of them changes it for all.

## What it covers

- **TLS:** the ClientHello of that release: cipher suites, extensions and their
  order (shuffled per connection where Chrome shuffles), GREASE, groups, key
  shares, signature algorithms, certificate compression, and a placeholder
  Encrypted ClientHello.
- **HTTP/2:** settings and their order, window update, the priority of
  requests, pseudo header order and header compression.
- **Request headers:** `User-Agent`, `Accept`, `Accept-Encoding`, `Priority`,
  [client hints](#client-hints) and the order of headers, also for WebSocket
  upgrades.
- **The page:** `navigator.userAgent`, `appVersion`, `platform`, `vendor`,
  `userAgentData` and `window.chrome`, and no `oscpu`. The same in frames and
  workers.
- **PDF viewer:** a profile reports one, as the HTML standard describes it:
  `navigator.pdfViewerEnabled`, five `plugins` and two `mimeTypes`. No PDF is
  shown, so a page that embeds one instead of linking it shows nothing. Without
  a profile there is no viewer.
- **Under automation:** `navigator.webdriver` is `false` under CDP, WebDriver
  and BiDi, unless a client asks for it with
  `Emulation.setAutomationOverride`. A window nobody sized is 1280x900 at 10,10 on a 1920x1080 screen
  (a later window a CDP client creates is 10,10 on from the newest one open, as in Chrome)
  (the screen keeps a 40-pixel bottom panel out of `availHeight`, until a client
  names a screen or emulates one)
  (`eval`, `render` and the other commands give their page its 1280x813 inside),
  and a size a client names (`--window-size`, window bounds, a window rect) is
  the outer one, with Chrome's 87-pixel toolbar inside it unless it is
  fullscreen; a viewport you set is exact, and the window reported around one
  that doesn't fit grows to hold it. Playwright sets 1280x720 itself unless told
  otherwise, so pass `viewport: null`, or a size of your own, to `newContext`.
  A popup a page opens with a width and a height is where `left` and `top`
  put it (0 for one left out); any other popup is the browser window again,
  10,10 further on. Both stay on the screen.
  `TZ` names the time zone at startup, as in Chrome; unset or unknown is UTC.

TLS and HTTP/2 come from
[tls-client](https://github.com/bogdanfinn/tls-client) (see
[THIRD-PARTY](../THIRD-PARTY.md)). Header order and values are ours
(`pkg/netio/browser.blood`), from captures of Chrome.

## Client hints

A profile answers client hints as Chrome does. Without one none are sent.
Headers, order and rules were measured on Chrome 159 on Linux.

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
  for images with `sizes`. They are those of the profile the request is made
  under, also for the navigation that brings the next profile and for its
  `Critical-CH` repeat.
- **Remembered for:** as long as the page's I/O thread lives, like its HTTP
  cache, and by each profile for itself. Service sessions carry it to their
  next job.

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

Older Chrome releases are assumed to behave like Chrome 159.

## What it doesn't cover

A profile is about the connection and the names. **Page script can still tell
this browser from the one it names.** These stay ours:

- canvas, WebGL, audio and video;
- fonts, text measurement and layout;
- the JavaScript engine and which web APIs exist, apart from those listed
  above;
- the screen's and window's size and place, and how input is paced;
- HTTP/3, which we don't speak;
- the operating system: a profile names Linux or macOS after the machine the
  browser was built for.

Known gaps a page can see, with or without automation:

- a frame of the page's own site inside another site's frame reads the page's
  `localStorage`: Chrome keeps it apart;
- `window.open` without a click opens a window: Chrome blocks it.

Under Playwright or Puppeteer, the library's own wrapper names show in error
stacks and its bindings on `window`, as they do with Chrome.

A profile doesn't get you past a site's bot detection by itself, and using one
doesn't change what a site permits.

## Offered but not supported

A hello is the browser's own, so some of them offer more than this client can
do. A server that picks one of these gets no connection: the handshake fails at
once with an error that says which kind of thing is missing. Nothing is checked
less strictly, and we don't fall back to another hello. `--profile none` offers
only what we support.

The missing cipher suites use CBC. Neither a P-521 nor an ML-DSA certificate
can be verified, with or without a profile.

<!-- generated by tools/profiles: begin -->

| Profiles | Groups | Signatures | Cipher suites |
|---|---|---|---|
| `chrome_103` `chrome_104` `chrome_105` `chrome_106` `chrome_107` `chrome_108` `chrome_109` `chrome_110` `chrome_111` `chrome_112` `chrome_116` `chrome_117` `chrome_120` `chrome_130` `chrome_131` `chrome_133` `chrome_144` `chrome_146` | none | none | 0xc013 0xc014 0x002f 0x0035 |
| `chrome_150` `chrome_152` `chrome_154` `chrome_159` | none | 0x0904 0x0905 0x0906 | 0xc013 0xc014 0x002f 0x0035 |

- Signatures: `0x0904` mldsa44, `0x0905` mldsa65, `0x0906` mldsa87.
- Suites: `0x002f` RSA_AES_128_CBC_SHA, `0x0035` RSA_AES_256_CBC_SHA, `0xc013` ECDHE_RSA_AES_128_CBC_SHA, `0xc014` ECDHE_RSA_AES_256_CBC_SHA.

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
nothing. Only the library's Chrome profiles are taken. One that needs something
the browser can't do yet is left out, with the reason at the head of the table. See
[tools/profiles](../tools/profiles/README.md). `tools/profiles/generate.sh
--check` fails when the table, or the list above, doesn't match the submodule.
Check the header values in `pkg/netio/browser.blood` when a browser changes
them, since they don't come from tls-client.
