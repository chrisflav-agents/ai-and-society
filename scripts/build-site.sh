#!/usr/bin/env bash
# Build the scenario website into _site/ (or the directory given as $1).
#
#   ./scripts/fetch-wasm-deps.sh .wasm-deps     # once: Emscripten, Lean runtime source, libuv
#   source .wasm-deps/emsdk/emsdk_env.sh
#   ./scripts/build-site.sh
#   python3 -m http.server -d _site            # then open http://localhost:8000
#
# Steps: build the CLI and the model's C code (lake), compile the model to WebAssembly
# (web/wasm/build.py), write the presets and back-test data (scripts/site_data.py), copy the
# static pages. See web/README.md.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${1:-_site}"
deps="${WASM_DEPS:-.wasm-deps}"

lake build AiSociety ai-society
python3 -I web/wasm/build.py --lean-src "$deps/lean4" --libuv "$deps/libuv" --out "$out/model"
python3 -I scripts/site_data.py "$out/data/site.json"
mkdir -p "$out/js" "$out/css"
cp web/index.html web/methods.html "$out/"
cp web/css/*.css "$out/css/"
cp web/js/*.mjs "$out/js/"
touch "$out/.nojekyll"
echo "site written to $out/"
