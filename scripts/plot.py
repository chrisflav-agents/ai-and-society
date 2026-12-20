#!/usr/bin/env python3
"""Render the figures of docs/model.md from scenario results.

Standard library only. Reads results/<scenario>.json (written by
`ai-society run`) and writes static SVG line charts to docs/figures/.

    lake build ai-society
    for f in scenarios/*.json; do ...; done   # see scripts/run-all.sh
    python3 scripts/plot.py results docs/figures docs/calibration
"""

import json
import math
import sys
from pathlib import Path
from xml.sax.saxutils import escape

# Categorical slots in fixed order (validated reference palette, light mode).
SERIES = ["#2a78d6", "#eb6834", "#1baf7a", "#eda100"]
SURFACE = "#fcfcfb"
TEXT = "#0b0b0b"
TEXT2 = "#52514e"
GRID = "#e4e3df"

W, H = 640, 360
LEFT, RIGHT, TOP, BOTTOM = 64, 150, 48, 44


def nice_ticks(lo, hi, n=5):
    span = hi - lo
    if span <= 0:
        return [lo]
    raw = span / n
    mag = 10 ** math.floor(math.log10(raw))
    step = min((m * mag for m in (1, 2, 2.5, 5, 10) if m * mag >= raw), default=mag * 10)
    start = math.ceil(lo / step - 1e-9) * step
    ticks = []
    t = start
    while t <= hi + 1e-9 * step:
        ticks.append(round(t, 6))
        t += step
    return ticks


def fmt(v, pct):
    if pct:
        return f"{v * 100:.0f}%"
    if abs(v) >= 100:
        return f"{v:.0f}"
    if abs(v) >= 10:
        return f"{v:.0f}"
    return f"{v:g}"


def chart(path, title, subtitle, series, pct=False, log=False, y0=None, dashed=(), colors=None):
    """series: list of (label, [(year, value)]); labels in `dashed` are drawn dashed (observed
    data, as opposed to model output); `colors` maps labels to palette slots so that an entity
    keeps its color across charts."""
    xs = [x for _, pts in series for x, _ in pts]
    ys = [y for _, pts in series for _, y in pts]
    x_lo, x_hi = min(xs), max(xs)
    if log:
        y_lo = 10 ** math.floor(math.log10(min(ys)))
        y_hi = 10 ** math.ceil(math.log10(max(ys)))
        f = math.log10
        ticks = [10 ** k for k in range(int(math.log10(y_lo)), int(math.log10(y_hi)) + 1)]
    else:
        y_lo = min(ys) if y0 is None else min(y0, min(ys))
        y_hi = max(ys)
        pad = (y_hi - y_lo) * 0.05 or 0.01
        y_lo = y_lo if y0 is not None else y_lo - pad
        y_hi += pad
        f = lambda v: v
        ticks = nice_ticks(y_lo, y_hi)
        y_lo, y_hi = min(y_lo, ticks[0]), max(y_hi, ticks[-1])

    pw, ph = W - LEFT - RIGHT, H - TOP - BOTTOM

    def px(x):
        return LEFT + (x - x_lo) / (x_hi - x_lo) * pw

    def py(y):
        return TOP + ph - (f(y) - f(y_lo)) / (f(y_hi) - f(y_lo)) * ph

    out = [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
        f'font-family="system-ui, -apple-system, Segoe UI, Inter, sans-serif" role="img" aria-label="{escape(title)}">',
        f'<rect width="{W}" height="{H}" fill="{SURFACE}"/>',
        f'<text x="{LEFT}" y="20" font-size="15" font-weight="600" fill="{TEXT}">{escape(title)}</text>',
        f'<text x="{LEFT}" y="37" font-size="11.5" fill="{TEXT2}">{escape(subtitle)}</text>',
    ]
    for t in ticks:
        y = py(t)
        out.append(f'<line x1="{LEFT}" x2="{LEFT + pw}" y1="{y:.1f}" y2="{y:.1f}" stroke="{GRID}" stroke-width="1"/>')
        out.append(f'<text x="{LEFT - 8}" y="{y + 4:.1f}" font-size="11" fill="{TEXT2}" text-anchor="end">{fmt(t, pct)}</text>')
    for t in nice_ticks(x_lo, x_hi, 5):
        x = px(t)
        out.append(f'<text x="{x:.1f}" y="{TOP + ph + 18}" font-size="11" fill="{TEXT2}" text-anchor="middle">{int(t)}</text>')
    out.append(f'<line x1="{LEFT}" x2="{LEFT + pw}" y1="{TOP + ph}" y2="{TOP + ph}" stroke="{TEXT2}" stroke-width="1"/>')

    # lines, then end labels (nudged apart to avoid collisions)
    ends = []
    for i, (label, pts) in enumerate(series):
        color = SERIES[colors[label]] if colors else SERIES[i]
        d = " ".join(f"{'M' if k == 0 else 'L'}{px(x):.1f},{py(y):.1f}" for k, (x, y) in enumerate(pts))
        dash = ' stroke-dasharray="5 4"' if label in dashed else ""
        out.append(f'<path d="{d}" fill="none" stroke="{color}" stroke-width="2"{dash} stroke-linejoin="round" stroke-linecap="round"/>')
        for x, y in pts:
            out.append(
                f'<circle cx="{px(x):.1f}" cy="{py(y):.1f}" r="5" fill="transparent">'
                f'<title>{escape(label)} {int(x)}: {fmt(y, pct) if pct else f"{y:.3g}"}</title></circle>'
            )
        ends.append([py(pts[-1][1]), label, color, pts[-1]])
    ends.sort()
    for k in range(1, len(ends)):
        if ends[k][0] - ends[k - 1][0] < 14:
            ends[k][0] = ends[k - 1][0] + 14
    for y, label, color, (x_end, y_end) in ends:
        out.append(f'<circle cx="{px(x_end):.1f}" cy="{py(y_end):.1f}" r="4" fill="{color}" stroke="{SURFACE}" stroke-width="2"/>')
        dash = ' stroke-dasharray="4 3"' if label in dashed else ""
        out.append(f'<line x1="{LEFT + pw + 10}" x2="{LEFT + pw + 24}" y1="{y:.1f}" y2="{y:.1f}" '
                   f'stroke="{color}" stroke-width="2"{dash} stroke-linecap="round"/>')
        out.append(f'<text x="{LEFT + pw + 30}" y="{y + 4:.1f}" font-size="11.5" fill="{TEXT}">{escape(label)}</text>')
    out.append("</svg>")
    Path(path).write_text("\n".join(out) + "\n")


def load(results_dir, name):
    return json.loads((Path(results_dir) / f"{name}.json").read_text())


def series(results, key, group=None, label=None):
    pts = []
    for r in results["records"]:
        v = r[key] if group is None else r[key][group]
        pts.append((r["year"], v))
    return (label or results["scenario"], pts)


def compare_series(csv_path):
    """{series name: (model points, data points)} from a comparison CSV of `ai-society
    calibrate`."""
    out = {}
    lines = Path(csv_path).read_text().splitlines()[1:]
    for line in lines:
        name, year, model, data = line.rsplit(",", 3)
        m, d = out.setdefault(name, ([], []))
        m.append((float(year), float(model)))
        if data:
            d.append((float(year), float(data)))
    return out


def backtest_charts(cal_dir, fig_dir):
    base = Path(cal_dir) / "us-1980-backtest-series.csv"
    sbtc = Path(cal_dir) / "us-1980-backtest-sbtc-series.csv"
    if not base.exists() or not sbtc.exists():
        return
    A, B = compare_series(base), compare_series(sbtc)
    fig = Path(fig_dir)
    note = "US; dashed: data; model from 1980 with the observed ICT price and stock"
    m1, m2 = "model", "model + college trend"
    slots = {"data": 0, "PWT": 0, m1: 1, m2: 2, "BLS nonfarm (log)": 3}

    def trio(name, data_label="data"):
        return [(data_label, A[name][1]), (m1, A[name][0]), (m2, B[name][0])]

    ls = [("PWT", A["labour share (PWT)"][1]),
          ("BLS nonfarm (log)", A["labour share (BLS nonfarm business)"][1]),
          (m1, A["labour share (PWT)"][0]), (m2, B["labour share (PWT)"][0])]
    chart(fig / "backtest-labor-share.svg", "Back-test: change of the labour share since 1980",
          note, ls, dashed=("PWT", "BLS nonfarm (log)"), colors=slots)
    chart(fig / "backtest-premium.svg", "Back-test: college wage premium",
          "US; ratio of mean annual earnings; dashed: data", trio("college wage premium"),
          dashed=("data",), colors=slots)
    chart(fig / "backtest-wage-noncollege.svg",
          "Back-test: real wage of non-college workers (log change since 1980)",
          note, trio("real wage, non-college"), dashed=("data",), colors=slots)
    chart(fig / "backtest-wage-college.svg",
          "Back-test: real wage of college workers (log change since 1980)",
          note, trio("real wage, college"), dashed=("data",), colors=slots)
    chart(fig / "backtest-unemployment.svg", "Back-test: unemployment rate",
          "US; dashed: data; the model has no business cycle", trio("unemployment rate"),
          pct=True, y0=0, dashed=("data",), colors=slots)


def main(results_dir, fig_dir, cal_dir=None):
    Path(fig_dir).mkdir(parents=True, exist_ok=True)
    tech = ["baseline", "fast-ai", "slow-adoption", "new-tasks"]
    pol = ["fast-ai", "fast-ai-retraining", "fast-ai-ai-tax-ubi", "fast-ai-working-time"]
    T = {n: load(results_dir, n) for n in tech}
    P = {n: load(results_dir, n) for n in pol}
    note = "Calibrated to US data (calibration/us-2025.json)"
    fig = Path(fig_dir)
    chart(fig / "automation-routine.svg", "Automated share of routine tasks",
          note, [series(T[n], "automation", 0) for n in tech], pct=True, y0=0)
    chart(fig / "unemployment.svg", "Unemployment rate",
          note + "; frictional + structural (displaced, retraining)",
          [series(T[n], "unemploymentRate") for n in tech], pct=True, y0=0)
    chart(fig / "labor-share.svg", "Labour share of output",
          note, [series(T[n], "laborShare") for n in tech], pct=True)
    chart(fig / "gdp-per-adult.svg", "GDP per adult (log scale, 2025 = 1)",
          note, [series(T[n], "gdpPerAdult") for n in tech], log=True)
    chart(fig / "wage-routine.svg", "Routine workers' annual wage (2025 GDP per adult = 1)",
          note, [series(T[n], "wageByGroup", 0) for n in tech], y0=0)
    chart(fig / "policy-unemployment.svg", "Fast AI: unemployment rate under policy variants",
          note, [series(P[n], "unemploymentRate") for n in pol], pct=True, y0=0)
    chart(fig / "policy-gini.svg", "Fast AI: Gini of disposable income across household types",
          note + "; a lower bound (no within-type inequality)",
          [series(P[n], "gini") for n in pol])
    full = load(results_dir, "full-automation")
    chart(fig / "full-automation.svg", "Limiting case: full automation, no new tasks",
          "Labour share, AI-capital share and automated share of routine tasks",
          [series(full, "laborShare", label="labour share"),
           series(full, "aiCapitalShare", label="AI capital share"),
           series(full, "automation", 0, label="automated (routine)")], pct=True, y0=0)
    prov = Path(results_dir) / "provisional"
    if prov.exists():
        PB, PF = load(prov, "baseline"), load(prov, "fast-ai")
        chart(fig / "calibrated-vs-provisional.svg", "Labour share: calibrated vs. provisional parameters",
              "Baseline and fast AI; dashed: the first, uncalibrated version (scenarios/provisional)",
              [series(T["baseline"], "laborShare", label="baseline"),
               series(T["fast-ai"], "laborShare", label="fast AI"),
               series(PB, "laborShare", label="baseline (prov.)"),
               series(PF, "laborShare", label="fast AI (prov.)")], pct=True,
              dashed=("baseline (prov.)", "fast AI (prov.)"),
              colors={"baseline": 0, "baseline (prov.)": 0, "fast AI": 1, "fast AI (prov.)": 1})
    if cal_dir:
        backtest_charts(cal_dir, fig_dir)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "results",
         sys.argv[2] if len(sys.argv) > 2 else "docs/figures",
         sys.argv[3] if len(sys.argv) > 3 else "docs/calibration")
