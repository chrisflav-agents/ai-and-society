// Browser-independent checks of the control and request logic (web/js/model.mjs).
// Run with `node --test web/tests/*.test.mjs` after `scripts/build-site.sh` (they read _site/data/site.json).
import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import {
  CONTROLS, NO_CAP, buildRequest, clampToControl, decodeState, encodeState, readControls,
} from "../js/model.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));

const SITE = process.env.SITE_DIR ?? path.join(HERE, "../../_site");
const site = JSON.parse(fs.readFileSync(path.join(SITE, "data/site.json"), "utf8"));
const preset = (id) => site.presets.find((p) => p.id === id);
const chain = (id) => site.valueChains.find((c) => c.id === id);
const baseline = preset("baseline").scenario;

test("an untouched preset sends empty patches", () => {
  for (const p of site.presets) {
    const req = buildRequest(p.scenario, chain("central"), baseline, readControls(p.scenario, chain("central"), baseline));
    assert.deepEqual(req.scenario[1], { params: { groups: [{}, {}] } }, p.id);
    assert.deepEqual(req.valueChain[1], { valueChain: {} }, p.id);
    assert.equal(req.scenario[0], p.scenario);
  }
});

test("presets read back their own parameters", () => {
  const v = readControls(preset("fast-ai").scenario, chain("central"), baseline);
  assert.equal(v.midpoint, 2031);
  assert.equal(v.adoption, 0.3);
  assert.equal(v.ceilingRoutine, 0.75);
  assert.equal(v.providers, 3);
  assert.equal(v.demand, "isoelastic");
  assert.equal(readControls(preset("new-tasks").scenario, chain("central"), baseline).newTasks, 0.015);
  assert.equal(readControls(baseline, chain("central"), baseline).newTasks, 0.005);
});

test("changed sliders become patches at the right paths", () => {
  const sc = baseline;
  const values = { ...readControls(sc, chain("central"), baseline), aiTax: 0.4, ceilingNonroutine: 0.8,
    newTasks: 0.01, providers: 5, passThrough: 0.9, demand: "linear" };
  const req = buildRequest(sc, chain("central"), baseline, values);
  assert.deepEqual(req.scenario[1].params, {
    policy: { aiTax: 0.4 },
    groups: [{ newTaskRate: 0.008 }, { maxAutomation: 0.8, newTaskRate: 0.012 }],
  });
  assert.deepEqual(req.valueChain[1].valueChain, {
    providers: { number: { initial: 5, final: 5, halfLife: 0 } },
    adopters: { passThrough: { final: 0.9 } },
    demand: "linear",
  });
});

test("every preset value is inside its slider's range", () => {
  for (const p of site.presets) {
    const v = readControls(p.scenario, chain("central"), baseline);
    for (const c of CONTROLS.filter((x) => x.section !== "chain")) {
      assert.ok(v[c.id] >= c.min && v[c.id] <= c.max, `${p.id}: ${c.id} = ${v[c.id]}`);
    }
  }
  for (const ch of site.valueChains) {
    const v = readControls(baseline, ch, baseline);
    for (const c of CONTROLS.filter((x) => x.section === "chain")) {
      if (c.id === "openWeight" && v[c.id] >= NO_CAP) continue; // "no cap", shown at the end
      assert.ok(v[c.id] >= c.min && v[c.id] <= c.max, `${ch.id}: ${c.id} = ${v[c.id]}`);
    }
  }
});

test("URL state round-trips and is sanitised", () => {
  const own = readControls(baseline, chain("central"), baseline);
  const values = { ...own, midpoint: 2033, ubi: 0.1, demand: "linear" };
  const hash = encodeState("baseline", "central", values, own);
  assert.equal(hash, "preset=baseline&chain=central&midpoint=2033&ubi=0.1&demand=linear");
  assert.deepEqual(decodeState(`#${hash}`), {
    preset: "baseline", chain: "central", values: { midpoint: 2033, ubi: 0.1, demand: "linear" }, scales: {},
  });
  const d = decodeState("#midpoint=1e9&ubi=abc&demand=quadratic&evil=1");
  assert.deepEqual(d.values, { midpoint: 2070 });
});

test("chosen chart scales round-trip in the URL and are sanitised", () => {
  const own = readControls(baseline, chain("central"), baseline);
  const hash = encodeState("baseline", "central", own, own, { wages: "log", gdp: "linear", bad: "cubic" });
  assert.equal(hash, "preset=baseline&chain=central&scale-wages=log&scale-gdp=linear");
  assert.deepEqual(decodeState(`#${hash}`).scales, { wages: "log", gdp: "linear" });
  assert.deepEqual(decodeState("#scale-wages=cubic&scale-=log&scale-g%3Cx=log").scales, {});
  assert.deepEqual(decodeState("#preset=baseline").scales, {});
});

test("clamping snaps to the slider grid", () => {
  const c = CONTROLS.find((x) => x.id === "aiTax");
  assert.equal(clampToControl(c, 0.333), 0.33);
  assert.equal(clampToControl(c, -1), 0);
  assert.equal(clampToControl(c, 5), 0.8);
});
