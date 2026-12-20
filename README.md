# ai-and-society

How AI may affect labour markets, wages and prosperity: an explicit, calibrated economic model
with an interactive scenario explorer.

The project has three stages: (1) a literature and data survey, a written model specification
and a reference implementation — this repository's current content; (2) calibration to data and
a back-test on historical episodes (industrial revolution, electrification, computerisation,
offshoring); (3) an interactive website where readers run the model with their own
assumptions. **All parameter values are provisional until the calibration.**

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
| `AiSociety/` | The model in Lean 4 (no dependencies, `Float` arithmetic) |
| `AiSocietyProofs/` | Proofs of the accounting identities and bounds (core Lean `grind`, no mathlib) |
| `Tests/` | `lake test`: identities, limiting cases, monotonicity, reproducibility |
| `Main.lean` | The `ai-society` command-line tool |
| `scenarios/` | Scenario files and their JSON Schema |
| `scripts/` | Run all scenarios; plot the figures in `docs/figures/` |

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
python3 scripts/plot.py results docs/figures           # figures (standard library only)
python3 scripts/plot_value_chain.py results/value-chain docs/figures
```

A 50-year run takes a few milliseconds.

## Scenarios

| File | What it assumes |
|---|---|
| `baseline` | AI capability midpoint 2040, moderate adoption, new tasks at recent pace, no new policy |
| `fast-ai` | Capability midpoint 2031, most tasks eventually automatable, fast adoption |
| `slow-adoption` | Baseline capability, slow adoption |
| `new-tasks` | Baseline with three times faster creation of new labour-intensive tasks |
| `fast-ai-retraining` | Fast AI with a retraining programme |
| `fast-ai-ai-tax-ubi` | Fast AI with a 30% AI tax and a UBI of 10% of output per adult |
| `fast-ai-working-time` | Fast AI with 10% shorter hours |
| `full-automation` | Limiting case: everything automatable, no new tasks |

Value-chain scenarios in `scenarios/value-chain/` split the gains from AI between workers,
compute and energy suppliers, model providers, intermediaries, the owners of adopting firms
and consumers ([`docs/model.md`](docs/model.md) §13).

To make your own, copy one, set `"extends"` and change what you want (see
[`docs/scenarios.md`](docs/scenarios.md)).
