# Scenario website

An interactive explorer of the model: readers pick a preset, move sliders, and see the model's
results against the calibrated baseline and the computerisation back-test. Published to GitHub
Pages by `.github/workflows/pages.yml`.

## Architecture: the Lean model compiled to WebAssembly

Every chart is computed in the reader's browser by the Lean model itself, compiled to
WebAssembly. Nothing is precomputed or interpolated, so there is no interpolation error and no
second implementation to keep in sync. The alternatives were weaker:

* a dense precomputed grid cannot cover a dozen sliders (even 5 values each would be
  5¹² ≈ 2.4·10⁸ runs), so it would need interpolation across a nonlinear model (σ near 1,
  adoption thresholds) with error bounds that hold only where the grid was checked;
* a server endpoint needs hosting that GitHub Pages does not offer;
* a JavaScript port would be a second implementation that can drift from the Lean model.

The cost is a build step: Lean compiles to C, and Emscripten compiles that C with the Lean
runtime. The result is a 1.8 MB `model.wasm` (about 0.3 MB compressed), and one scenario with
its value chain runs in about 50 ms.

| Path | Content |
|---|---|
| `../AiSociety/Web.lean` | Entry point: a JSON request (scenario layers, optional value chain) in, JSON results out; exported to C as `ai_society_web_handle` |
| `wasm/main.c` | C side: initialises the Lean runtime and the modules, exports `ai_society_handle` |
| `wasm/build.py` | Generates C for the import closure, compiles the runtime and libuv, links `model.mjs` + `model.wasm` |
| `wasm/shim/` | Headers that Lean's own CMake build would generate, and a stub for a Linux-only header |
| `js/model.mjs` | Slider definitions, request building, back-test transforms, URL state (no DOM; tested in Node) |
| `js/engine.mjs`, `js/worker.mjs` | Loading the module; the worker runs the model off the main thread |
| `js/charts.mjs` | SVG line, stacked-area and stacked-bar charts with tooltips, keyboard reading and data tables |
| `js/app.mjs` | The page: controls, runs, charts |
| `index.html`, `methods.html`, `css/site.css` | Pages and style |
| `tests/` | `node --test web/tests/*.test.mjs` |
| `../scripts/site_data.py` | Writes `data/site.json`: resolved presets, value-chain structures, observed back-test series (no model output) |

### The request

```json
{ "scenario":   [<resolved scenario>, {"params": {"policy": {"aiTax": 0.3}}}],
  "valueChain": [<resolved value-chain scenario>, {"valueChain": {"demand": "linear"}}] }
```

The layers are merged in order with the same deep merge as `"extends"` (`mergeJson`), then
decoded and validated like a scenario file, so invalid values give the same error messages as
the CLI. The response is `{"economy": …, "valueChain": …}` in the formats of `ai-society run`
and `ai-society value-chain`. `ai-society web request.json` answers the same request natively.

### The WebAssembly build

`web/wasm/build.py`:

1. **C code.** Lake writes C for the project's modules to `.lake/build/ir/`. The toolchain ships
   the sources and `.olean` files of Lean's own library but no C, so the script regenerates it
   with `lean -c` from the shipped sources (747 modules, about 1½ minutes on 8 cores; cached).
   The import closure is read from the `// Imports:` line at the top of each C file.
2. **Runtime.** The Lean runtime (`src/runtime/*.cpp` at the toolchain's tag) and libuv
   v1.53.0 (which the runtime's I/O code includes), compiled with Emscripten. They are built
   **single-threaded**: browsers allow WebAssembly threads only on cross-origin-isolated pages,
   which needs response headers that GitHub Pages cannot set. Flags follow Lean's own
   Emscripten build (`-fwasm-exceptions`, `-DLEAN_EMSCRIPTEN`), without mimalloc.
3. **Link** with `main.c`. The generated module initialisers call `lean_initialize`, which in
   a normal build also sets up the kernel and elaborator; `main.c` defines it as runtime
   initialisation only, which is all a program that never elaborates Lean code needs.

Emscripten's virtual file system stays in: initialising `Init` seeds the random generator
from `/dev/urandom`.

## Building locally

```sh
./scripts/fetch-wasm-deps.sh .wasm-deps   # once: Emscripten 7.0.5, Lean source, libuv (about 1.6 GB)
source .wasm-deps/emsdk/emsdk_env.sh
./scripts/build-site.sh                   # → _site/
node --test web/tests/*.test.mjs
python3 -m http.server -d _site           # open http://localhost:8000
```

The page must be served over HTTP (module workers and `fetch` do not work from `file://`).

### Pinned downloads

`scripts/fetch-wasm-deps.sh` checks everything it downloads before it is used. On a mismatch
it deletes what it fetched and stops, so a build never runs with an unverified toolchain.

| Download | Check | How the pin was obtained |
|---|---|---|
| emsdk (git) | `git rev-parse HEAD` = `EMSDK_COMMIT` | an emsdk commit whose `emscripten-releases-tags.json` knows 7.0.5 |
| `node-v24.19.0-linux-x64.tar.xz` | sha256 in `EMSDK_ARCHIVES` | `sha256sum` of the download; equal to the value in nodejs.org's `v24.19.0/SHASUMS256.txt` |
| `<release>-wasm-binaries.tar.xz` (clang, binaryen, emscripten) | sha256 in `EMSDK_ARCHIVES` | `sha256sum` of the download (Google publishes no checksums); the same value on two separate downloads, and the unpacked tree builds a `model.wasm` that matches the native CLI byte for byte (`web/tests`) |
| Lean source tarball at `LEAN_TAG` | sha256 `LEAN_SHA256` | `sha256sum` of `github.com/leanprover/lean4/archive/refs/tags/<tag>.tar.gz`; the same value on two separate downloads |
| libuv (git, tag `LIBUV_TAG`) | `git rev-parse HEAD` = `LIBUV_COMMIT` | `git ls-remote https://github.com/libuv/libuv 'v1.53.0^{}'` |

emsdk itself verifies nothing, so the script downloads the two archives first, checks them,
and runs `emsdk install` with `EMSDK_KEEP_DOWNLOADS=1`, which makes emsdk unpack those files
instead of fetching its own copies. Afterwards it fails if `emsdk/downloads/` contains any
file other than the pinned archives, and checks their hashes again.

**Updating a pin.** The script refuses to run when `lean-toolchain` names a different tag
than `LEAN_TAG`. To move to a new Lean toolchain, Emscripten version or libuv tag:

1. Lean: set `LEAN_TAG`, then `curl -sSfL https://github.com/leanprover/lean4/archive/refs/tags/<tag>.tar.gz | sha256sum`
   into `LEAN_SHA256`.
2. libuv: set `LIBUV_TAG` and put the commit from `git ls-remote https://github.com/libuv/libuv '<tag>^{}'`
   into `LIBUV_COMMIT`.
3. Emscripten: set `EMSDK_COMMIT` to the emsdk commit for the release and `EMSCRIPTEN_VERSION`.
   Run `EMSDK_KEEP_DOWNLOADS=1 ./emsdk install <version>` in a scratch clone of that commit;
   its output lists the URLs it downloads. Put the file names, URL paths and `sha256sum` of
   the files in `emsdk/downloads/` into `EMSDK_ARCHIVES` (check node against nodejs.org's
   `SHASUMS256.txt`).
4. Run the script into an empty directory, build the site and run `node --test web/tests`.

Changing the script changes the CI cache key, so CI fetches and checks everything again.

## Publishing

`.github/workflows/pages.yml` builds and tests the site on every push and pull request. On
`main` it deploys to GitHub Pages: only the deploy job has `pages: write` and `id-token: write`,
all other jobs are read-only, and all actions are pinned by commit.

**One-time setting:** in the repository, *Settings → Pages → Build and deployment → Source:
GitHub Actions*. Until then the deploy job fails; the build and tests still run.

## Accessibility and privacy

* Native form controls with labels, value text and help text; visible focus; a skip link.
* Every chart has a legend, a tooltip that also works from the keyboard (focus the chart,
  then use the arrow keys), and a table of its numbers. Line style (solid, dashed, dotted)
  as well as colour tells the scenarios apart. The palette passes colour-vision-deficiency
  checks in light and dark mode.
* Responsive layout; light and dark mode follow the system setting.
* No cookies, no analytics, no third-party requests. Settings live in the URL fragment,
  which browsers do not send to the server.
* A Content-Security-Policy `<meta>` tag (GitHub Pages cannot send headers) allows only
  same-origin scripts, styles and requests; `'wasm-unsafe-eval'` lets the model compile.
* If the model cannot load (missing or broken files, or no answer within 60 seconds), the page
  says so instead of waiting forever.
