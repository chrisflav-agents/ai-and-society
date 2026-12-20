// Shim for compiling the Lean runtime with Emscripten: io.cpp includes <linux/fs.h> only for
// RENAME_NOREPLACE and calls renameat2 through syscall(), which the browser build never uses.
#pragma once
#define RENAME_NOREPLACE 1
#define SYS_renameat2 0
#define syscall(...) (-1)
