// Every chart has an explanation, and every "More in the methods" link resolves to an id in
// methods.html. Reads only the sources in web/, so it runs without building the site.
import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { BACKTEST_INFO, CHART_INFO, METHODS_PAGE, chartInfo } from "../js/info.mjs";

const WEB = path.join(path.dirname(fileURLToPath(import.meta.url)), "..");
const read = (file) => fs.readFileSync(path.join(WEB, file), "utf8");
const ids = (html) => new Set([...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));
const entries = [...Object.entries(CHART_INFO), ...Object.entries(BACKTEST_INFO)];

test("every chart info link resolves to an id in methods.html", () => {
  const methodsIds = ids(read(METHODS_PAGE));
  for (const [chart, entry] of entries) {
    const { href } = chartInfo(entry);
    const [page, anchor] = href.split("#");
    assert.equal(page, METHODS_PAGE, chart);
    assert.ok(methodsIds.has(anchor), `${chart}: no id "${anchor}" in ${METHODS_PAGE}`);
  }
});

test("every chart of the explorer has an explanation", () => {
  const charts = [...ids(read("index.html"))].filter((id) => id.startsWith("chart-")).map((id) => id.slice(6));
  assert.ok(charts.length >= 9);
  assert.deepEqual(charts.sort(), Object.keys(CHART_INFO).sort());
});

test("every back-test chart has an explanation", () => {
  const app = read("js/app.mjs");
  const block = app.match(/const BACKTEST_CHARTS = \[([\s\S]*?)\n\];/)[1];
  const names = [...block.matchAll(/^\s*\["([^"]+)"/gm)].map((m) => m[1]);
  assert.ok(names.length >= 7);
  assert.deepEqual(names.sort(), Object.keys(BACKTEST_INFO).sort());
});

test("explanations are a few plain sentences", () => {
  for (const [chart, { text }] of entries) {
    const sentences = text.split(/(?<=[.!?])\s+(?=[A-Z])/).length;
    assert.ok(sentences >= 2 && sentences <= 5, `${chart}: ${sentences} sentences`);
  }
});
