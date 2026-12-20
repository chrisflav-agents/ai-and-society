# Scenario files

A scenario is a JSON file in `scenarios/`. The scenarios at the top level are built on the
calibrated `baseline.json`, which `ai-society calibrate calibration/us-2025.json` writes (do
not edit it by hand; change the calibration file or extend the baseline instead).
`scenarios/provisional/` keeps the first, uncalibrated version of every scenario for
comparison; `scenarios/backtest/` holds the historical back-test.

```json
{
  "schemaVersion": 1,
  "name": "baseline",
  "description": "What the scenario assumes and why.",
  "params": { "simulation": { … }, "production": { … }, … }
}
```

`params` holds every parameter of the model, grouped by block. Each key, its symbol, unit and
meaning is listed in the JSON Schema [`scenarios/schema.json`](../scenarios/schema.json) and,
with default values and sources, in [`model.md` §9](model.md#9-parameters).

## Inheritance with `extends`

A scenario can state only what differs from another one:

```json
{
  "extends": "baseline.json",
  "name": "slow-adoption",
  "description": "…",
  "params": { "adoption": { "speed": 0.04 } }
}
```

The path is relative to the extending file. The base is loaded first (it may itself extend
another file) and the scenario is merged into it: objects key by key, arrays of objects element
by element when both arrays have the same length (so `"groups": [{"newTaskRate": 0.015},
{"newTaskRate": 0.015}]` changes one field of each group), anything else is replaced.
`ai-society resolve <file>` prints the merged scenario; the schema describes that resolved form.

## Checks

When a scenario is loaded the CLI rejects:

* a `schemaVersion` other than the one the code supports (currently 1);
* missing fields and unknown fields (typos), with their path;
* values outside their domain (for example `taskShare` values that do not sum to 1, or a
  bargaining power outside `(0, 1)`) — see `Params.validate`.

## Versioning

Scenario files are versioned with the repository. A change to the meaning or the set of
parameters increments `schemaVersion` in `AiSociety/Params.lean` and in the schema, and all
files in `scenarios/` are migrated in the same commit. Results files record the scenario
name, the fully resolved parameters and `schemaVersion`, so a result can always be traced to
the inputs that produced it.

## Results

`ai-society run <scenario> --out <file.json> [--csv <file.csv>]` writes

```json
{
  "schemaVersion": 1,
  "scenario": "baseline",
  "description": "…",
  "groups": ["routine", "nonroutine"],
  "params": { … resolved parameters … },
  "records": [ { "year": 2025, "gdpPerAdult": 1, "unemploymentRate": 0.0335, … }, … ]
}
```

with one record per calendar year (fields documented in `YearRecord`,
`AiSociety/Model.lean`). Per-group series (`wageByGroup`, `unemploymentRateByGroup`,
`automation`, …) are arrays in the order of `groups`. The CSV has one row per year and one
column per series and group (`wage_routine`, `wage_nonroutine`, …). Money values are relative
to GDP per adult in the initial year.

## Value-chain scenarios

A value-chain scenario (`scenarios/value-chain/*.json`, model in `docs/model.md` §13) names the
economy it runs on and the parameters of the value chain:

```json
{
  "schemaVersion": 1,
  "name": "central",
  "description": "…",
  "economy": "../fast-ai.json",
  "valueChain": {
    "costShares": { "compute": 0.5, "provider": 0.2, "intermediary": 0.3 },
    "compute": { "markup": { "initial": 1.5, "final": 0.3, "halfLife": 4 } },
    "providers": { "number": …, "fixedCostShare": 0.0005, "openWeightPremium": …, "openWeightShare": … },
    "intermediaries": { "number": …, "inHousePremium": 0.3 },
    "adopters": { "passThrough": { "initial": 0.3, "final": 0.7, "halfLife": 5 } },
    "discountRate": 0.03
  }
}
```

`economy` is a path relative to the directory of the file being run (also when it is inherited
through `"extends"`). The optional `valueChain.demand` is `"isoelastic"` (default) or
`"linear"` (the sensitivity check of `docs/model.md` §13). Time-varying parameters are paths `{initial, final, halfLife}` (years;
`halfLife ≤ 0` means constant at `final`). `ai-society value-chain <file> --out <json> [--csv
<csv>]` writes `{schemaVersion, scenario, description, economy, valueChain, summary, records}`:
`records` has one entry per year with the parts of the surplus as shares of that year's output
(`YearRecord` in `AiSociety/ValueChain/Model.lean`), `summary` their present values and shares.
