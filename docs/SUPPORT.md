# What works and what doesn't yet

The website's landing page is built from the two lists below, so keep each item to one short sentence with a bold name first. Move an item up only once a test proves it. Pass rates are in [CONFORMANCE.md](CONFORMANCE.md), every DevTools gap is in [CDP.md](CDP.md).

## Works

- **JavaScript.** Modern syntax with modules, promises, async functions and generators.
- **Pages.** HTML, CSS with flexbox, grid, tables, 3D transforms and vertical text, web fonts, images and SVG.
- **Output.** PNG and JPEG screenshots, Markdown, HTML, text, links, metadata, tables, PDF and structured extraction.
- **Actions.** Click, type, press, hover, select, scroll, wait and run scripts before reading a page.
- **Network.** HTTP and HTTPS, cookies, compression, and HTTP, HTTPS and SOCKS5 proxies.
- **Playwright and Puppeteer.** Common scripts run unmodified over the Chrome DevTools Protocol, with isolated script worlds, workers, popups and downloads.
- **Selenium.** Scripts run over WebDriver.
- **WebDriver BiDi.** Navigation, scripts, console messages, downloads, workers and network interception, from Selenium and Puppeteer.
- **Agent.** Use explicit commands or ask a local model to read a page through llama.cpp or Ollama.
- **Saved scripts.** Run JavaScript files with the page API without a model.
- **MCP server.** Connect Codex, Cursor or another MCP client over standard I/O, or use Streamable HTTP.
- **HTTP service.** Return several outputs from a single page load, with optional bearer authentication.
- **Web Audio.** Pages can build audio graphs, render them offline and decode audio files; a real-time `AudioContext` needs a Chrome profile, and nothing plays aloud.

## Not yet

- **Tagged PDF.** Use `pdf --tagged-pdf`, `tagged_pdf: true` on `/v1/pdf`, or `generateTaggedPDF: true` in CDP to include a basic text structure for headings, paragraphs and table cells. It follows paint order, skips repeated headers and opacity layers, and does not describe images or provide complete reading order. By default PDFs carry the document language but no structure tree.
- **Looking exactly like Chrome.** Many pages still differ from Chrome in layout or detail.
- **All of WebDriver.** Some of the standard's own tests that Chrome passes still fail here.
- **Live service tests.** Hosted model providers and paid search APIs were tested with local responses only.
- **All of DevTools.** Traces contain fewer events than Chrome’s, and JavaScript coverage works by function, not by block.
- **Audio and video.** Media elements don't decode or play; pages show their player and its cover.
- **Sites that refuse this browser.** Some sites refuse automated or unfamiliar browsers.
- **An audit.** Blood is pre-alpha and its TLS code hasn't been audited, so don't rely on it for secrets.
- **Long WebGL draws.** The software renderer limits each draw to **1.2 seconds** while a context has used less than **2.4 seconds** drawing time, then to **350 ms**, plus an instruction budget, to prevent a page from monopolizing the process. A time-truncated draw reports `OUT_OF_MEMORY` and emits one console warning per context because its framebuffer may contain partial geometry; instruction-budget exhaustion also reports `OUT_OF_MEMORY` but does not claim that a time limit caused it.

## Details

- **Audio and video.** `canPlayType` answers as Chrome does, so that pages show their player and its cover instead of an "unsupported" message. `load()` reads the duration of a 16-bit PCM WAV; otherwise the element stays without data, and `play()` is rejected.
- **Web Audio.** Without a Chrome profile there is offline rendering only: no `AudioContext`. There is no AudioWorklet, `renderSizeHint` is ignored, and the media element and media stream nodes are absent. HRTF panning differs from Chrome's samples by up to 3e-7.
- **Timers.** Nested timers aren't held to 4 ms, so a chain of zero timers runs faster than in Chrome.
- **FLAC in `decodeAudioData`.** A file with a frame whose predictor order equals its partition length decodes in Chrome and fails here. RFC 9639 forbids such frames; libFLAC accepts them.
- **Damaged FLAC.** A stream that is cut short, has bytes after its last frame or declares more samples than it holds is refused. Chrome returns the frames it can read.
- **Web Audio limits.** A graph, its curves and its HRTF databases are bounded by the page's memory, and a request beyond that throws where Chrome would go on. Before refusing a curve, an impulse response or an HRTF database it collects dropped contexts, but it cannot do that inside an event handler, so a loop there that makes and drops contexts with very large curves can still reach the bound. Nor can it in `super()`, in `new` with spread, or in a plain property set (`conv.buffer=`, `w.curve=`, `p.panningModel='HRTF'`) that runs for the first time at its site; running that code again works. A realtime context too heavy to compute drops frames.
- **Arrays passed on.** A write made through a copy of channel data that was sent with `postMessage` or `structuredClone` transfer is not heard. `transfer()` keeps it connected.
- **Counter styles and `font-width`.** With a Chrome profile, `CSSCounterStyleRule` descriptors can be read but not set. Scripts and `CSS.supports` find no `font-width`, as in Chrome, but a stylesheet that uses it is still read as `font-stretch`.
- **WebGL differences.** With a Chrome profile, `drawingBufferColorSpace` stays `srgb` when set to `display-p3`, a uniform array past the size limit fails at `compileShader` where Chrome fails at `linkProgram`, and `RGBA4`, `RGB5_A1` and `RGB565` images keep 8 bits a channel. With or without a profile: a typed array made in another frame is uploaded as empty by `bufferData` and refused by `readPixels`; and `texImage*`, `texSubImage*` and `readPixels` give `INVALID_OPERATION` while a pixel buffer is bound, instead of using it.
- **Time zone.** There is no time zone option. With a Chrome profile `TZ` names the zone at startup; otherwise the browser is in UTC unless automation sets a zone. Names such as `PST` and `GMT+3` are refused.
- **Old and far dates.** Without zone files, and in `Intl` for any zone but the emulated one, dates before 1970 use the 1970 offset and Gaza and Hebron stop changing after 2040.
- **Zone names.** `Intl` shows Lord Howe's names as offsets.
