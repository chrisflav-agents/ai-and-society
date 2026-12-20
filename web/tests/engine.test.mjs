// The WebAssembly model against the native CLI and the calibration's back-test series.
// Needs `scripts/build-site.sh` (for _site/) and `lake build ai-society`.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { loadEngine } from "../js/engine.mjs";
import { backtestModelSeries, buildRequest, readControls } from "../js/model.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));

const ROOT = path.join(HERE, "../..");
const SITE = process.env.SITE_DIR ?? path.join(ROOT, "_site");
const CLI = path.join(ROOT, ".lake/build/bin/ai-society");
const site = JSON.parse(fs.readFileSync(path.join(SITE, "data/site.json"), "utf8"));
const { default: createModule } = await import(path.join(SITE, "model/model.mjs"));
const engine = await loadEngine(createModule, { wasmBinary: fs.readFileSync(path.join(SITE, "model/model.wasm")) });
const baseline = site.presets.find((p) => p.id === "baseline").scenario;
const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "ai-society-web-"));

function cli(...args) {
  const r = spawnSync(CLI, args, { cwd: ROOT, encoding: "utf8", maxBuffer: 1 << 28 });
  assert.equal(r.status, 0, r.stderr);
  return r.stdout;
}

function native(request) {
  const file = path.join(tmp, "request.json");
  fs.writeFileSync(file, JSON.stringify(request));
  return cli("web", file).replace(/\n$/, "");
}

test("WebAssembly and native model give identical responses", () => {
  const central = site.valueChains.find((c) => c.id === "central");
  for (const p of site.presets) {
    const req = buildRequest(p.scenario, central, baseline, readControls(p.scenario, central, baseline));
    assert.equal(engine.runString(JSON.stringify(req)), native(req), p.id);
  }
  // A modified scenario on every value-chain structure, with linear demand.
  for (const ch of site.valueChains) {
    const values = { ...readControls(baseline, ch, baseline), midpoint: 2033, aiTax: 0.2, newTasks: 0.01, demand: "linear" };
    const req = buildRequest(baseline, ch, baseline, values);
    assert.equal(engine.runString(JSON.stringify(req)), native(req), ch.id);
  }
});

test("an untouched preset reproduces `ai-society run` on its file", () => {
  for (const p of site.presets) {
    const want = JSON.parse(cli("run", `scenarios/${p.id}.json`));
    const got = engine.run({ scenario: [p.scenario] }).economy;
    assert.deepEqual(got, want, p.id);
  }
});

test("back-test series match the calibration's comparison file", () => {
  // docs/calibration/us-1980-backtest-series.csv: series,year,model,data (names contain commas).
  const csv = fs.readFileSync(path.join(ROOT, "docs/calibration/us-1980-backtest-series.csv"), "utf8")
    .trim().split("\n").slice(1).map((l) => {
      const parts = l.split(",");
      return { series: parts.slice(0, -3).join(","), year: Number(parts.at(-3)), model: Number(parts.at(-2)) };
    });
  const variant = site.backtest.variants.find((v) => v.id === "computerisation");
  const records = engine.run({ scenario: [variant.scenario] }).economy.records;
  for (const spec of site.backtest.series) {
    const model = new Map(backtestModelSeries(records, spec));
    const rows = csv.filter((r) => r.series === spec.name);
    assert.ok(rows.length > 0, spec.name);
    for (const r of rows) {
      assert.ok(Math.abs(model.get(r.year) - r.model) <= 1.5e-6, `${spec.name} ${r.year}: ${model.get(r.year)} vs ${r.model}`);
    }
  }
});

test("invalid scenarios are reported, not computed", () => {
  const bad = { params: { labourMarket: { bargainingPower: 1.5 } } };
  assert.throws(() => engine.run({ scenario: [baseline, bad] }), /bargainingPower|bargaining/);
  assert.throws(() => engine.run({ scenario: [] }), /empty/);
});

test("site data generation is reproducible", () => {
  const out = path.join(tmp, "site.json");
  const r = spawnSync("python3", ["-I", "scripts/site_data.py", out], { cwd: ROOT, encoding: "utf8" });
  assert.equal(r.status, 0, r.stderr);
  assert.equal(fs.readFileSync(out, "utf8"), fs.readFileSync(path.join(SITE, "data/site.json"), "utf8"));
});
