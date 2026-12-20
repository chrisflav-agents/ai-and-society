# Calibration and historical back-test

This document describes how the model's parameters are set from data, how uncertain they are,
how much the scenario results depend on the parameters that the data do not pin down, and how
the model does on a historical transition. The model is specified in [`model.md`](model.md);
the literature behind the choices is in [`survey.md`](survey.md); the data are described in
[`data/README.md`](../data/README.md).

Everything here is reproducible from the repository:

```sh
python3 -I scripts/fetch_data.py   # data/: download (cached in data/raw/) and process
./scripts/calibrate-all.sh         # calibration/*.json → scenarios, docs/calibration/*.md
./scripts/run-all.sh && python3 -I scripts/plot.py results docs/figures docs/calibration
```

The generated reports — with every number, data source, standard error and sensitivity
row — are [`calibration/us-2025.md`](calibration/us-2025.md) (the baseline),
[`calibration/us-1980-backtest.md`](calibration/us-1980-backtest.md) and
[`calibration/us-1980-backtest-sbtc.md`](calibration/us-1980-backtest-sbtc.md) (the
back-test). The numbers quoted below are taken from them. `lake test` checks that re-running
the baseline calibration reproduces `scenarios/baseline.json` and that the committed
back-test scenarios reproduce their targeted moments. CI re-runs all calibrations and fails
if a scenario or a report changes.

## 1. Data

`scripts/fetch_data.py` (standard library only) downloads the series named in the survey and
writes small annual CSVs to `data/`. Each starts with comment lines that record the source,
licence, method, the retrieval date (2026-12-20) and the SHA-256 of the raw file. The raw
downloads (80 MB) are cached in `data/raw/` and not committed. The main series:

| Use | Series | Source |
|---|---|---|
| labour share | `labsh`, US and four other economies, 1950–2023 | Penn World Table 11.0 |
| labour share (alternatives) | compensation of employees / GDP; nonfarm business labour share; ILO adjusted labour income share | BEA NIPA; BLS Productivity and Costs; ILOSTAT |
| capital, depreciation | capital–output ratio, depreciation rate | PWT 11.0 |
| AI capital | ICT (information processing equipment + software): net stock, depreciation, real stock, relative price | BEA Fixed Assets Accounts |
| investment, growth | gross domestic investment / GDP; real GDP per capita; population | BEA NIPA |
| labour market | unemployment rate; job-finding and separation hazards (Shimer 2012 method from unemployment by duration); unemployment and labour force by education | BLS Current Population Survey (via DBnomics) |
| wages by skill | mean annual earnings by education 1975–2024; median weekly earnings by education 2000– | Census CPS Table A-3; BLS |
| adoption speed | adoption shares of 45 household technologies, 1860– | Comin & Hobijn (2004) via Our World in Data |
| cross-checks | unemployment in the EU and OECD countries | Eurostat `une_rt_a`; OECD |
| industrial revolution | output, employment, capital, four real-wage series, labour share, 1700–1913 | Bank of England millennium dataset v3.1; Clark (2010) |

`data/README.md` also records how the survey's series codes were verified. ILOSTAT's indicator
is `LAP_2GDP_NOC_RT_A` (ILO modelled estimates, 2004–2026), and its US values are all imputed.
FRED refuses automated downloads from the sandbox, so we fetch the BLS and BEA series it
republishes; the euro-area code in Eurostat is now `EA21`.

## 2. Method

A calibration file (`calibration/*.json`) names a base scenario and sorts the parameters into
three kinds.

1. **Set from data** (`assigned`). The parameter has a direct empirical counterpart and is a
   statistic of a data series. Examples: the job-finding hazard `f₀` is the mean CPS hazard;
   the AI-capital depreciation `δ_C` is the BEA depreciation rate of ICT capital; the adoption
   hazard `κ` comes from the diffusion of past technologies (§3).
2. **Estimated** (`estimated`). The parameters that have no direct counterpart are chosen so
   that statistics of the simulated path match the same statistics of the data (moment
   matching). With moments `m_k(θ)`, data `d_k` and target uncertainty `sd_k`, the estimate
   minimises `Σ_k ((m_k(θ) − d_k)/sd_k)²` within bounds. The minimiser is Nelder–Mead in
   logit-transformed coordinates, restarted until it stops improving; it is deterministic.
   `sd_k` expresses how precisely we believe the target is known. It is the spread between
   alternative measures (labour share: PWT 0.59, ILO 0.56, BEA 0.52) or a judgement of
   year-to-year noise, not a sampling standard error.
3. **Literature or scenario values**. The data available here do not identify these: the
   elasticities `σ` and `σ_L`, the bargaining power `η`, the value of non-work `ℓ`, the
   displacement and retraining parameters `χ`, `ρ_M`, the new-task rate `ν`, and the scenario
   choices on future AI capability (`t_mid`, `k`, `φ̄`). They keep literature values, and the
   sensitivity analysis moves each over a range.

**Uncertainty.** With `J = ∂m/∂θ` at the estimate and `W = diag(1/sd²)`, the delta method gives
`Var θ ≈ (J'WJ)⁻¹`. The reports give standard errors and 90% intervals (±1.645 s.e.). For a
scenario output `o(θ)` (say the labour share in 2075), `Var o ≈ g'(J'WJ)⁻¹g` with `g = ∂o/∂θ`.
This covers only the estimated parameters.

**Sensitivity.** Each literature parameter is moved to the low and the high end of its range.
At each end **the estimated parameters are re-calibrated to the same moments**, and the
scenarios are re-run. A sensitivity row therefore compares calibrated models that all fit
today's data, not a calibrated model with a perturbed one. The fit column shows how well each
variant still matches the data.

All of this is implemented in Lean (`AiSociety/Calibration.lean`, `AiSociety/Optimize.lean`,
`AiSociety/Data.lean`): the data are read and the targets computed in Lean, so the chain from
the CSVs to the calibrated scenario runs through one program, `ai-society calibrate`. Python
is used only to download the data and convert spreadsheets to CSV.

## 3. Baseline calibration (United States, 2025)

`calibration/us-2025.json` starts from the provisional baseline and writes
`scenarios/baseline.json`. All other scenarios in `scenarios/` extend it. Full report:
[`calibration/us-2025.md`](calibration/us-2025.md).

**Set from data.**

| Parameter | Value | Provisional | Data |
|---|---:|---:|---|
| `δ_K` depreciation of traditional capital | 0.045 | 0.05 | PWT `delta`, US 2015–2023 |
| `Ω` wealth / output | 3.34 | 3.0 | PWT capital stock / output, 2015–2023 |
| `δ_C` depreciation of AI capital | 0.286 | 0.15 | BEA ICT depreciation / net stock, 2015–2024 |
| `g_p` decline of the AI-capital price | 0.041 | 0.02 | ICT price relative to the GDP deflator, 2010–2024 |
| `f₀` job-finding hazard (per year) | 5.53 | 4.0 | CPS flows, 2015–2019 and 2022–2024 |
| college share of the labour force | 0.441 | 0.45 | CPS, 25+, 2022–2024 |
| `n` population growth | 0.0060 | 0.003 | BEA population, 2015–2024 |
| `κ` adoption hazard | 0.094 | 0.15 | diffusion of past technologies (below) |
| `σ_L` elasticity between skill groups | 1.4 | (0.7) | literature: Katz & Murphy (1992) |

**Adoption speed.** For each of the 31 US household technologies introduced since 1900 with
enough observations, we regress `ln(s/(1 − s))` on time. Here `s` is adoption relative to the
technology's highest observed level, over the years between 10% and 90% (table in the
report). The median slope is `k = 0.188` per year (quartiles 0.097 and 0.278), a 10–90% time
of 23 years. Slopes range from 0.02 (landline telephone) and 0.05 (automobile) to above 1
(e-book readers, electronic ignition). A technology that becomes available at once and is
adopted at hazard `κ` takes `ln 9/κ` years from 10% to 90%, so equal times give `κ = k/2 =
0.094` (interquartile range 0.048–0.139), slower than the provisional 0.15. These are
household technologies; firms may adopt automation faster or slower.

**Estimated.**

| Parameter | Estimate | s.e. | Provisional | Main target |
|---|---:|---:|---:|---|
| `β` output elasticity of traditional capital | 0.358 | 0.020 | 0.30 | labour share 0.589 |
| `a_r(0)` automated share of routine tasks (non-routine a third of it) | 0.173 | 0.016 | 0.15 | ICT capital 0.115 of GDP |
| `m_r` task share of the routine group | 0.341 | 0.015 | 0.48 | college premium 2.07 |
| `s̄` saving rate | 0.282 | 0.011 | 0.25 | investment 21.5% of GDP |
| `g_A` labour-augmenting growth | 0.0009 | 0.0036 | 0.01 | GDP per capita growth 1.34%/yr |
| `s_r` separation hazard, routine | 0.244 | 0.030 | 0.35 | unemployment, no degree, 4.2% |
| `s_n` separation hazard, non-routine | 0.127 | 0.017 | 0.20 | unemployment, degree, 2.25% |

Seven parameters, eight moments. The model matches the labour share, ICT capital, premium and
unemployment by education almost exactly. Three moments miss by about one target s.d. each
(objective 2.84):

* investment share 22.3% vs 21.5%;
* growth in 2025–2035 1.09% vs 1.34% a year;
* wealth/output falls by 0.12 in ten years, against a target of no change.

The three pull against each other: a higher saving rate raises investment and growth and
stops the capital–output ratio from falling.

Two estimates deserve comment:

* **`g_A` is close to zero.** In the model, the 4%-a-year decline of the ICT price with 17% of
  routine tasks automated, together with the start of the AI capability path, already
  generates about 1% growth per adult in 2025–2035. Little is left for an exogenous trend.
  This is a property of the model, not a finding about the world: it attributes trend growth
  to ICT deepening that growth accounting attributes only in part to ICT. The standard error
  (0.0036) is as large as the estimate.
* **`m_r` falls from 0.48 to 0.34.** The college premium of mean annual earnings is 2.07, much
  higher than the provisional target of 1.7, and with `σ_L = 1.4` the task share has to move
  further to produce a given premium. (The median weekly premium of full-time workers is 1.8;
  mean annual earnings also capture hours and the top tail.)

**Uncertainty of the results.** The delta-method standard errors of the scenario outputs from
the estimated parameters are small (labour share in 2075 ± 0.017, peak unemployment ±
0.003). The table compares the calibrated scenarios with the same scenarios on the
provisional parameters:

| | Labour share 2050 | Labour share 2075 | Peak unemployment | Growth per adult 2025–75 | Routine wage 2075/2025 | Peak interest rate |
|---|---:|---:|---:|---:|---:|---:|
| baseline, calibrated | 0.547 | 0.539 | 5.2% | 2.3%/yr | 2.8 | 12.4% |
| baseline, provisional | 0.558 | 0.540 | 8.6% | 3.1%/yr | 4.1 | 15.3% |
| fast AI, calibrated | 0.426 | 0.555 | 12.9% | 7.1%/yr | 31 | 37% |
| fast AI on provisional parameters | 0.468 | 0.600 | 15.8% | 8.3%/yr | 59 | 41% |

(The fast-AI comparison uses the same fast-AI assumptions — including the 10%-a-year AI price
decline — on both parameter sets.) The calibration lowers baseline growth and the
unemployment peak. The peak falls because the US job-finding hazard (5.5 a year) is higher
than the provisional 4, so displaced workers who have retrained find jobs faster, and because
adoption is slower. The labour share paths hardly change.

**Sensitivity** (re-calibrated; report §Sensitivity). The parameters the data do not pin down
matter much more than the estimated ones:

* **`σ` dominates.** Between 0.5 and 0.9, the fast-AI labour share in 2075 ranges from 0.61 to
  0.36, growth from 5.0% to 12.6% a year and the routine wage multiple from 12 to 317. In the
  baseline, the 2075 labour share ranges from 0.59 to 0.45. The calibration cannot narrow
  this: all values of `σ` fit today's data about equally well (objective 2.5 vs 3.2).
* **The AI-capital price decline `g_p`** (0.02–0.10) moves the baseline labour share in 2075
  between 0.50 and 0.60 (a faster decline *raises* it because `σ < 1`) and growth between 2.1%
  and 2.5%.
* **Adoption speed `κ`** (interquartile range) moves the baseline labour share in 2050 between
  0.57 and 0.53.
* **Displacement and retraining** (`χ`, `ρ_M`) set the unemployment peak. In fast AI it lies
  between 8.5% and 17.0% for `χ` from 0.25 to 0.75, and between 17.8% and 9.7% for `ρ_M` from
  0.25 to 1. Neither changes the long-run outcome. These two parameters have no empirical
  counterpart in our data. The calibration targets they would need are re-employment rates
  of displaced workers (BLS Displaced Worker Survey) and transition data after the China
  shock.
* `σ_L`, `η`, `ℓ` and `ν` change the outputs by less than 0.01 in the labour share and 0.2
  points in unemployment.
