// Scenario explorer: controls, model runs (in a worker) and charts.
import {
  CONTROLS, SECTIONS, SURPLUS_PARTS, backtestModelSeries, buildRequest, decodeState,
  encodeState, readControls, series,
} from "./model.mjs";
import { lineChart, stackedArea, stackedBars } from "./charts.mjs";
import { BACKTEST_INFO, CHART_INFO, chartInfo } from "./info.mjs";

const $ = (id) => document.getElementById(id);

const COLORS = {
  yours: "var(--series-1)", compare: "var(--series-2)", baseline: "var(--ink-baseline)",
  data: "var(--ink-data)", groups: ["var(--series-1)", "var(--series-3)"],
  parts: ["var(--series-1)", "var(--series-2)", "var(--series-3)", "var(--series-4)",
    "var(--series-5)", "var(--series-7)"],
};

const fmt = {
  pct: (d = 1) => (v) => `${(v * 100).toFixed(d)}%`,
  num: (d = 2) => (v) => v.toFixed(d),
  times: (v, precise) => `${v.toFixed(precise || v < 10 ? 2 : 0)}×`,
};

// ---------------------------------------------------------------------------------------------
// Model worker

const INIT_TIMEOUT_MS = 60_000;
const worker = new Worker(new URL("./worker.mjs", import.meta.url), { type: "module" });
const pending = new Map();
let nextId = 0;
let initFailure = null;
let markReady, markFailed;
// Settles once the worker has loaded the model, or rejects if it fails or takes too long, so no
// request is left waiting for a model that will never answer.
const ready = new Promise((resolve, reject) => { markReady = resolve; markFailed = reject; });
ready.catch(() => {});
const initTimer = setTimeout(
  () => failWorker(`it did not start within ${INIT_TIMEOUT_MS / 1000} seconds`), INIT_TIMEOUT_MS);
function failWorker(reason) {
  if (initFailure) return;
  initFailure = new Error(`The model failed to load: ${reason}`);
  clearTimeout(initTimer);
  markFailed(initFailure);
  for (const p of pending.values()) p.reject(initFailure);
  pending.clear();
  worker.terminate();
  setStatus(initFailure.message, true);
}
worker.onmessage = ({ data }) => {
  if (data.ready) { clearTimeout(initTimer); markReady(); return; }
  if (data.initError !== undefined) { failWorker(data.initError); return; }
  const p = pending.get(data.id);
  if (!p) return;
  pending.delete(data.id);
  if (data.error) p.reject(new Error(data.error)); else p.resolve(data.response);
};
worker.onerror = (e) => { e.preventDefault(); failWorker(e.message || "the worker script could not be loaded"); };
worker.onmessageerror = () => failWorker("a message from the worker could not be read");
const runModel = async (request) => {
  await ready;
  return new Promise((resolve, reject) => {
    if (initFailure) { reject(initFailure); return; }
    const id = nextId++;
    pending.set(id, { resolve, reject });
    worker.postMessage({ id, request });
  });
};

// ---------------------------------------------------------------------------------------------
// State

let site, state, presetValues;
let baselineRun, compareRun, yoursRun;

const presetById = (id) => site.presets.find((p) => p.id === id);
const chainById = (id) => site.valueChains.find((c) => c.id === id);
const baselineScenario = () => presetById(site.baseline).scenario;

function setStatus(text, error = false) {
  const s = $("status");
  s.textContent = text;
  s.classList.toggle("error", error);
}

function optionList(select, items, selected) {
  for (const it of items) {
    const o = document.createElement("option");
    o.value = it.id;
    o.textContent = it.label;
    if (it.id === selected) o.selected = true;
    select.appendChild(o);
  }
}

// ---------------------------------------------------------------------------------------------
// Controls

function buildControls() {
  const groups = { "": $("sliders"), chain: $("chain-sliders") };
  for (const section of SECTIONS) {
    const parent = section.id === "chain" ? groups.chain : groups[""];
    const fs = document.createElement("fieldset");
    fs.className = "slider-group";
    const lg = document.createElement("legend");
    lg.textContent = section.title;
    fs.appendChild(lg);
    for (const c of CONTROLS.filter((x) => x.section === section.id)) {
      const wrap = document.createElement("div");
      wrap.className = "slider";
      const label = document.createElement("label");
      label.htmlFor = `c-${c.id}`;
      label.textContent = c.label;
      const out = document.createElement("output");
      out.id = `o-${c.id}`;
      out.htmlFor = `c-${c.id}`;
      const input = document.createElement("input");
      Object.assign(input, { type: "range", id: `c-${c.id}`, min: c.min, max: c.max, step: c.step });
      input.setAttribute("aria-describedby", `h-${c.id}`);
      const help = document.createElement("p");
      help.className = "help";
      help.id = `h-${c.id}`;
      help.textContent = c.help;
      input.addEventListener("input", () => {
        state.values[c.id] = Number(input.value);
        out.textContent = c.format(state.values[c.id]);
        input.setAttribute("aria-valuetext", out.textContent);
        changed();
      });
      const head = document.createElement("div");
      head.className = "slider-head";
      head.append(label, out);
      wrap.append(head, input, help);
      fs.appendChild(wrap);
    }
    parent.appendChild(fs);
  }
}

function showControls() {
  for (const c of CONTROLS) {
    const v = state.values[c.id];
    const input = $(`c-${c.id}`);
    input.value = v;
    $(`o-${c.id}`).textContent = c.format(v);
    input.setAttribute("aria-valuetext", c.format(v));
    // Values of a preset outside the slider's range are kept until the slider is moved.
    input.closest(".slider").classList.toggle("modified", v !== presetValues[c.id]);
  }
  for (const r of document.querySelectorAll('input[name="demand"]')) r.checked = r.value === state.values.demand;
  $("preset-description").textContent = presetById(state.preset).description;
  $("chain-description").textContent = chainById(state.chain).description;
}

function loadPreset(presetId, chainId, overrides = {}) {
  state.preset = presetId;
  state.chain = chainId;
  presetValues = readControls(presetById(presetId).scenario, chainById(chainId), baselineScenario());
  state.values = { ...presetValues, ...overrides };
  showControls();
}

// ---------------------------------------------------------------------------------------------
// Runs

let running = false, again = false;
async function runYours() {
  if (running) { again = true; return; }
  running = true;
  $("results").classList.add("busy");
  try {
    const p = presetById(state.preset);
    yoursRun = await runModel(buildRequest(p.scenario, chainById(state.chain), baselineScenario(), state.values));
    setStatus(`Your scenario: ${p.label}${isModified() ? ", modified" : ""}. Computed in your browser.`);
    render();
  } catch (e) {
    setStatus(e === initFailure ? e.message : `These settings are not a valid scenario: ${e.message}`, true);
  } finally {
    running = false;
    $("results").classList.remove("busy");
    if (again) { again = false; runYours(); }
  }
}

const isModified = () => Object.keys(state.values).some((k) => state.values[k] !== presetValues[k]);

async function runCompare() {
  const id = $("compare").value;
  if (!id) { compareRun = null; render(); return; }
  const p = presetById(id);
  const vc = chainById(site.defaultValueChain);
  compareRun = { label: p.label, ...(await runModel(buildRequest(p.scenario, vc, baselineScenario(), {}))) };
  render();
}

const stateUrl = () => `#${encodeState(state.preset, state.chain, state.values, presetValues, state.scales)}`;

let hashTimer;
function writeHash() {
  clearTimeout(hashTimer);
  hashTimer = setTimeout(() => history.replaceState(null, "", stateUrl()), 300);
}

function changed() {
  for (const c of CONTROLS) $(`c-${c.id}`).closest(".slider").classList.toggle("modified", state.values[c.id] !== presetValues[c.id]);
  writeHash();
  runYours();
  if ($("backtest-structure").checked) runBacktest();
}

// ---------------------------------------------------------------------------------------------
// Rendering

function compareSeries(build) {
  const out = [{ ...build(yoursRun.economy), label: "Your scenario", color: COLORS.yours, style: "solid" },
    { ...build(baselineRun.economy), label: "Baseline", color: COLORS.baseline, style: "dashed" }];
  if (compareRun) out.push({ ...build(compareRun.economy), label: compareRun.label, color: COLORS.compare, style: "dotted" });
  return out;
}

/** Explanation of the chart in the container `chart-<key>`. */
const info = (id) => chartInfo(CHART_INFO[id.replace(/^chart-/, "")]);

// Charts with a linear/log toggle: the reader's choice, else the chart's default, which for wages
// is log when they span more than 1.5 orders of magnitude.
const scaleOptions = (key, fallback) => ({
  scaleToggle: true, yScale: state.scales[key] ?? fallback,
  onScaleChange: (s) => { state.scales[key] = s; writeHash(); },
});

function single(id, title, subtitle, field, yFormat, opts = {}) {
  lineChart($(id), {
    title, subtitle, yFormat, info: info(id), ...opts,
    series: compareSeries((run) => ({ points: series(run.records, field) })),
  });
}

function tile(parent, label, value, note) {
  const d = document.createElement("div");
  d.className = "tile";
  const l = document.createElement("p"); l.className = "tile-label"; l.textContent = label;
  const v = document.createElement("p"); v.className = "tile-value"; v.textContent = value;
  const n = document.createElement("p"); n.className = "tile-note"; n.textContent = note;
  d.append(l, v, n);
  parent.appendChild(d);
}

function peak(records, field) {
  return records.reduce((best, r) => (r[field] > best[field] ? r : best), records[0]);
}

function render() {
  if (!yoursRun || !baselineRun) return;
  const yr = yoursRun.economy.records, br = baselineRun.economy.records;
  const last = yr[yr.length - 1], blast = br[br.length - 1];
  const tiles = $("tiles");
  tiles.replaceChildren();
  tile(tiles, `GDP per adult in ${last.year}`, `${fmt.times(last.gdpPerAdult)} 2025`,
    `Baseline ${fmt.times(blast.gdpPerAdult)}`);
  const pk = peak(yr, "unemploymentRate"), bpk = peak(br, "unemploymentRate");
  tile(tiles, "Peak unemployment", `${fmt.pct(1)(pk.unemploymentRate)} in ${pk.year}`,
    `Baseline ${fmt.pct(1)(bpk.unemploymentRate)} in ${bpk.year}`);
  tile(tiles, `Labour share in ${last.year}`, fmt.pct(1)(last.laborShare), `Baseline ${fmt.pct(1)(blast.laborShare)}`);
  const vc = yoursRun.valueChain?.summary, bvc = baselineRun.valueChain?.summary;
  if (vc) tile(tiles, "Workers' share of the gain from AI", fmt.pct(0)(vc.workersShare),
    `Baseline ${fmt.pct(0)(bvc.workersShare)}; present value at ${fmt.pct(0)(vc.discountRate)}`);

  single("chart-unemployment", "Unemployment rate", "Frictional and structural, all workers",
    "unemploymentRate", fmt.pct(1), { yZero: true });

  const groups = yoursRun.economy.groups;
  const groupLabel = ["Routine (no degree)", "Non-routine (degree)"];
  const wageSeries = (field, fmtLabel) => {
    const out = [];
    const runs = [[yoursRun, "", "solid"], [baselineRun, "baseline", "dashed"]];
    if (compareRun) runs.push([compareRun, compareRun.label, "dotted"]);
    for (const [run, name, style] of runs) {
      groups.forEach((g, i) => out.push({
        label: `${groupLabel[i] ?? g}${name ? `, ${name}` : ""}`, color: COLORS.groups[i], style,
        points: series(run.economy.records, field, i),
      }));
    }
    return out;
  };
  lineChart($("chart-wages"), {
    title: "Wages by group", subtitle: "Per worker, relative to GDP per adult in 2025", info: info("chart-wages"),
    yFormat: fmt.num(2), series: wageSeries("wageByGroup"), ...scaleOptions("wages", "auto"),
  });
  lineChart($("chart-automation"), {
    title: "Tasks done by AI", subtitle: "Share of each group's tasks automated", info: info("chart-automation"),
    yFormat: fmt.pct(0), yZero: true, series: wageSeries("automation"),
  });
  single("chart-labour-share", "Labour share", "Wages and salaries as a share of output",
    "laborShare", fmt.pct(1));
  single("chart-gdp", "GDP per adult", "2025 = 1", "gdpPerAdult",
    (v, precise) => (precise ? v.toFixed(2) : String(Number(v.toPrecision(3)))), scaleOptions("gdp", "log"));
  single("chart-gini", "Inequality: Gini coefficient of income", "Between household types (a lower bound)",
    "gini", fmt.num(3));
  single("chart-interest", "Interest rate", "Real return on capital", "interestRate", fmt.pct(1));

  // Labels inside the light segments (aqua, yellow, magenta) use dark ink.
  const parts = SURPLUS_PARTS.map((p, i) => ({ ...p, color: COLORS.parts[i], ink: [2, 3, 4].includes(i) ? "#0b0b0b" : "#fff" }));
  if (vc) {
    const rows = [{ label: `Your scenario (${chainById(state.chain).label} value chain)`, values: parts.map((p) => vc[`${p.key}Share`]) },
      { label: `Baseline (${chainById(site.defaultValueChain).label} value chain)`, values: parts.map((p) => bvc[`${p.key}Share`]) }];
    if (compareRun?.valueChain) rows.push({ label: compareRun.label, values: parts.map((p) => compareRun.valueChain.summary[`${p.key}Share`]) });
    stackedBars($("chart-split"), {
      title: "Split of the gain from AI, 2025–2075", subtitle: "Shares of its present value", info: info("chart-split"),
      format: fmt.pct(0), parts, rows,
    });
    const recs = yoursRun.valueChain.records;
    stackedArea($("chart-split-time"), {
      title: "The gain from AI over time, your scenario", subtitle: "Each part as a share of that year's output",
      info: info("chart-split-time"),
      yFormat: fmt.pct(1), parts, xs: recs.map((r) => r.year), values: recs.map((r) => parts.map((p) => r[p.key])),
    });
  }
}

// ---------------------------------------------------------------------------------------------
// Back-test

const BACKTEST_CHARTS = [
  ["labour share (PWT)", "Labour share", "Change since 1980 (PWT)", fmt.pct(1)],
  ["college wage premium", "College wage premium", "Mean earnings, degree / no degree", fmt.num(2)],
  ["real wage, non-college", "Real wage, no degree", "Log change since 1980", fmt.num(2)],
  ["real wage, college", "Real wage, degree", "Log change since 1980", fmt.num(2)],
  ["unemployment rate", "Unemployment rate", "Level", fmt.pct(1)],
  ["ICT capital / output", "ICT capital / output", "Level", fmt.num(2)],
  ["output per adult", "Output per adult", "Log change since 1980", fmt.num(2)],
];

let backtestRunning = false, backtestAgain = false;
async function runBacktest() {
  if (backtestRunning) { backtestAgain = true; return; }
  backtestRunning = true;
  const status = $("backtest-status");
  try {
    const mine = $("backtest-structure").checked;
    const patch = mine ? { production: { taskElasticity: state.values.sigma, skillElasticity: state.values.sigmaL } } : {};
    const runs = [];
    for (const v of site.backtest.variants) {
      runs.push({ label: v.label, run: await runModel({ scenario: [v.scenario, { params: patch }] }) });
    }
    status.textContent = mine
      ? `Model runs with your σ = ${state.values.sigma.toFixed(2)} and σ_L = ${state.values.sigmaL.toFixed(2)}.`
      : "Model runs with the back-test calibration.";
    const parent = $("backtest-charts");
    for (const [name, title, subtitle, yFormat] of BACKTEST_CHARTS) {
      const spec = site.backtest.series.find((s) => s.name === name);
      let card = parent.querySelector(`[data-series="${CSS.escape(name)}"]`);
      if (!card) {
        card = document.createElement("div");
        card.className = "card";
        card.dataset.series = name;
        parent.appendChild(card);
      }
      lineChart(card, {
        title, subtitle, yFormat, height: 190, info: chartInfo(BACKTEST_INFO[name]),
        series: [
          { label: "Data", color: COLORS.data, style: "solid", points: spec.data },
          ...runs.map((r, i) => ({
            label: `Model: ${r.label.toLowerCase()}`, color: i ? COLORS.compare : COLORS.yours,
            style: i ? "dotted" : "dashed", points: backtestModelSeries(r.run.economy.records, spec),
          })),
        ],
      });
    }
  } catch (e) {
    status.textContent = e === initFailure ? e.message : `The back-test failed with these values: ${e.message}`;
  } finally {
    backtestRunning = false;
    if (backtestAgain) { backtestAgain = false; runBacktest(); }
  }
}

// ---------------------------------------------------------------------------------------------
// Start

async function main() {
  site = await (await fetch("data/site.json")).json();
  const fromHash = decodeState(location.hash);
  state = { scales: fromHash.scales };
  const preset = presetById(fromHash.preset) ? fromHash.preset : site.baseline;
  const chain = chainById(fromHash.chain) ? fromHash.chain : site.defaultValueChain;
  optionList($("preset"), site.presets, preset);
  optionList($("compare"), site.presets.filter((p) => p.id !== site.baseline), "");
  optionList($("chain"), site.valueChains, chain);
  buildControls();
  loadPreset(preset, chain, fromHash.values);

  $("preset").addEventListener("change", (e) => { loadPreset(e.target.value, state.chain); changed(); });
  $("chain").addEventListener("change", (e) => {
    const kept = Object.fromEntries(CONTROLS.filter((c) => c.section !== "chain").map((c) => [c.id, state.values[c.id]]));
    loadPreset(state.preset, e.target.value, kept);
    changed();
  });
  $("compare").addEventListener("change", runCompare);
  for (const r of document.querySelectorAll('input[name="demand"]')) {
    r.addEventListener("change", () => { state.values.demand = r.value; changed(); });
  }
  $("reset").addEventListener("click", () => { loadPreset(state.preset, state.chain); changed(); });
  $("share").addEventListener("click", async () => {
    const url = `${location.origin}${location.pathname}${stateUrl()}`;
    try {
      await navigator.clipboard.writeText(url);
      $("share-status").textContent = "Link copied.";
    } catch {
      $("share-status").textContent = url;
    }
  });
  $("backtest-structure").addEventListener("change", runBacktest);

  const base = presetById(site.baseline);
  baselineRun = await runModel(buildRequest(base.scenario, chainById(site.defaultValueChain), base.scenario, {}));
  await runYours();
  runBacktest();
}

main().catch((e) => setStatus(e === initFailure ? e.message : `The explorer failed to start: ${e.message}`, true));
