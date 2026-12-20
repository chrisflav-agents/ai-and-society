#!/usr/bin/env python3
"""Compile the model (AiSociety.Web and everything it imports) to WebAssembly.

    python3 -I web/wasm/build.py --lean-src <lean4 checkout> --libuv <libuv checkout> --out <dir>

Needs `lake build AiSociety` first (for the C code of the project's modules) and Emscripten's
`emcc`/`em++` on PATH. Writes `<out>/model.mjs` and `<out>/model.wasm`. The steps:

1. C code. Lake already wrote C for the project's modules to `.lake/build/ir/`. For the modules
   of Lean's own library (`Init`, `Std`, `Lean`) the toolchain ships sources and `.olean` files
   but no C, so `lean -c` regenerates it from the shipped sources. The import closure is read
   from the `// Imports:` line Lean writes at the top of every C file.
2. The Lean runtime (C++, `src/runtime/` of the Lean source at the toolchain's tag) and libuv,
   which the runtime's I/O code includes, compiled single-threaded: browsers only allow
   WebAssembly threads on cross-origin-isolated pages, which GitHub Pages cannot serve.
3. Link with `main.c`, which exports `ai_society_handle(request) -> response`.

Intermediate files go to `<out>/../wasm-build/` and are reused when their inputs are unchanged.
See web/wasm/README.md.
"""

import argparse
import concurrent.futures
import hashlib
import os
import pathlib
import shutil
import subprocess
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENTRY = "AiSociety.Web"
PROJECT_PREFIX = "AiSociety"

RUNTIME = """debug thread mpz utf8 object apply exception interrupt memory stackinfo compact
init_module io hash byteslice platform alloc allocprof sharecommon stack_overflow process
object_ref mpn mutex libuv openssl cadical""".split()
LIBUV = """fs-poll idna inet random strscpy strtok thread-common threadpool timer uv-common
uv-data-getter-setters version unix/async unix/core unix/dl unix/fs unix/getaddrinfo
unix/getnameinfo unix/loop-watcher unix/loop unix/pipe unix/poll unix/process
unix/random-devurandom unix/signal unix/stream unix/tcp unix/thread unix/tty unix/udp
unix/no-proctitle""".split()

# Flags as in Lean's own Emscripten build (src/CMakeLists.txt), minus `-pthread`.
COMMON = ["-O2", "-DNDEBUG", "-fwasm-exceptions"]
LINK = COMMON + [
    "-sALLOW_MEMORY_GROWTH=1", "-sSTACK_SIZE=8MB", "-sMODULARIZE=1", "-sEXPORT_ES6=1",
    "-sENVIRONMENT=web,worker,node", "-sEXPORTED_FUNCTIONS=_ai_society_handle",
    "-sEXPORTED_RUNTIME_METHODS=ccall,cwrap", "-sEXIT_RUNTIME=0",
    "-sINCOMING_MODULE_JS_API=locateFile,wasmBinary,print,printErr",
]


def run(cmd, **kw):
    r = subprocess.run(cmd, capture_output=True, text=True, **kw)
    if r.returncode != 0:
        sys.exit(f"command failed: {' '.join(map(str, cmd))}\n{r.stdout}{r.stderr}")
    return r.stdout


def digest(*parts):
    h = hashlib.sha256()
    for p in parts:
        h.update(p if isinstance(p, bytes) else str(p).encode())
        h.update(b"\0")
    return h.hexdigest()


def cached(target: pathlib.Path, key: str, make):
    """Run `make()` unless `target` was made with the same key."""
    stamp = target.with_name(target.name + ".key")
    if target.exists() and stamp.exists() and stamp.read_text() == key:
        return
    target.parent.mkdir(parents=True, exist_ok=True)
    make()
    stamp.write_text(key)


def imports_of(c_file: pathlib.Path):
    for line in c_file.open(encoding="utf-8"):
        if line.startswith("// Imports:"):
            words = line[len("// Imports:"):].split()
            return [w for w in words if w not in ("public", "meta", "import", "all", "private")]
    sys.exit(f"{c_file}: no '// Imports:' line")


def module_c(mod, prefix, build, lean):
    """Path of the C file for module `mod`, generating it for library modules."""
    rel = pathlib.Path(*mod.split("."))
    if mod.split(".")[0] == PROJECT_PREFIX:
        c = ROOT / ".lake/build/ir" / rel.with_suffix(".c")
        if not c.exists():
            sys.exit(f"{c} missing: run `lake build AiSociety` first")
        return c
    src = prefix / "src/lean" / rel.with_suffix(".lean")
    c = build / "stdlib" / rel.with_suffix(".c")
    key = digest(prefix, src.read_bytes())
    cached(c, key, lambda: run([lean, f"--root={prefix / 'src/lean'}", "-c", c, src]))
    return c


def collect_modules(prefix, build, lean, jobs):
    """Import closure of ENTRY with C files, in parallel (one `lean -c` per library module)."""
    files, pending = {}, {ENTRY}
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        while pending:
            batch = sorted(pending)
            pending = set()
            for mod, c in zip(batch, pool.map(lambda m: module_c(m, prefix, build, lean), batch)):
                files[mod] = c
            for mod in batch:
                for dep in imports_of(files[mod]):
                    if dep not in files:
                        pending.add(dep)
    return files


def compile_all(jobs_list, jobs):
    """Compile (src, obj, cmd) triples in parallel, skipping up-to-date objects."""
    def one(item):
        src, obj, cmd = item
        cached(obj, digest(*cmd, pathlib.Path(src).read_bytes()), lambda: run(cmd))
        return obj
    with concurrent.futures.ThreadPoolExecutor(jobs) as pool:
        return list(pool.map(one, jobs_list))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--lean-src", type=pathlib.Path, required=True,
                    help="Lean 4 source at the toolchain's tag (for src/runtime)")
    ap.add_argument("--libuv", type=pathlib.Path, required=True, help="libuv source (v1.53.0)")
    ap.add_argument("--out", type=pathlib.Path, required=True)
    ap.add_argument("-j", "--jobs", type=int, default=os.cpu_count() or 2)
    a = ap.parse_args()

    for tool in ("emcc", "em++"):
        if not shutil.which(tool):
            sys.exit(f"{tool} not found: activate Emscripten (emsdk_env.sh)")
    lean = pathlib.Path(shutil.which("lean") or sys.exit("lean not found"))
    prefix = pathlib.Path(run([lean, "--print-prefix"], cwd=ROOT).strip())
    out = a.out.resolve()
    build = out.parent / "wasm-build"
    lean_src = a.lean_src.resolve() / "src"
    libuv = a.libuv.resolve()
    if (lean_src / "include/lean/lean.h").read_bytes() != (prefix / "include/lean/lean.h").read_bytes():
        sys.exit(f"{a.lean_src} is not the source of the toolchain's Lean version (lean.h differs)")

    modules = collect_modules(prefix, build, lean, a.jobs)
    print(f"{len(modules)} modules", file=sys.stderr)

    inc = ["-I", HERE / "shim", "-I", prefix / "include"]
    # shim/lean/config.h replaces the toolchain's, which enables mimalloc (not built here).
    rt_inc = ["-I", HERE / "shim", "-I", lean_src / "include", "-I", prefix / "include",
              "-I", lean_src,
              "-I", libuv / "include"]
    items = []
    for mod, c in sorted(modules.items()):
        obj = build / "obj" / (mod + ".o")
        items.append((c, obj, ["emcc", *COMMON, *inc, "-Wno-unused-command-line-argument",
                               "-c", c, "-o", obj]))
    for f in RUNTIME:
        src = lean_src / "runtime" / (f + ".cpp")
        obj = build / "runtime" / (f + ".o")
        # `-include mutex`: the single-threaded stubs in thread.h use std::adopt_lock_t.
        items.append((src, obj, ["em++", "-std=c++20", *COMMON, "-DLEAN_EMSCRIPTEN",
                                 "-include", "mutex", *rt_inc, "-c", src, "-o", obj]))
    for f in LIBUV:
        src = libuv / "src" / (f + ".c")
        obj = build / "libuv" / (f.replace("/", "_") + ".o")
        items.append((src, obj, ["emcc", *COMMON, "-D_GNU_SOURCE", "-I", libuv / "include",
                                 "-I", libuv / "src", "-c", src, "-o", obj]))
    main_obj = build / "main.o"
    items.append((HERE / "main.c", main_obj,
                  ["emcc", *COMMON, *inc, "-c", HERE / "main.c", "-o", main_obj]))
    objs = compile_all(items, a.jobs)

    out.mkdir(parents=True, exist_ok=True)
    rsp = build / "objects.rsp"
    rsp.write_text("\n".join(str(o) for o in objs) + "\n")
    run(["em++", *LINK, f"@{rsp}", "-o", out / "model.mjs"])
    size = (out / "model.wasm").stat().st_size
    print(f"wrote {out / 'model.mjs'} and model.wasm ({size / 1e6:.1f} MB)", file=sys.stderr)


if __name__ == "__main__":
    main()
