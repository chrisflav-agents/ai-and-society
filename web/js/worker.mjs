// Runs the model off the main thread so the sliders stay responsive.
import createModule from "../model/model.mjs";
import { loadEngine } from "./engine.mjs";

const engine = loadEngine(createModule);

self.onmessage = async ({ data: { id, request } }) => {
  try {
    const response = (await engine).run(request);
    self.postMessage({ id, response });
  } catch (e) {
    self.postMessage({ id, error: String(e.message ?? e) });
  }
};
