# ai-and-society

How AI may affect labour markets, wages and prosperity: an explicit, calibrated economic model
with an interactive scenario explorer.

The project has three stages, all in this repository: (1) a literature and data survey, a
written model specification and a reference implementation; (2) calibration to data and a
back-test on a historical episode; (3) an interactive website where readers run the model with
their own assumptions. The website runs the Lean model itself, compiled to WebAssembly, in the
reader's browser ([`web/README.md`](web/README.md)).

**Status.** The baseline is calibrated to US data (2015–2024) with documented uncertainty and
sensitivity ([`docs/calibration.md`](docs/calibration.md)). A back-test on computerisation
(US, 1980–2024) fits output growth and the ICT-capital path. It gets the direction of the
college wage premium and the size of the labour-share decline wrong unless a skill-biased
productivity trend is added by hand. Read scenario results as quantified mechanisms under
stated assumptions, not forecasts.

## The model in one paragraph

Output is produced from traditional capital and a continuum of tasks. Each task is done either
by workers of a skill group or, once automated, by AI capital. An AI capability frontier makes
more tasks automatable; firms adopt automation where it is cheaper than labour, at a finite
speed; new labour-intensive tasks keep appearing; AI also makes workers more productive in the
tasks they keep. Each skill group has a search-and-matching labour market: workers displaced by
automation must retrain before they can look for work again, and unemployed workers drift to
better-paid groups. Households save, the government taxes labour, capital and AI and pays
benefits, a universal basic income and retraining. The model reports unemployment (frictional
and structural), wages by group, the labour share, GDP and consumption per adult and a Gini
coefficient, year by year. Every equation and parameter is in [`docs/model.md`](docs/model.md).

## Structure

| Path | Content |
|---|---|
| [`docs/survey.md`](docs/survey.md) | Literature and data survey |
| [`docs/model.md`](docs/model.md) | Model specification: equations, parameters, sources, limitations, results |
| [`docs/value-capture.md`](docs/value-capture.md) | Survey: who captures the gains from AI along the value chain |
| [`docs/scenarios.md`](docs/scenarios.md) | Scenario file format and results format |
| [`docs/calibration.md`](docs/calibration.md) | Data, calibration method, estimates, uncertainty, sensitivity, back-test |
| `docs/calibration/` | Generated calibration reports and compared series |
| `data/` | Processed data series with sources and licences ([`data/README.md`](data/README.md)) |
| `calibration/` | Calibration files: data targets, estimated parameters, sensitivity ranges |
| `AiSociety/` | The model in Lean 4 (no dependencies, `Float` arithmetic) |
| `AiSocietyProofs/` | Proofs of the accounting identities and bounds (core Lean `grind`, no mathlib) |
| `Tests/` | `lake test`: identities, limiting cases, monotonicity, reproducibility |
| `Main.lean` | The `ai-society` command-line tool |
| `scenarios/` | Calibrated scenarios and their JSON Schema; `provisional/`: the first, uncalibrated version; `backtest/`: the 1980–2024 back-test |
| `scripts/` | Fetch the data; calibrate; run all scenarios; plot the figures in `docs/figures/`; build the website |
| `web/` | The scenario website: pages, charts, the WebAssembly build of the model and its tests ([`web/README.md`](web/README.md)) |

## Running it

You need [elan](https://github.com/leanprover/elan); the Lean version is pinned in
`lean-toolchain`.

```sh
lake build                     # model, proofs and CLI
lake test                      # test suite
lake exe ai-society run scenarios/baseline.json --out results/baseline.json --csv results/baseline.csv
lake exe ai-society resolve scenarios/fast-ai.json     # show a scenario with all parameters
lake exe ai-society value-chain scenarios/value-chain/central.json --out results/vc.json
./scripts/run-all.sh           # all scenarios → results/
./scripts/run-value-chain.sh   # all value-chain scenarios → results/value-chain/
python3 -I scripts/plot.py results docs/figures docs/calibration   # figures (standard library only)
python3 -I scripts/plot_value_chain.py results/value-chain docs/figures
python3 -I scripts/fetch_data.py    # download and process the data (standard library only)
./scripts/calibrate-all.sh     # re-run all calibrations (about half an hour)
./scripts/fetch-wasm-deps.sh && source .wasm-deps/emsdk/emsdk_env.sh && ./scripts/build-site.sh
                               # the website → _site/ (see web/README.md)
lake exe ai-society calibrate calibration/us-2025.json --no-write --report /tmp/report.md
```

A 50-year run takes a few milliseconds.

## Scenarios

| File | What it assumes |
|---|---|
| `baseline` | Calibrated to the US; AI capability midpoint 2040, adoption at the median speed of past technologies, new tasks at recent pace, no new policy |
| `fast-ai` | Capability midpoint 2031, most tasks eventually automatable, fast adoption, AI capital 10% cheaper each year |
| `slow-adoption` | Baseline capability, slow adoption |
| `new-tasks` | Baseline with three times faster creation of new labour-intensive tasks |
| `fast-ai-retraining` | Fast AI with a retraining programme |
| `fast-ai-ai-tax-ubi` | Fast AI with a 30% AI tax and a UBI of 10% of output per adult |
| `fast-ai-working-time` | Fast AI with 10% shorter hours |
| `full-automation` | Limiting case: everything automatable, no new tasks |
| `backtest/computerisation` | US 1980–2024 with ICT as AI capital (back-test) |
| `backtest/computerisation-sbtc` | The same with an estimated college-specific productivity trend |

Value-chain scenarios in `scenarios/value-chain/` split the gains from AI between workers,
compute and energy suppliers, model providers, intermediaries, the owners of adopting firms
and consumers ([`docs/model.md`](docs/model.md) §13).

To make your own, copy one, set `"extends"` and change what you want (see
[`docs/scenarios.md`](docs/scenarios.md)).
