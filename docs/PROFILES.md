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
Wherever a name is given (`profile`, `bloodProfile`, `blood:profile`) it is a
string; `null` is the same as leaving it out, and anything else is an error.

- `Blood.setProfile` takes effect when the page's **next document** replaces the
  one shown, because that one has already seen the old names. The request for
  the new document is already made as the new profile. A navigation that keeps
  the old document (204, a download, a failure) keeps its profile, and the
  change waits. It applies to that page, and its history is dropped. Popups get
  their opener's profile.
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
- **HTTP/2:** settings and their order, window update, priority frames, the
  priority of requests, pseudo header order and header compression.
- **Request headers:** `User-Agent`, `Accept`, `Accept-Encoding`, `Priority`,
  `Sec-CH-UA*` (Chrome and Brave only), `Sec-GPC` (Brave), and the order of
  headers, also for WebSocket upgrades.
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

## Update the profiles

`pkg/profile/table.blood` is generated from the `third_party/tls-client`
submodule. To take newer releases:

```sh
tools/profiles/update.sh          # needs Go 1.27 or later; --help for more
./install.sh build
```

It moves the submodule, regenerates the table, lists what changed and runs the
tests; it commits nothing. A profile that needs something the browser can't do
yet is left out, with the reason at the head of the table. See
[tools/profiles](../tools/profiles/README.md). `tools/profiles/generate.sh
--check` fails when the table doesn't match the submodule.
Check the header values in `pkg/netio/browser.blood` when a browser changes
them, since they don't come from tls-client.
