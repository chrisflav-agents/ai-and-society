// Thin wrapper around the WebAssembly build of the model (web/wasm/main.c). Works in the
// browser (inside worker.mjs) and in Node (web/tests/).

/**
 * Instantiate the model. `createModule` is the default export of the generated `model.mjs`;
 * `options` are passed to it (e.g. `wasmBinary` in Node).
 */
export async function loadEngine(createModule, options = {}) {
  const module = await createModule(options);
  const handle = module.cwrap("ai_society_handle", "string", ["string"]);
  return {
    /** Run a request (see AiSociety/Web.lean); returns the parsed response or throws. */
    run(request) {
      const response = JSON.parse(handle(JSON.stringify(request)));
      if (response.error) throw new Error(response.error);
      return response;
    },
    /** The raw string interface, for byte-for-byte comparisons with the CLI. */
    runString: handle,
  };
}
