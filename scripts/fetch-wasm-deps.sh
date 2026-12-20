#!/usr/bin/env bash
# Download what web/wasm/build.py needs into $1 (default .wasm-deps/):
#   emsdk/  Emscripten (pinned version), lean4/  the Lean source at the toolchain's tag (for the
#   runtime), libuv/  libuv (the version Lean's own WebAssembly build uses).
# Every download is checked against a pinned commit or sha256 before it is used; on a mismatch
# the script deletes what it fetched and fails. web/README.md explains how the pins were obtained
# and how to update them.
set -euo pipefail
cd "$(dirname "$0")/.."
dir="${1:-.wasm-deps}"

EMSDK_COMMIT=8a318c8b9a41a21936328f0fdff3498d46b7b518
EMSCRIPTEN_VERSION=7.0.5
# The archives `emsdk install 7.0.5` downloads on linux x86_64 (emsdk itself checks no hashes).
# emsdk_manifest.json names the node version; emscripten-releases-tags.json maps 7.0.5 to the
# release hash in the wasm-binaries file name.
EMSDK_BASE_URL=https://storage.googleapis.com/webassembly/emscripten-releases-builds
EMSDK_ARCHIVES=(
  "node-v24.19.0-linux-x64.tar.xz deps/node-v24.19.0-linux-x64.tar.xz 14b342e71204f811bde6153be8e04b62aef63c236fef92b55f9c83154b409647"
  "0c579737e35d4ae5609d3984dbda51ac113f7dff-wasm-binaries.tar.xz linux/0c579737e35d4ae5609d3984dbda51ac113f7dff/wasm-binaries.tar.xz 7f9040402eddaa48a673ba1d4268a83b3271222fe6534d7d579f8607e715ebd0"
)
LEAN_TAG=v4.37.1
LEAN_SHA256=5f5bfdb0155cd36348c7f109ddd8a8600f585de61a1843c1032dcecfbeaeefed
LIBUV_TAG=v1.53.0
LIBUV_COMMIT=840404ce8ba7cc0204be52389a6cfff9f2c90fb6

die() { echo "fetch-wasm-deps: $*" >&2; exit 1; }
# Whatever is being fetched is deleted if the script stops before it has been verified.
pending=""
trap '[ -z "$pending" ] || rm -rf "$pending"' EXIT

# check_sha256 FILE EXPECTED: fail unless FILE has the given sha256.
check_sha256() {
  local actual
  actual="$(sha256sum "$1" | cut -d' ' -f1)"
  [ "$actual" = "$2" ] || die "sha256 mismatch for $1: expected $2, got $actual"
}

toolchain_tag="$(sed 's/.*://' lean-toolchain)"
[ "$toolchain_tag" = "$LEAN_TAG" ] ||
  die "lean-toolchain is $toolchain_tag but LEAN_TAG/LEAN_SHA256 are pinned for $LEAN_TAG; update them (see web/README.md)"
case "$(uname -s)-$(uname -m)" in
  Linux-x86_64) ;;
  *) die "the pinned Emscripten archives are for Linux x86_64 only" ;;
esac
mkdir -p "$dir"

if [ ! -x "$dir/emsdk/upstream/emscripten/emcc" ]; then
  rm -rf "$dir/emsdk"
  pending="$dir/emsdk"
  git init -q "$dir/emsdk"
  git -C "$dir/emsdk" fetch -q --depth 1 https://github.com/emscripten-core/emsdk.git "$EMSDK_COMMIT"
  git -C "$dir/emsdk" checkout -q FETCH_HEAD
  [ "$(git -C "$dir/emsdk" rev-parse HEAD)" = "$EMSDK_COMMIT" ] || die "emsdk is not at $EMSDK_COMMIT"
  # Download and verify the archives first; with EMSDK_KEEP_DOWNLOADS emsdk then unpacks these
  # files instead of downloading its own copies.
  mkdir -p "$dir/emsdk/downloads"
  for entry in "${EMSDK_ARCHIVES[@]}"; do
    read -r name path sha <<<"$entry"
    curl -sSfL -o "$dir/emsdk/downloads/$name" "$EMSDK_BASE_URL/$path"
    check_sha256 "$dir/emsdk/downloads/$name" "$sha"
  done
  EMSDK_KEEP_DOWNLOADS=1 "$dir/emsdk/emsdk" install "$EMSCRIPTEN_VERSION"
  # Fail closed if emsdk fetched anything beyond the pinned archives, and check that the ones it
  # unpacked are still the verified files.
  expected="$(for entry in "${EMSDK_ARCHIVES[@]}"; do echo "${entry%% *}"; done | sort)"
  actual="$(ls -A "$dir/emsdk/downloads" | sort)"
  [ "$actual" = "$expected" ] ||
    die "emsdk downloaded files that are not pinned: $(comm -13 <(echo "$expected") <(echo "$actual") | tr '\n' ' ')"
  for entry in "${EMSDK_ARCHIVES[@]}"; do
    read -r name path sha <<<"$entry"
    check_sha256 "$dir/emsdk/downloads/$name" "$sha"
  done
  rm -rf "$dir/emsdk/downloads"
  "$dir/emsdk/emsdk" activate "$EMSCRIPTEN_VERSION"
  pending=""
fi

if [ ! -f "$dir/lean4/src/include/lean/lean.h" ]; then
  rm -rf "$dir/lean4"
  mkdir -p "$dir/lean4"
  pending="$dir/lean4"
  curl -sSfL -o "$dir/lean4/source.tar.gz" "https://github.com/leanprover/lean4/archive/refs/tags/$LEAN_TAG.tar.gz"
  check_sha256 "$dir/lean4/source.tar.gz" "$LEAN_SHA256"
  tar xzf "$dir/lean4/source.tar.gz" -C "$dir/lean4" --strip-components=1
  rm "$dir/lean4/source.tar.gz"
  pending=""
fi

if [ ! -f "$dir/libuv/include/uv.h" ]; then
  rm -rf "$dir/libuv"
  pending="$dir/libuv"
  git -c advice.detachedHead=false clone -q --depth 1 -b "$LIBUV_TAG" https://github.com/libuv/libuv "$dir/libuv"
  libuv_head="$(git -C "$dir/libuv" rev-parse HEAD)"
  [ "$libuv_head" = "$LIBUV_COMMIT" ] ||
    die "libuv $LIBUV_TAG is at $libuv_head, expected the pinned commit $LIBUV_COMMIT"
  pending=""
fi
echo "dependencies in $dir/; activate Emscripten with: source $dir/emsdk/emsdk_env.sh"
