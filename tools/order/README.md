# The order of functions in the program

The program has 18 MB of code. Ordinary use of every kind calls about 6,200 of its 25,000 functions, 5 MB in
all. The compiler emits them by package, so they lie spread over the whole file, and as the kernel maps 64 KB
around each page that is touched, every page process ends up with nearly all of it.

`clang` is Clang with one more flag at the last step: it links the functions listed in `functions.txt` first,
in that order. Nothing else about the program changes. `install.sh` and `bench/pgo/build.sh` use it; by hand:

    BLOOD_DIRECT_LD=0 BLOOD_CC=$PWD/tools/order/clang blood build pkg/app --release -o OUT

(`BLOOD_DIRECT_LD=0`, because Blood otherwise calls the linker itself. `ORDER_CLANG` names another Clang.) Linux
only; on macOS it passes everything on. It links twice, which takes a few seconds: the first time to read the
real names, because the hash in a name changes with the function's types, and link-time optimization adds a
suffix of its own.

`functions.txt` holds mangled names. A listed function that is gone gives its place to those that differ only in
the hash. One that is really new lands among the rest, and that is dear: each function outside the block makes
the kernel map 64 KB of its own. With 284 of them, 0.1 MB in all, after two hours of everybody's merges and
before names were matched without the hash, a page process mapped 12 MB of code instead of 6. So make the list
again before a release and after large changes. Upstream records its list on a different build.

`tools/upstream/sync.sh` keeps the fork's list and prints a reminder when upstream changes it. Record a new list
from the branch that will ship, after its feature merges. On Linux x86-64 with Node 24, run from the checkout root:

```sh
PUPPETEER_SKIP_DOWNLOAD=1 npm ci --prefix tests/cdp
order_build=$(mktemp -d)
BLOOD_KEEP_SYMS=1 ./install.sh build --prefix "$order_build"
node tools/order/collect.mjs "$order_build/bin/blood-browser" tools/order/functions.txt
git add tools/order/functions.txt
```

Use an isolated `HOME` if the installer must not change your default Blood toolchain. Then rebuild without
`BLOOD_KEEP_SYMS` to use the recorded order in the release binary.

`collect.mjs` drives the browser through six kinds of use on the fixtures of `tests/cdp`: Puppeteer, Playwright,
the raw protocol, pictures, WebDriver and the commands. `first_calls.py` stands in for the program and notes
which functions each process calls first. What all kinds of use share comes first in the list.
