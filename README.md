# Blood Browser, with Chrome profiles

**A small, fast headless browser for real web scraping. It connects like Chrome, and uses a fraction of Chrome's memory.**

This is a fork of [Blood Browser](https://github.com/context-dot-dev/blood-browser) by [Context.dev](https://link.context.dev/blood), a browser written from scratch in [Blood](https://blood-lang.org), with no Chromium inside. The original is fast and light, but its connections and pages differ from Chrome's; a profile makes them match one Chrome release. With one, the TLS handshake, HTTP/2, request headers and what page scripts see are those of a real Chrome release. It stays about as fast and as light as the original.

[Quickstart](#quickstart) · [Chrome profiles](#chrome-profiles) · [Performance](#performance) · [Commands](#commands) · [Playwright and others](#use-it-with-your-tools) · [Limits](#good-to-know) · [Docs](#docs)

## Quickstart

Build it from source. The original's installer, npm package and Docker image don't have the profiles. On Ubuntu 24.04, with 20 GB of memory and swap together:

```sh
sudo apt-get install clang-18 lld-18 curl git ca-certificates fonts-liberation
git clone --recurse-submodules https://github.com/rohan-patra/blood-browser && cd blood-browser
./install.sh doctor
./install.sh build
```

On another system, `doctor` names the packages it needs. The program goes to `~/.local/bin` (`--prefix` changes that); if the build prints an `export PATH` line, run it. To update later, run `./install.sh build update`. The processor needs AVX2 (x64) or Armv8.2 dot-product instructions (Arm64); builds for older ones haven't been tried.

Then scrape a page as Chrome, after its JavaScript has run:

```sh
blood-browser html https://example.com --profile chrome
```

Or make Chrome the default for every command and server:

```sh
export BLOOD_PROFILE=chrome
blood-browser markdown https://example.com
blood-browser serve --cdp        # for Playwright and Puppeteer
```

Profiles are off until you choose one.

## Chrome profiles

`chrome` is the newest release we have; `blood-browser profiles` lists the others, such as `chrome_133`. Sessions, browser contexts and API requests can each choose their own.

| Layer | What matches Chrome |
| --- | --- |
| TLS | Cipher suites, extensions and their order, GREASE, post-quantum key share, ALPS, certificate compression |
| HTTP/2 | Settings, window sizes, priorities, pseudo-header order |
| Headers | Values and order for each kind of request, client hints with `Accept-CH` and `Critical-CH` |
| Page scripts | `navigator`, `userAgentData`, `window.chrome`, plugins, `console`, screen and window sizes, error messages, mouse and keyboard events, frames and popups |
| Automation | Controllable over CDP, WebDriver and BiDi; the profile applies to automated sessions too |

TLS and HTTP/2 data is generated at build time from [bogdanfinn/tls-client](https://github.com/bogdanfinn/tls-client). `tools/profiles/update.sh` brings in new Chrome releases, and `tools/upstream/sync.sh` brings in changes from the original browser.

[Every way to choose a profile, and exactly what it covers](docs/PROFILES.md)

### Settings that should fit together

A profile can't fix settings that contradict each other:

- **Window size:** Playwright sets its own page size of 1280x720. Pass `viewport: null` to keep the profile's, or choose a common one.
- **Time zone:** with a profile, the `TZ` environment variable sets it. Choose the one where your proxy is.
- **Behaviour:** mouse movement and pace are up to your script.

### Proxies and logins

```sh
blood-browser html https://example.com --profile chrome --proxy socks5h://user:pass@proxy.example:1080
```

With `socks5h`, the proxy looks up host names, so your own DNS server doesn't see them. HTTP proxies work too. There is no built-in rotation: start each session or context with the proxy it should use.

Each profile keeps its own cookies, so switching profiles doesn't link the two visits. `--cookie-file` loads cookies you already have. For a login that should last, choose a fixed version such as `--profile chrome_133`: `chrome` moves to a newer release when you update, and starts without the old one's cookies.

## Performance

This version against the original, the same pages on the same machine:

| | Original | This version | With `--profile chrome` |
| --- | ---: | ---: | ---: |
| Small page | 13 ms | 13 ms | 13 ms |
| 10,000 paragraphs | 176 ms | 161 ms | 185 ms |
| Script-heavy page | 342 ms | 345 ms | 348 ms |
| Math-heavy page | 1,685 ms | 1,746 ms | 2,142 ms |
| Memory, one open page | 12 MB | 9 MB | 11 MB |
| Memory, ten open pages | 39 MB | 39 MB | 33 MB |

<sub>From launch to answer with `eval`, median of 31 runs on local pages. Memory is what the processes don't share with others, median of 5 runs. Intel Xeon E5-2690 v4, 27 December 2026. With a profile, `Math.sin` and similar functions give exactly Chrome's digits, which makes them slower; only pages that call them very often notice. Without one, this version runs 2 to 9% more processor instructions than the original.</sub>

### The original's benchmarks

Measured by the original project against headless Chromium, without a profile:

| | Blood Browser | Headless Chromium | |
| --- | ---: | ---: | --- |
| Memory to crawl 933 pages | 29 MB | 1,011 MB | **34x less** |
| Time to crawl 933 pages | 3.8 s | 14.5 s | **3.8x faster** |
| CPU time for that crawl | 1.3 s | 21.2 s | **16x less** |
| 100 runs of a Puppeteer script | 0.58 s | 4.4 s | **7.6x faster** |
| Launch to picture, small page | 20 ms | 144 ms | **7x faster** |
| HTML from 240 real pages | 8.6 pages/s | 4.7 pages/s | **1.8x faster** |
| Size on disk | 26 MB | 273 MB | **10x less** |

<sub>Headless Chromium is `chrome-headless-shell` 151. The crawl and the Puppeteer script are public scripts, used unchanged. The gap is biggest on light pages. On heavy sites it shrinks, and Chrome wins some. <a href="docs/BENCHMARKS.md">Every number, and how to run them yourself</a>.</sub>

## What it's for

- **Scraping.** Runs the page's JavaScript and hands you the finished HTML, text, links or JSON.
- **Browser automation.** Click, type, log in, check out. Keep your Playwright, Puppeteer or Selenium scripts.
- **Crawling at scale.** A 933-page crawl in 29 MB of memory. Headless Chromium took a whole gigabyte.
- **Screenshots and PDFs.** From launch to picture in 20 milliseconds on a small page.
- **AI agents.** An MCP server is built in, so Codex, Cursor and other MCP clients can browse with it.

## Commands

| Goal | Example |
| --- | --- |
| Get the HTML | `blood-browser html example.com` |
| Get clean Markdown | `blood-browser markdown example.com` |
| List the links | `blood-browser links example.com` |
| Pull out just the data you want | `blood-browser extract example.com --spec '{"about":"p"}'` |
| Run JavaScript on the page | `blood-browser eval example.com --script 'document.title'` |
| Take a full-page screenshot | `blood-browser screenshot example.com --full-page -o page.png` |
| Save a PDF | `blood-browser pdf example.com -o page.pdf` |
| Start a server for your scripts | `blood-browser serve` |

`blood-browser --help` lists the command-line options.

Hot JavaScript can use a [native execution tier](docs/JS-JIT.md)
automatically on supported Linux x86-64 hosts. No flags or extra downloads
are needed. Other environments use the interpreter. Set `BLOOD_JS_JIT=0`
to opt out or use `--timings` to see which paths actually ran.

## Use it with your tools

| Works with | Run |
| --- | --- |
| **Playwright** | `blood-browser serve --cdp` |
| **Puppeteer** | `blood-browser serve --cdp` |
| **Selenium** | `blood-browser serve --webdriver` |
| **Stagehand** 3.7.5 | `blood-browser serve --cdp` |
| **MCP** (Codex, Cursor and others) | `blood-browser mcp` |
| **Command line** | `blood-browser html example.com` |
| **HTTP**, from any language | `blood-browser serve` |

Start it, then change one line in the script you already have.

**Playwright**

```js
const browser = await chromium.connectOverCDP('http://127.0.0.1:9222');
```

**Puppeteer**

```js
const browser = await puppeteer.connect({ browserURL: 'http://127.0.0.1:9222' });
```

**Selenium**

```python
browser = webdriver.Remote('http://127.0.0.1:9222', options=webdriver.ChromeOptions())
```

**MCP**, for Codex (it starts the browser itself; other clients run the same `blood-browser mcp`)

```sh
codex mcp add blood-browser -- "$(command -v blood-browser)" mcp
```

**HTTP**

```sh
curl http://127.0.0.1:9222/v1/html -H 'Content-Type: application/json' -d '{"url":"https://example.com"}'
```

<details>
<summary><b>Full example scripts</b></summary>

### Playwright

Save it as `playwright.mjs`, then run `npm install playwright-core` and `node playwright.mjs`.

```js
import { chromium } from 'playwright-core';

const browser = await chromium.connectOverCDP('http://127.0.0.1:9222');
const page = await browser.newPage();
await page.goto('https://example.com');
console.log(await page.title());
await page.screenshot({ path: 'page.png' });
await browser.close();
```

### Puppeteer

Save it as `puppeteer.mjs`, then run `npm install puppeteer-core` and `node puppeteer.mjs`.

```js
import puppeteer from 'puppeteer-core';

const browser = await puppeteer.connect({ browserURL: 'http://127.0.0.1:9222' });
const page = await browser.newPage();
await page.goto('https://example.com');
console.log(await page.title());
await page.screenshot({ path: 'page.png' });
await browser.close();
```

### Selenium

Save it as `page.py`, then run `python3 -m venv venv`, `venv/bin/pip install selenium` and `venv/bin/python page.py`.

```python
from selenium import webdriver

browser = webdriver.Remote('http://127.0.0.1:9222', options=webdriver.ChromeOptions())
browser.get('https://example.com')
print(browser.title)
browser.save_screenshot('page.png')
browser.quit()
```

</details>

## Good to know

It's early, and it's moving fast. Not there yet:

- **Audio and video** don't play. Web Audio graphs render silently; a real-time `AudioContext` needs a Chrome profile.
- **Some sites will still block it.** A profile makes the connection and page consistent with Chrome. It doesn't solve CAPTCHAs or challenges, and some sites' challenge pages still stop it. Your IP address and how fast you ask matter too.
- **It isn't Chrome.** Close inspection shows differences. WebRTC, WebGPU, Media Source, AudioWorklet and WebCodecs are missing, canvas pictures and text widths differ from any real Chrome's, and graphics report a software renderer. The newest profile can also be some releases behind the current Chrome.
- **Scrape responsibly.** Follow the law and the site's terms, and keep your request rate reasonable.
- **Very heavy web apps** can be slow.
- **Windows** has an [experimental command line](docs/WINDOWS.md), without servers, MCP or the agent, and we haven't tested profiles on it. Use WSL for everything. Intel Macs have no version.
- **It hasn't had a security audit.** Don't open pages you don't trust on a machine with secrets.

[What works and what doesn't](docs/SUPPORT.md) · [How close it gets to Chrome](docs/CONFORMANCE.md)

## Docs

[Commands](apps/web/content/docs/cli.mdx) · [HTTP](apps/web/content/docs/http-api.mdx) · [Playwright](apps/web/content/docs/playwright.mdx) · [Puppeteer](apps/web/content/docs/puppeteer.mdx) · [Selenium](apps/web/content/docs/selenium.mdx) · [MCP](apps/web/content/docs/mcp.mdx) · [AI agent](apps/web/content/docs/agent.mdx) · [Scraping guide](apps/web/content/docs/guides/scraping.mdx) · [Servers](apps/web/content/docs/server.mdx) · [Troubleshooting](apps/web/content/docs/about/troubleshooting.mdx) · [Code layout](docs/ARCHITECTURE.md) · [Updating from the original](docs/UPSTREAM.md)

## License

This fork is under the [MIT + No Claude license](LICENSE) ([MITNC-1.0](https://github.com/the-shop/mitnc/blob/8dea197056e82416279401cd7223d6ff8ad0f198/versions/MITNC-1.0/LICENSE)). Use it, change it and sell it as you would with MIT, unless you are Anthropic, PBC, one of its affiliates, or acting for them. Despite the name, it doesn't stop anyone else from using Claude, or any other tool, with this code.

That makes it source-available, not open source as the OSI defines it. The code from the original Blood Browser is copyright Context.dev and contributors, whose [MIT notice](LICENSE-MIT) stays with it, and it remains available under MIT from [the original](https://github.com/context-dot-dev/blood-browser). Fonts and other third-party files keep [their own terms](THIRD-PARTY.md).

Blood Browser is made by [Context.dev](https://link.context.dev/blood). This fork isn't affiliated with them, with Google, or with the makers of tls-client.
