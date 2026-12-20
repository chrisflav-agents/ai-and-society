// Runs the model off the main thread so the sliders stay responsive. Posts `{ready: true}` once
// the model has loaded, or `{initError}` if it cannot load; then answers `{id, request}` messages.
import createModule from "../model/model.mjs";
import { loadEngine } from "./engine.mjs";

const engine = loadEngine(createModule);
engine.then(
  () => self.postMessage({ ready: true }),
  (e) => self.postMessage({ initError: String(e?.message ?? e) }),
);

self.onmessage = async ({ data: { id, request } }) => {
  try {
    const response = (await engine).run(request);
    self.postMessage({ id, response });
  } catch (e) {
    self.postMessage({ id, error: String(e?.message ?? e) });
  }
};
