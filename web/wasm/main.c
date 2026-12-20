// C side of the WebAssembly build of the model (see web/wasm/README.md).
//
// `ai_society_handle` takes a JSON request as a UTF-8 C string and returns the JSON response
// (AiSociety/Web.lean). The returned buffer belongs to this module and stays valid until the
// next call.
#include <emscripten.h>
#include <lean/lean.h>
#include <stdlib.h>
#include <string.h>

lean_object * initialize_ai_x2dsociety_AiSociety_Web(uint8_t builtin);
lean_object * ai_society_web_handle(lean_object * request);
void lean_initialize_runtime_module(void);
void lean_io_mark_end_initialization(void);

// The generated initializer of a module that imports the `Lean` package calls `lean_initialize`,
// which in a normal build also sets up the kernel and the elaborator (src/initialize/init.cpp).
// The model never elaborates Lean code, so the runtime is all it needs; the initializers of the
// imported modules run from `initialize_ai_x2dsociety_AiSociety_Web` as usual.
void lean_initialize(void) { lean_initialize_runtime_module(); }

static int initialized = 0;
static char * last_response = NULL;

static void initialize(void) {
    if (initialized) return;
    lean_initialize_runtime_module();
    lean_object * res = initialize_ai_x2dsociety_AiSociety_Web(1);
    if (!lean_io_result_is_ok(res)) {
        lean_io_result_show_error(res);
        abort();
    }
    lean_dec_ref(res);
    lean_io_mark_end_initialization();
    initialized = 1;
}

EMSCRIPTEN_KEEPALIVE const char * ai_society_handle(const char * request) {
    initialize();
    lean_object * response = ai_society_web_handle(lean_mk_string(request));
    free(last_response);
    last_response = strdup(lean_string_cstr(response));
    lean_dec_ref(response);
    return last_response;
}
