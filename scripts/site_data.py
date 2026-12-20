#!/usr/bin/env python3
"""Write the input data of the scenario website: python3 -I scripts/site_data.py <out.json>

The site runs the model itself (compiled to WebAssembly, web/wasm/); this file only gives it
the starting points: the resolved scenarios (presets), the value-chain structures, and the
observed series of the computerisation back-test. Scenarios are resolved by the CLI
(`ai-society resolve`, `resolve-value-chain`), so `extends` has one implementation. No
model output is written here.

Output is deterministic (sorted keys, no timestamps): running it twice gives the same file.
"""

import json
import pathlib
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
CLI = ROOT / ".lake/build/bin/ai-society"

# Economy presets in display order: (file in scenarios/, short label).
PRESETS = [
    ("baseline", "Baseline (calibrated)"),
    ("fast-ai", "Fast AI"),
    ("slow-adoption", "Slow adoption"),
    ("new-tasks", "More new tasks"),
    ("fast-ai-retraining", "Fast AI + retraining"),
    ("fast-ai-ai-tax-ubi", "Fast AI + AI tax and UBI"),
    ("fast-ai-working-time", "Fast AI + shorter hours"),
    ("full-automation", "Full automation (limiting case)"),
]

# Value-chain structures (scenarios/value-chain/), independent of the economy they were
# written for: the site applies them to the reader's economy. Linear-demand variants are
# reached with the demand switch instead.
VALUE_CHAINS = [
    ("central", "Central"),
    ("commoditised-models", "Commoditised models"),
    ("compute-bottleneck", "Compute bottleneck"),
    ("concentrated-providers", "Concentrated providers"),
    ("platform-intermediaries", "Platform intermediaries"),
    ("strong-pass-through", "Strong pass-through"),
    ("weak-pass-through", "Weak pass-through"),
    ("automation-monopoly-provider", "Monopoly provider"),
    ("automation-concentrated-chain", "Concentrated chain"),
]

BACKTEST = [
    ("computerisation", "Back-test", "us-1980-backtest"),
    ("computerisation-sbtc", "Back-test with skill-biased trend", "us-1980-backtest-sbtc"),
]


def cli(*args):
    r = subprocess.run([CLI, *args], cwd=ROOT, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"ai-society {' '.join(args)} failed:\n{r.stderr}")
    return json.loads(r.stdout)


def observed_series(name):
    """Observed back-test series (the `data` column the calibration writes)."""
    path = ROOT / "docs/calibration" / f"{name}-series.csv"
    out = {}
    lines = path.read_text().splitlines()
    assert lines[0] == "series,year,model,data", path
    for line in lines[1:]:
        # Series names contain commas and are not quoted: split from the right.
        series, year, _model, data = line.rsplit(",", 3)
        if data != "":
            out.setdefault(series, []).append([int(year), float(data)])
    return out


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__.strip().split("\n")[0])
    if not CLI.exists():
        sys.exit(f"{CLI} missing: run `lake build ai-society` first")

    presets = []
    for name, label in PRESETS:
        sc = cli("resolve", f"scenarios/{name}.json")
        presets.append({"id": name, "label": label, "description": sc["description"],
                        "scenario": sc})

    chains = []
    for name, label in VALUE_CHAINS:
        vc = cli("resolve-value-chain", f"scenarios/value-chain/{name}.json")
        vc["economy"] = ""  # the site supplies the economy
        chains.append({"id": name, "label": label, "description": vc["description"],
                       "valueChain": vc})

    spec = json.loads((ROOT / "calibration/us-1980-backtest.json").read_text())
    observed = observed_series(BACKTEST[0][2])
    series = [{"name": c["name"], "transform": c["transform"], "baseYear": c["baseYear"],
               "model": c["model"], "data": observed.get(c["name"], [])}
              for c in spec["compare"]]
    variants = [{"id": name, "label": label, "scenario": cli("resolve", f"scenarios/backtest/{name}.json")}
                for name, label, _ in BACKTEST]

    site = {"schemaVersion": 1, "baseline": "baseline", "defaultValueChain": "central",
            "presets": presets, "valueChains": chains,
            "backtest": {"variants": variants, "series": series}}
    out = pathlib.Path(sys.argv[1])
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(site, sort_keys=True, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main()
