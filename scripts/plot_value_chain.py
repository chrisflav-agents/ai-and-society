#!/usr/bin/env python3
"""Render the value-chain figures of docs/model.md (section 13).

Standard library only. Reads results/value-chain/<scenario>.json (written by
`ai-society value-chain`, see scripts/run-value-chain.sh) and writes static SVG
charts to docs/figures/.

    ./scripts/run-value-chain.sh
    python3 scripts/plot_value_chain.py results/value-chain docs/figures
"""

import json
import sys
from pathlib import Path
from xml.sax.saxutils import escape

sys.path.insert(0, str(Path(__file__).resolve().parent))
from plot import GRID, SURFACE, TEXT, TEXT2, nice_ticks  # noqa: E402

# Categorical slots 1-6 of the validated reference palette (light mode), in fixed order.
PALETTE = ["#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4", "#008300"]
GROUPS = [
    ("workers", "Workers"),
    ("compute", "Compute & energy"),
    ("providers", "Model providers"),
    ("intermediaries", "Intermediaries"),
    ("owners", "Owners of adopting firms"),
    ("consumers", "Consumers"),
]
COLOR = {key: PALETTE[i] for i, (key, _) in enumerate(GROUPS)}
# Label ink on each fill: white on the two dark fills, text colour on the light ones.
INK = {key: "#ffffff" if COLOR[key] in ("#2a78d6", "#008300") else TEXT for key, _ in GROUPS}
FONT = "system-ui, -apple-system, Segoe UI, Inter, sans-serif"


def header(w, h, title, subtitle, left):
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w} {h}" width="{w}" height="{h}" '
        f'font-family="{FONT}" role="img" aria-label="{escape(title)}">',
        f'<rect width="{w}" height="{h}" fill="{SURFACE}"/>',
        f'<text x="{left}" y="20" font-size="15" font-weight="600" fill="{TEXT}">{escape(title)}</text>',
        f'<text x="{left}" y="37" font-size="11.5" fill="{TEXT2}">{escape(subtitle)}</text>',
    ]


def legend(out, x, y, step=150):
    for i, (key, label) in enumerate(GROUPS):
        cx = x + (i % 3) * step
        cy = y + (i // 3) * 16
        out.append(f'<rect x="{cx}" y="{cy - 9}" width="10" height="10" rx="2" fill="{COLOR[key]}"/>')
        out.append(f'<text x="{cx + 15}" y="{cy}" font-size="11" fill="{TEXT}">{escape(label)}</text>')


def shares_chart(path, title, subtitle, runs):
    """Horizontal stacked bars of present-value shares, one bar per scenario."""
    left = max(210, 7 * max(len(run["scenario"]) for run in runs))
    right, top, bar, gap = 24, 92, 18, 8
    w = 550 + left
    h = top + len(runs) * (bar + gap) + 30
    pw = w - left - right
    out = header(w, h, title, subtitle, 16)
    legend(out, 16, 60, 190)
    for t in [0, 0.25, 0.5, 0.75, 1.0]:
        x = left + t * pw
        out.append(f'<line x1="{x:.1f}" x2="{x:.1f}" y1="{top - 4}" y2="{h - 26}" stroke="{GRID}"/>')
        out.append(f'<text x="{x:.1f}" y="{h - 12}" font-size="11" fill="{TEXT2}" '
                   f'text-anchor="middle">{t * 100:.0f}%</text>')
    for k, run in enumerate(runs):
        s = run["summary"]
        y = top + k * (bar + gap)
        out.append(f'<text x="{left - 8}" y="{y + bar / 2 + 4:.1f}" font-size="11.5" fill="{TEXT}" '
                   f'text-anchor="end">{escape(run["scenario"])}</text>')
        parts = [(key, label, max(0.0, s[key + "Share"])) for key, label in GROUPS]
        total = sum(v for _, _, v in parts) or 1
        x = left
        for key, label, v in parts:
            seg = v / total * pw
            if seg <= 0:
                continue
            width = max(seg - 2, 0.5)
            out.append(f'<rect x="{x:.1f}" y="{y}" width="{width:.1f}" height="{bar}" rx="2" '
                       f'fill="{COLOR[key]}"><title>{escape(run["scenario"])}: {escape(label)} '
                       f'{s[key + "Share"] * 100:.1f}%</title></rect>')
            if v / total >= 0.07:
                out.append(f'<text x="{x + seg / 2:.1f}" y="{y + bar / 2 + 4:.1f}" font-size="10.5" '
                           f'fill="{INK[key]}" text-anchor="middle">{v * 100:.0f}</text>')
            x += seg
    out.append("</svg>")
    Path(path).write_text("\n".join(out) + "\n")


def lines_chart(path, title, subtitle, run):
    """The six parts of the surplus over time, as shares of output."""
    w, h = 700, 400
    left, right, top, bottom = 64, 24, 92, 44
    pw, ph = w - left - right, h - top - bottom
    recs = run["records"]
    xs = [r["year"] for r in recs]
    ys = [r[key] for r in recs for key, _ in GROUPS]
    y_lo, y_hi = min(0.0, min(ys)), max(ys) * 1.05
    ticks = nice_ticks(y_lo, y_hi)
    y_lo, y_hi = min(y_lo, ticks[0]), max(y_hi, ticks[-1])

    def px(x):
        return left + (x - xs[0]) / (xs[-1] - xs[0]) * pw

    def py(y):
        return top + ph - (y - y_lo) / (y_hi - y_lo) * ph

    out = header(w, h, title, subtitle, left)
    legend(out, left, 60, 190)
    for t in ticks:
        out.append(f'<line x1="{left}" x2="{left + pw}" y1="{py(t):.1f}" y2="{py(t):.1f}" stroke="{GRID}"/>')
        out.append(f'<text x="{left - 8}" y="{py(t) + 4:.1f}" font-size="11" fill="{TEXT2}" '
                   f'text-anchor="end">{t * 100:.0f}%</text>')
    for t in nice_ticks(xs[0], xs[-1], 5):
        out.append(f'<text x="{px(t):.1f}" y="{top + ph + 18}" font-size="11" fill="{TEXT2}" '
                   f'text-anchor="middle">{int(t)}</text>')
    out.append(f'<line x1="{left}" x2="{left + pw}" y1="{py(0):.1f}" y2="{py(0):.1f}" stroke="{TEXT2}"/>')
    for key, label in GROUPS:
        d = " ".join(f"{'M' if i == 0 else 'L'}{px(r['year']):.1f},{py(r[key]):.1f}"
                     for i, r in enumerate(recs))
        out.append(f'<path d="{d}" fill="none" stroke="{COLOR[key]}" stroke-width="2" '
                   f'stroke-linejoin="round" stroke-linecap="round"/>')
        for r in recs:
            out.append(f'<circle cx="{px(r["year"]):.1f}" cy="{py(r[key]):.1f}" r="5" fill="transparent">'
                       f'<title>{escape(label)} {int(r["year"])}: {r[key] * 100:.1f}% of output</title></circle>')
    out.append("</svg>")
    Path(path).write_text("\n".join(out) + "\n")


def main(results_dir, fig_dir):
    res = Path(results_dir)
    fig = Path(fig_dir)
    fig.mkdir(parents=True, exist_ok=True)
    load = lambda n: json.loads((res / f"{n}.json").read_text())  # noqa: E731
    order = ["central", "central-baseline", "concentrated-providers", "commoditised-models",
             "compute-bottleneck", "platform-intermediaries", "strong-pass-through",
             "weak-pass-through", "automation-central", "automation-monopoly-provider",
             "automation-concentrated-chain", "automation-strong-pass-through",
             "automation-weak-pass-through"]
    note = "Provisional parameters (not yet calibrated)"
    shares_chart(fig / "value-chain-shares.svg",
                 "Who captures the AI surplus: shares of its present value",
                 note + "; discounted at 3%; negative parts drawn as zero",
                 [load(n) for n in order])
    pairs = ["central", "concentrated-providers", "automation-central",
             "automation-monopoly-provider"]
    shares_chart(fig / "value-chain-demand.svg",
                 "Sensitivity to the shape of demand: constant-elasticity vs linear",
                 note + "; same chain prices and surplus at cost; discounted at 3%",
                 [load(n + suffix) for n in pairs for suffix in ("", "-linear-demand")])
    lines_chart(fig / "value-chain-central.svg",
                "Central value chain, fast-AI economy: the parts of the AI surplus",
                note + "; share of output in each year", load("central"))
    lines_chart(fig / "value-chain-automation.svg",
                "Central value chain, full-automation economy: the parts of the AI surplus",
                note + "; share of output in each year", load("automation-central"))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "results/value-chain",
         sys.argv[2] if len(sys.argv) > 2 else "docs/figures")
