#!/usr/bin/env bash
# Download what web/wasm/build.py needs into $1 (default .wasm-deps/):
#   emsdk/  Emscripten (pinned version), lean4/  the Lean source at the toolchain's tag (for the
#   runtime), libuv/  libuv (the version Lean's own WebAssembly build uses).
set -euo pipefail
cd "$(dirname "$0")/.."
dir="${1:-.wasm-deps}"
EMSDK_COMMIT=8a318c8b9a41a21936328f0fdff3498d46b7b518
EMSCRIPTEN_VERSION=7.0.5
LIBUV_TAG=v1.53.0
lean_tag="$(sed 's/.*://' lean-toolchain)"
mkdir -p "$dir"

if [ ! -x "$dir/emsdk/upstream/emscripten/emcc" ]; then
  rm -rf "$dir/emsdk"
  git init -q "$dir/emsdk"
  git -C "$dir/emsdk" fetch -q --depth 1 https://github.com/emscripten-core/emsdk.git "$EMSDK_COMMIT"
  git -C "$dir/emsdk" checkout -q FETCH_HEAD
  "$dir/emsdk/emsdk" install "$EMSCRIPTEN_VERSION"
  "$dir/emsdk/emsdk" activate "$EMSCRIPTEN_VERSION"
fi

if [ ! -f "$dir/lean4/src/include/lean/lean.h" ]; then
  rm -rf "$dir/lean4"
  mkdir -p "$dir/lean4"
  curl -sSfL "https://github.com/leanprover/lean4/archive/refs/tags/$lean_tag.tar.gz" |
    tar xz -C "$dir/lean4" --strip-components=1
fi

if [ ! -f "$dir/libuv/include/uv.h" ]; then
  rm -rf "$dir/libuv"
  git -c advice.detachedHead=false clone -q --depth 1 -b "$LIBUV_TAG" https://github.com/libuv/libuv "$dir/libuv"
fi
echo "dependencies in $dir/; activate Emscripten with: source $dir/emsdk/emsdk_env.sh"
