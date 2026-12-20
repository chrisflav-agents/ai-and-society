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
back-test scenarios reproduce the objective their reports state (within 1%). The calibration workflow of CI
(`.github/workflows/calibration.yml`, about half an hour) re-runs all calibrations on main, weekly
and on pull requests that change the data, the calibration files or the calibration code, and
fails if a scenario, a report or a compared series changes by more than 0.1% (relative; plus one
unit in the last printed digit). It compares numbers, not bytes
(`scripts/compare_outputs.py`), because the last bits of `exp`, `log` and `pow` can differ between
machines and move the optimiser slightly; 0.1% is far below the standard errors of the estimates.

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
   hazard `κ` comes from the diffusion of past technologies (§3). A value can also be a
   formula in several statistics (`"formula"` with named `"inputs"`), as for `δ_K` below.
2. **Estimated** (`estimated`). The parameters that have no direct counterpart are chosen so
   that statistics of the simulated path match the same statistics of the data (moment
   matching). With moments `m_k(θ)`, data `d_k` and target uncertainty `sd_k`, the estimate
   minimises `Σ_k ((m_k(θ) − d_k)/sd_k)²` within bounds. The minimiser is Nelder–Mead in
   logit-transformed coordinates, restarted until it stops improving; it is deterministic.
   `sd_k` expresses how precisely we believe the target is known. It is the spread between
   alternative measures (labour share: PWT 0.59, ILO 0.56, BEA 0.52) or a judgement of
   year-to-year noise, not a sampling standard error. A moment can be taken from a
   counterfactual run of the model instead of the scenario itself (`"counterfactual"`: an object
   merged into the scenario's `params`), when the data come from an economy that lacks
   something the scenario contains — see the growth target in §3.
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
| `δ_K` depreciation of traditional (non-ICT) capital | 0.0366 | 0.05 | PWT `delta` net of ICT depreciation, US 2015–2023 (below) |
| `Ω` wealth / output | 3.34 | 3.0 | PWT capital stock / output, 2015–2023 |
| `δ_C` depreciation of AI capital | 0.286 | 0.15 | BEA ICT depreciation / net stock, 2015–2024 |
| `g_p` decline of the AI-capital price | 0.041 | 0.02 | ICT price relative to the GDP deflator, 2010–2024 |
| `f₀` job-finding hazard (per year) | 5.53 | 4.0 | CPS flows, 2015–2019 and 2022–2024 |
| college share of the labour force | 0.441 | 0.45 | CPS, 25+, 2022–2024 |
| `n` population growth | 0.0060 | 0.003 | BEA population, 2015–2024 |
| `κ` adoption hazard | 0.094 | 0.15 | diffusion of past technologies (below) |
| `σ_L` elasticity between skill groups | 1.4 | (0.7) | literature: Katz & Murphy (1992) |

**Depreciation of traditional capital.** PWT's `delta` (0.045 in 2015–2023) is the
depreciation rate of the whole capital stock, ICT included. The model splits capital into
traditional capital `K`, depreciated at `δ_K`, and AI capital, here ICT, depreciated at `δ_C`;
applying `delta` to `K` would count ICT depreciation twice (total depreciation about 18% of
GDP instead of 15%). Total depreciation relative to output is `δ·Ω`, of which `δ_C·c` falls on
ICT (`c` = ICT stock / GDP, BEA), so the rate of the rest of the stock is

```
δ_K = (δ·Ω − δ_C·c) / (Ω − c) = (0.0451·3.339 − 0.2842·0.1144) / (3.339 − 0.1144) = 0.0366,
```

with all four averages over 2015–2023 (`calibration/us-2025.json`). PWT and BEA value the
ICT stock slightly differently; the formula assumes the PWT stock contains the BEA ICT stock.
The back-test uses the same formula on 1978–1982 data (`δ_K = 0.032`).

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
| `β` output elasticity of traditional capital | 0.356 | 0.020 | 0.30 | labour share 0.589 |
| `a_r(0)` automated share of routine tasks (non-routine a third of it) | 0.178 | 0.016 | 0.15 | ICT capital 0.115 of GDP |
| `m_r` task share of the routine group | 0.342 | 0.015 | 0.48 | college premium 2.07 |
| `s̄` saving rate | 0.272 | 0.011 | 0.25 | investment 21.5% of GDP |
| `g_A` labour-augmenting growth | 0.0057 | 0.0035 | 0.01 | GDP per capita growth 1.34%/yr, on the economy without new AI |
| `s_r` separation hazard, routine | 0.244 | 0.030 | 0.35 | unemployment, no degree, 4.2% |
| `s_n` separation hazard, non-routine | 0.127 | 0.017 | 0.20 | unemployment, degree, 2.25% |

Seven parameters, eight moments. The model matches every moment within 0.1 target s.d.
(objective 0.020): investment 21.6% vs 21.5% of GDP, growth 1.31% vs 1.34% a year, and
wealth/output falls by 0.01 in ten years against a target of no change.

**Growth is targeted on the economy without new AI.** The growth target is the growth of real
GDP per capita in 2000–2024, a period with ICT but without the AI the scenarios add. The model
statistic is therefore the growth of output per adult in 2025–2035 of a counterfactual run in
which AI capability is frozen at its 2025 level (`capability.steepness = 0`: no task becomes
newly automatable and AI augments no labour), while the ICT price keeps falling at the measured
rate `g_p`. The same holds for the ten-year change of wealth/output, which checks that the
initial capital stock is close to its balanced-growth level. Taking both from the baseline
itself, as a first version did, let the baseline's own capability path (capability rises from
0.05 to 0.27 by 2035) supply part of the historical trend: `g_A` came out at −0.0012, the
baseline without new AI grew only 0.7% a year, and every scenario's growth "from AI" contained
about 0.6–0.7 points a year of ordinary trend growth.

Two estimates deserve comment:

* **`g_A` = 0.0057** (s.e. 0.0035). Without new AI, the model's 1.31% growth per adult in
  2025–2035 consists of the trend `g_A + g_Z/(1 − β)` = 1.04 points (TFP contributes 0.47),
  about 0.15 points from the 4%-a-year decline of the ICT price (the counterfactual with a
  constant ICT price grows 1.17%), and the rest from transitional dynamics. The calibrated
  baseline grows 2.9% a year in 2025–2075; the same economy without new AI grows 1.3%, so the
  baseline's AI assumption adds about 1.6 points a year.
* **`m_r` falls from 0.48 to 0.34.** The college premium of mean annual earnings is 2.07, much
  higher than the provisional target of 1.7, and with `σ_L = 1.4` the task share has to move
  further to produce a given premium. (The median weekly premium of full-time workers is 1.8;
  mean annual earnings also capture hours and the top tail. Census Table A-3 covers earners
  aged 18 and over, while the CPS unemployment rates and labour-force shares by education
  are for ages 25 and over; younger earners without a degree lower non-college mean earnings,
  so the premium of the 25+ population is somewhat smaller.)

**Uncertainty of the results.** The delta-method standard errors of the scenario outputs from
the estimated parameters are small (labour share in 2075 ± 0.017, peak unemployment ±
0.003). The table compares the calibrated scenarios with the same scenarios on the
provisional parameters:

| | Labour share 2050 | Labour share 2075 | Peak unemployment | Growth per adult 2025–75 | Routine wage 2075/2025 | Peak interest rate |
|---|---:|---:|---:|---:|---:|---:|
| baseline, calibrated | 0.547 | 0.539 | 5.1% | 2.9%/yr | 4.4 | 13.4% |
| baseline, provisional | 0.558 | 0.540 | 8.5% | 3.1%/yr | 5.1 | 15.3% |
| fast AI, calibrated | 0.425 | 0.556 | 12.8% | 7.7%/yr | 50 | 39% |
| fast AI on provisional parameters | 0.468 | 0.600 | 15.7% | 8.4%/yr | 78 | 42% |

(The fast-AI comparison uses the same fast-AI assumptions — including the 10%-a-year AI price
decline — on both parameter sets.) The calibration lowers baseline growth slightly and the
unemployment peak markedly. The peak falls because the US job-finding hazard (5.5 a year) is higher
than the provisional 4, so displaced workers who have retrained find jobs faster, and because
adoption is slower. The baseline labour share hardly changes; in fast AI it is 4–5 points
lower in 2050 and 2075.

**Sensitivity** (re-calibrated; report §Sensitivity). The parameters the data do not pin down
matter much more than the estimated ones:

* **`σ` dominates.** Between 0.5 and 0.9, the fast-AI labour share in 2075 ranges from 0.61 to
  0.36, growth from 5.5% to 13.4% a year and the routine wage multiple from 18 to 530. In the
  baseline, the 2075 labour share ranges from 0.59 to 0.46. The calibration cannot narrow
  this: all values of `σ` fit today's data (objective 0.006 vs 0.045).
* **The AI-capital price decline `g_p`** (0.02–0.10) moves the baseline labour share in 2075
  between 0.50 and 0.60 (a faster decline *raises* it because `σ < 1`) and growth between 2.6%
  and 3.2%.
* **Adoption speed `κ`** (interquartile range) moves the baseline labour share in 2050 between
  0.57 and 0.53.
* **Displacement and retraining** (`χ`, `ρ_M`) set the unemployment peak. In fast AI it lies
  between 8.4% and 16.9% for `χ` from 0.25 to 0.75, and between 17.7% and 9.6% for `ρ_M` from
  0.25 to 1. Neither changes the long-run outcome. These two parameters have no empirical
  counterpart in our data. The calibration targets they would need are re-employment rates
  of displaced workers (BLS Displaced Worker Survey) and transition data after the China
  shock.
* `σ_L`, `η`, `ℓ` and `ν` change the labour share by about 0.01 or less and unemployment by
  about 0.3 points or less.

## 4. Is the calibrated model stable?

`lake test` re-runs the baseline calibration from the data and requires that it reproduces
`scenarios/baseline.json` to within a relative 10⁻⁶. It also requires that the optimiser
converged and that `J'WJ` is invertible, so the moments identify the estimated parameters
locally. The sensitivity table shows that the estimates themselves are stable across the
literature ranges: `β` stays within 0.34–0.37, `s̄` within 0.269–0.276 and `s_r`, `s_n` do
not move. Only the parameters tied to the task structure (`a_r(0)`, `m_r`, `g_A`) adjust,
as they should, when `σ`, `σ_L` or the AI-capital parameters change.

## 5. Back-test: computerisation in the United States, 1980–2024

**Design.** The question is whether the model, given the technology that actually arrived,
produces the labour-market outcomes that actually happened. We read AI capital as ICT capital
(computers, communication equipment, software) and start the model in 1980
(`calibration/us-1980-backtest.json`, report
[`calibration/us-1980-backtest.md`](calibration/us-1980-backtest.md)). The literature
parameters (`σ`, `σ_L`, `η`, `ℓ`, `χ`, `ρ_M`, `ν`) are those of the 2025 baseline. The
calibration then sets three groups of inputs, and nothing else:

1. *the 1980 economy*: labour share 0.62, ICT capital 0.085 of GDP, college premium 1.85,
   investment 24% of GDP and unemployment 7.5% (1976–1985) are matched exactly by `β`,
   `a_r(0)`, `m_r`, `s̄` and `s_r`; the depreciation rate of non-ICT capital (0.032, net of
   ICT depreciation as in §3) and the capital–output ratio are set from 1978–1982 data, the
   job-finding hazard from 1976–1985 data;
2. *the technology input*: the ICT price falls 5.3% a year relative to the GDP deflator and ICT
   depreciates at 23% (BEA, 1980–2015). The capability path (`t_mid`, `k`) and the automatable
   share of routine tasks `φ̄_r` are chosen so that ICT capital relative to GDP follows the
   data in 1990, 2000, 2010 and 2020;
3. *labour supply and trend growth*: the workforce grows 1.1% a year (PWT persons engaged),
   workers retire at 2.5% a year, and the college share of entrants (0.38) is chosen to match
   the college share of earners in 2015 (0.36, from 0.19 in 1980). `g_A` matches the growth
   of output per worker, 1.6% a year.

The paths of the labour share, wages by education and unemployment are **not targeted**.

**Result.** The targeted paths fit: ICT capital stays within about one point of GDP of the
data, and output per worker follows the data. The college share reaches its 2015 value but
rises too fast in the 1980s and 1990s (0.31 against 0.25 in 1995), because unemployed
non-college workers also move to the better-paid group (L8). The untargeted paths do not
fit:

| 1980 → 2015 | Data | Model | Model + college trend |
|---|---:|---:|---:|
| labour share, change (PWT) | −0.033 | −0.008 | −0.009 |
| labour share, log change (BLS nonfarm business) | −0.117 | −0.013 | −0.014 |
| college wage premium in 2015 (1.85 in 1980) | 2.10 | 1.06 | 2.01 |
| real wage, non-college, log change | +0.13 | +0.68 | +0.85 |
| real wage, college, log change | +0.26 | +0.13 | +0.90 |
| unemployment, mean 1990–2015 | 6.1% | 8.4% | 8.5% |

![Back-test: college premium](figures/backtest-premium.svg)

![Back-test: labour share](figures/backtest-labor-share.svg)

![Back-test: non-college real wage](figures/backtest-wage-noncollege.svg)

![Back-test: college real wage](figures/backtest-wage-college.svg)

![Back-test: unemployment](figures/backtest-unemployment.svg)

**What goes wrong, and why.**

* **The college premium falls where it rose.** Between 1980 and 2015 the college share of the
  workforce almost doubled. In the model this supply shift dominates: even with `σ_L = 1.4` it
  lowers the premium from 1.85 to 1.06. The demand shift that automation of routine tasks
  produces is too small to offset it. The calibration puts most of the ICT-driven automation
  before 1980 (`t_mid` hits its lower bound, 1975) and caps the automatable share of routine
  tasks at 0.23, because a larger expansion of automation would raise ICT capital above the
  observed 11–12% of GDP. With the measured ICT stock as the only evidence on automation, the
  model attributes little of the rising premium to it. This is the canonical result of
  Katz & Murphy (1992) and Acemoglu & Autor (2011): the premium rose because demand for
  college labour grew faster than supply, by the order of 3% a year in their estimates. Here
  it means that the model's automation channel, tied to measured ICT capital, explains little of that demand
  growth. The literature attributes 50–70% of the change in the US wage structure to
  automation (Acemoglu & Restrepo 2022), but measures automation by task displacement in
  industries, not by the value of ICT capital. The sensitivity rows show that no literature
  value rescues the premium: `σ_L = 2.9` gives 1.46, `σ = 0.5` gives 1.20.
* **Non-college wages grow far too fast.** With the premium compressed, the model passes the
  1.6% annual productivity growth to non-college workers (+0.68 log points). In the data their
  mean real earnings rose by 0.13 log points: the stagnation of non-college wages is the
  other side of the missing demand shift. (Model wages are in units of output, data wages are
  deflated by the CPI, which rose about 0.15 log points more than the GDP deflator over the
  period; this explains a small part of the gap.)
* **The labour share falls by a quarter of the observed decline** (−0.008 vs −0.033 in PWT,
  −0.013 vs −0.117 log points in the BLS nonfarm business sector). ICT capital income in the
  model barely rises, because the ICT value share is flat in the data and ICT is the only
  capital that substitutes for labour. The parts of the decline that the literature attributes
  to markups and superstar firms (Autor et al. 2020), to housing, or to globalisation are not
  in the model.
* **Unemployment** is 3–4 points too high from the mid-1980s on (except around 2010). It starts at the 1976–1985
  average and stays there, while in the data it trended down until 2019. The model has no
  business cycle and no demographic shift in the age structure. Entrants start as job
  seekers, which adds about two points of frictional unemployment in the college group, where
  entry is large relative to the stock.

**The variant with a college productivity trend** (`us-1980-backtest-sbtc.json`, report
[`calibration/us-1980-backtest-sbtc.md`](calibration/us-1980-backtest-sbtc.md)) asks how much
skill-biased technical change beyond measured ICT the model needs. It adds one parameter, the
productivity growth of college workers, and one moment, the 2015 premium. It fits the
premium (2.01 in 2015 against 2.08 in the data, a three-year average) but only with an implausible split of productivity growth:
4.5% a year for college workers and −1.0% (the lower bound of the search) for non-college
workers, a relative trend of 5.5% a year. The fit of everything else gets worse (objective
34.3 against 9.1): output per worker grows 2.8% a year instead of 1.6%, and both groups' real
wages grow far faster than in the data (+0.85 and +0.90 log points against +0.13 and +0.26).
The labour share still hardly moves (−0.009). At `σ_L = 1.4` an exogenous skill bias can
fix the relative wage only by breaking the absolute ones. The sensitivity rows of the same
report qualify this. At `σ_L = 2.9`, the upper end of the literature range, the premium is
matched with a relative trend of 1.6% a year (0.6% against −1.0%) and no loss of fit
(objective 9.1, the same as the back-test without the trend). Real wages then rise by 0.37
and 0.49 log points, still too fast but much closer to the data. A high elasticity between
skill groups plus a moderate skill bias is the combination that comes closest; the
labour-share miss remains. The model lacks a mechanism that lowers non-college
*demand* — such as automation of their tasks on a much larger scale than the ICT stock implies
— rather than raising college productivity.

**Verdict.** The model passes the parts of the back-test that are close to its targets:
output, ICT capital and the education mix. It fails the parts that matter for the questions
the project asks — wages by skill and the labour share — unless an outside skill-biased trend
is added. The failure has three lessons for the AI scenarios:

1. The automation channel as calibrated here, from the value of ICT capital, is weak. The
   AI scenarios assume a far larger automation frontier (`φ̄ = 0.45` in the baseline, 0.75 in
   fast AI), so their labour-market effects come from that scenario assumption, not from
   anything the past data have validated.
2. The forward scenarios keep the education mix of entrants fixed, which removes the supply
   force that dominated 1980–2015.
3. The labour-share results should be read as the part of labour-share dynamics that comes
   from task automation; other forces of the same size are not modelled.

## 6. The industrial revolution: data assembled, model not yet mapped

The survey proposed a second back-test: Engels' pause in Britain. `data/uk-industrial-revolution.csv`
has the series it needs, from the Bank of England's millennium dataset and Clark (2010):

| | 1780 | 1800 | 1820 | 1840 | 1860 | 1780–1840 |
|---|---:|---:|---:|---:|---:|---:|
| output per worker (GDP/employment, £ 2013 thousands) | 3.71 | 4.22 | 4.53 | 5.52 | 6.52 | +49% |
| real consumption earnings, BoE preferred (1900 = 100) | 45.5 | 37.2 | 48.6 | 50.8 | 59.2 | +12% |
| real earnings, Feinstein (1998) (1835 = 100) | 79.9 | 65.4 | 85.5 | 89.3 | 104.0 | +12% |
| real wage, Clark (2009, 2014) (index) | 0.260 | 0.196 | 0.299 | 0.325 | 0.415 | +25% |
| wage share of factor income, Clark (England) | 0.728 | 0.685 | 0.713 | 0.729 | 0.715 | ±0 |
| capital services (£ 2013 bn) | 1.27 | 1.71 | 2.29 | 3.60 | 6.39 | +183% |

The data confirm the pause in real wages: output per worker rose by half from 1780 to 1840
while the BoE and Feinstein real wages rose by 12% (Clark's by a quarter). Wages then caught
up after 1840 (Allen 2009). They do **not** confirm the second half of Allen's account, the
fall of the labour share from 50% to 45%: Clark's wage share of factor income is flat at
0.71–0.73. The BoE's own labour share starts only in 1855.

We have not mapped this episode into the model. Two pieces are missing:

* a counterpart of AI capital. The data have total capital services but no machinery stock
  (Feinstein's estimates of industrial capital are not in machine-readable form);
* a skill split. The model's groups would have to be, say, handloom weavers and other
  workers, and no wage data by group exist for the period.

Without them, a calibration would have to choose the technology path freely, and the
"back-test" would only show that the model can be made to produce a pause. The data are in
the repository for whoever adds those pieces.

## 7. Limitations of the calibration

* **One country, one period.** The baseline is calibrated to the US in 2015–2024. European
  labour markets have job-finding rates of a fifth to a tenth of the US rate (Hobijn & Şahin
  2009); `data/` has Eurostat and OECD unemployment and ILO/PWT labour shares for Germany,
  France, the UK and Japan, but no flow data, so a European calibration is left open.
* **Age ranges differ between sources.** The earnings by education (Census Table A-3) are for
  earners aged 18 and over, the unemployment rates and labour-force shares by education (CPS)
  for ages 25 and over. The premium target is therefore somewhat higher than the premium of
  the population the other targets describe.
* **ICT stands in for AI capital.** Depreciation, the price decline and the initial automated
  share are those of ICT. AI-specific capital (data centres, models) may depreciate and get
  cheaper at different rates; the sensitivity rows for `δ_C` and `g_p` show what that changes.
* **Targets are point values with judged uncertainty.** The target s.d. are not sampling
  errors, so the standard errors are statements about how precisely the model is pinned down
  *given* those tolerances.
* **The literature parameters carry most of the uncertainty** and the data used here cannot
  narrow them: `σ` (task elasticity), `χ` and `ρ_M` (displacement and retraining) and the
  scenario choices on future capability.
* **The back-test fails on wages and the labour share.** The scenarios should be read with §5
  in mind.

## References

Cited here and not in [`survey.md`](survey.md):

* Clark, G. (2010). The macroeconomic aggregates for England, 1209–2008. *Research in Economic
  History* 27, 51–140. https://doi.org/10.1108/S0363-3268(2010)0000027004
* Comin, D., & Hobijn, B. (2004). Cross-country technology adoption: making the theories face
  the facts. *Journal of Monetary Economics* 51(1), 39–83.
  https://doi.org/10.1016/j.jmoneco.2003.07.003
* Shimer, R. (2012). Reassessing the ins and outs of unemployment. *Review of Economic
  Dynamics* 15(2), 127–148. https://doi.org/10.1016/j.red.2012.02.001
* Thomas, R., & Dimsdale, N. (2017). *A millennium of UK data*. Bank of England OBRA dataset,
  version 3.1. https://www.bankofengland.co.uk/statistics/research-datasets

Data: Penn World Table 11.0 (Feenstra, Inklaar & Timmer 2015; doi:10.34894/FABVLR); BEA NIPA
and Fixed Assets Accounts; BLS Current Population Survey and Productivity and Costs; US Census
Bureau CPS Historical Time Series Table A-3; ILOSTAT; Eurostat; OECD; Our World in Data.
Other works cited (Acemoglu & Autor 2011; Acemoglu & Restrepo 2022; Allen 2009; Autor et al.
2020; Feinstein 1998; Hobijn & Şahin 2009; Katz & Murphy 1992) are listed in the survey.
