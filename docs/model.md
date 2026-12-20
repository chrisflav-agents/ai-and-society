# Model specification

This document states the model completely: every equation, every parameter with its unit,
default value and source, the assumptions behind them and what the model cannot do. The Lean
code in `AiSociety/` implements exactly these equations; equation labels (P1, L3, …) appear in
the docstrings of the corresponding definitions. The literature behind the design choices is
surveyed in [`survey.md`](survey.md).

> **Status: calibrated to US data, with a failed back-test.** The parameters in §9 are those
> of the calibrated baseline (`scenarios/baseline.json`, produced by `calibration/us-2025.json`;
> method and results in [`calibration.md`](calibration.md)). The provisional values of the
> first version are kept in `scenarios/provisional/` for comparison. A back-test on
> computerisation in the US (1980–2024) fits output and the ICT-capital path but gets the
> direction of the college wage premium and the size of the labour-share decline wrong
> ([`calibration.md`](calibration.md) §5). Read the scenario results as quantified mechanisms
> under stated assumptions, not as forecasts.

## 1. Overview

The economy produces one final good from traditional capital and a continuum of **tasks**
(Acemoglu & Restrepo 2018, 2022). Each task is either performed by workers of one of several
**skill groups** or, if it has been automated, by **AI capital** (software, compute, robots).
Four forces move the task allocation:

1. an **AI capability frontier** that makes more of each group's tasks technically automatable;
2. **adoption**: firms automate feasible tasks at a finite speed, and only where AI is cheaper
   than labour;
3. **new tasks** in which labour has the comparative advantage, which dilute the automated share;
4. **augmentation**: AI raises the productivity of workers in the tasks they keep.

Capital of both kinds accumulates from saving. Each skill group has its own frictional labour
market (Diamond–Mortensen–Pissarides): wages are bargained, firms post vacancies, and
unemployment arises from job separations and from **displacement** — workers whose tasks are
automated must retrain before they can search again (structural unemployment). Unemployed
workers also move towards better-paid groups. A government levies labour, capital and AI
taxes and pays benefits, a UBI and retraining costs. The distribution block computes
disposable income of each household type and a Gini coefficient.

Time is continuous in principle and discretised with step `dt = 1 / stepsPerYear` (default
quarterly). Rates are per year. Notation: `τ` is time since the start in years, `t` the
calendar year, group index `g ∈ {1, …, G}`.

### State and outputs

| State variable | Meaning |
|---|---|
| `K` | traditional capital (units of output) |
| `C` | AI capital in efficiency units |
| `E_g`, `U_g`, `M_g` | employed, job-ready unemployed, and displaced (mismatched) workers of group `g` |
| `φ_g` | share of group `g`'s tasks that AI can perform (feasibility frontier) |
| `a_g` | share of group `g`'s tasks that are automated (`a_g ≤ φ_g`) |
| `w_g⁻` | wage of the previous step |

Each simulated year yields: GDP and consumption per adult, unemployment (total, frictional,
structural, by group), wages by group, the labour / capital / AI-capital / rent shares of
output, the Gini coefficient, automation and feasibility by group, the interest rate, capital
per adult, tax revenue, UBI and the budget-balancing transfer. Money values are reported
relative to initial GDP per adult. See `YearRecord` in `AiSociety/Model.lean`.

## 2. Exogenous paths

| | Equation | Lean |
|---|---|---|
| X1 | `Z(τ) = exp(g_Z τ)` | `tfp` |
| X2 | `A_g(τ) = A_g · exp(g_A,g τ) · (1 + α_g (c(t) − c(t₀)) / (1 − c(t₀)))` | `laborProductivity` |
| X3 | `p_C(τ) = exp(−g_p τ)` | `aiPrice` |
| X4 | `ι(t) = clamp((t − t_P) / T_P, 0, 1)` | `policyIntensity` |
| X5 | `h(t) = 1 − ι(t) · Δh` | `hours` |
| X6 | `N(τ) = exp(n τ)` | `population` |

`Z` is total factor productivity, `A_g` labour productivity of group `g` in its tasks,
`p_C` the price of one efficiency unit of AI capital in units of output, `ι` the intensity of
the policy package (it phases in linearly from year `t_P` over `T_P` years), `h` hours per
worker relative to the initial year and `N` the adult population. X2 contains **augmentation**:
when AI capability `c` rises from its initial level to 1, workers become `α_g` more productive
in the tasks they still perform (Brynjolfsson, Li & Raymond 2025 measure about 15% more resolved issues per hour for
customer-support agents; Noy & Zhang 2023 find 40% less time on writing tasks).

## 3. Tasks: capability, feasibility, adoption

**T1 — AI capability** is a logistic curve in calendar time,

    c(t) = 1 / (1 + exp(−k (t − t_mid))),

with steepness `k` and midpoint `t_mid`. It is an index in `(0, 1)`, not a measured quantity;
its role is to time the expansion of the feasibility frontier. (`capability`)

**T2 — Feasibility frontier.** Group `g`'s tasks live on an interval of unit length; AI can
perform the share `φ_g` of them. With `λ_I = ċ/(1 − c) = k c(t)`,

    dφ_g/dt = λ_I(t) · (φ̄_g − φ_g) − ν_g φ_g,        φ_g ∈ [0, 1].

The first term moves the frontier towards the ceiling `φ̄_g` (the share of tasks AI can do
at full capability) at the pace of capability growth; without new tasks and starting from
`φ_g = φ̄_g c`, it gives exactly `φ_g = φ̄_g c(t)`. The second term is **new-task creation**: new
tasks, in which labour has the comparative advantage, arrive at rate `ν_g` and replace old tasks,
so a constant flow of them dilutes the automatable share (Acemoglu & Restrepo 2018: the race
between automation `I` and new tasks `N`; here `φ = I − N + 1` measured in shares).
(`Spec.frontierStep`, explicit Euler step, clamped to `[0, 1]`)

**T3 — Adoption.**

    da_g/dt = κ · π_g · (φ_g − a_g)⁺ − ν_g a_g,        0 ≤ a_g ≤ φ_g.

Feasible but unautomated tasks are automated at hazard `κ π_g`; new tasks dilute the
automated share like the feasible share. Comin & Hobijn (2010) document average adoption lags
of about 45 years after invention across technologies, shorter for newer ones; `1/κ` is the mean lag in years once automation is profitable.
(`Spec.adoptionStep`)

**T4 — Profitability.** Automating a task pays if AI's cost per effective unit is below
labour's. In the task model with uniform productivities this is the comparison of
`w_g / (h A_g)` with the AI user cost

    R_C = p_C · (r / (1 − τ_C) + δ_C + g_p),        r = MPK − δ_K,

the rental rate at which AI capital earns the same after-tax return as traditional capital
(K1, A3). A logistic switch smooths the comparison:

    π_g = 1 / (1 + exp(−ln[(w_g / (h A_g)) / R_C] / ς)).

`ς` is the width of the switch in log cost ratio (heterogeneous firms, frictions). `π_g` is
reported per year as `profitability`.

*In the calibrated scenarios the switch is still nearly inert: adoption is bound by the
frontier, not by cost.* `π_g` is lowest in the first year, 0.93 for routine tasks in the
baseline and 0.88 in fast AI (0.99 for non-routine tasks), and rises towards 1 afterwards; a
30% AI tax does not change these values. The reason is the cost comparison at the start: with
`ς = 0.3`, labour costs per effective unit are about twice the AI user cost (`π = 0.93` means
a log cost ratio of 0.77, 2.6 widths into the switch). The calibration made AI capital more
expensive than the provisional version (`δ_C` 0.29 instead of 0.15; provisional `π ≈ 0.99`),
but not by enough to make cost bind. An AI tax therefore reduces AI *investment* (K1) and,
in these scenarios, hardly changes *automation*. Only in `full-automation`, where the
interest rate reaches 72% in 2045, does `π_g` fall to 0.37. Making the switch bind
needs a calibration of `ς` and of the initial cost ratio, which the data used here do not
contain (for example the share of technically automatable tasks that are not automated).

## 4. Production

**P1 — Output**

    Y = Z · K^β · X^{1−β}

**P2 — Task aggregate.** For factors with task shares `S_i` (summing to 1) and effective inputs
`x_i`, write the CES power mean with elasticity `σ` and `ρ = (σ − 1)/σ` as

    CES_σ(S, x) = ( Σ_i S_i^{1/σ} x_i^{ρ} )^{1/ρ}     (σ ≠ 1),        Π_i (x_i / S_i)^{S_i}     (σ = 1).

This is the reduced form of the Acemoglu–Restrepo task aggregate `ln X = ∫ ln y(i) di` (σ = 1)
or `X = (∫ y(i)^ρ di)^{1/ρ}` when all tasks performed by one factor have equal productivity:
each factor is spread evenly over its tasks. (`taskAggregate`) The aggregate is **nested**:
the labour-performed tasks of all groups form a bundle with elasticity `σ_L` between groups,

    B = S_L · CES_{σ_L}(S_g / S_L, x_g / S_L),        S_L = Σ_g S_g = 1 − S_C,

and the bundle is combined with AI-performed tasks at elasticity `σ`:

    X = CES_σ((S_C, S_L), (C, B)).

With `σ_L = σ` this is the single CES over all tasks (tested). The nesting separates two
elasticities that the evidence puts on different sides of 1: between college and non-college
labour about 1.4–2.9 (Katz & Murphy 1992; Acemoglu & Autor 2011), between capital and labour
below 1 for most estimates (Chirinko 2008; Oberfield & Raval 2021). The back-test in
[`calibration.md`](calibration.md) shows why a single `σ` does not work: with `σ = 0.7` the
observed rise in the college share would have cut the college premium by two thirds.
(`produce`)

**P3 — Task shares.** The factors are AI capital, with `S_C = Σ_g a_g m_g`, and the labour of
each group, with `S_g = (1 − a_g) m_g`, where `m_g` is the share of all tasks that belong to
group `g`'s domain (`Σ_g m_g = 1`, so `Σ_i S_i = 1`).

**P4 — Effective inputs.** `x_C = C`, `x_g = h · A_g · E_g`.

**P5 — Marginal products.** For a CES power mean `∂X/∂x_i = (S_i X / x_i)^{1/σ}` (Euler:
`Σ_i x_i ∂X/∂x_i = X`); with `M = B / S_L` and the chain rule,

    MPK   = β Y / K,
    MPC   = (1 − β) (Y / X) · (S_C X / C)^{1/σ},
    MPL_g = (1 − β) (Y / X) · (S_L X / B)^{1/σ} · (S_g M / x_g)^{1/σ_L} · h A_g     (per worker).

Since `Y` has constant returns in `(K, C, E_1, …, E_G)`,
`MPK·K + MPC·C + Σ_g MPL_g E_g = Y` (tested numerically).

Two features drive the results. Automation (higher `a_g`) moves tasks from labour to AI
capital, lowering the labour share and — when `σ` is small — raising the value of the
remaining labour tasks (Baumol effect). The elasticity `σ` therefore governs whether cheap,
abundant AI capital lets output grow without bound (`σ` near or above 1) or is held back by
the tasks that remain for labour (`σ` well below 1); see the sensitivity notes in §10.

## 5. Capital

**K1 — Portfolio choice.** Given wealth `W = K + p_C C`, households hold the two kinds of
capital so that their after-tax net returns, as paid out in D1, are equal:

    (1 − τ_K)(MPK − δ_K) = (1 − τ_K)(1 − τ_C)(MPC / p_C − δ_C − g_p),

that is, `MPK − δ_K = (1 − τ_C)(MPC / p_C − δ_C − g_p)`. `g_p` is the capital loss on AI
capital from its falling price; it is part of AI capital's economic depreciation
`Dep_C = (δ_C + g_p) p_C C`, which is deducted from the base of both capital taxes (A3) and
from net disposable income (D1, D3). The capital income tax `τ_K` applies to both net returns
and cancels; the AI tax `τ_C` is levied on net AI income after `τ_K` (A3), so it is a wedge of
exactly `τ_C` on AI capital's net return (`netCapitalIncome_split`, proved; tested along the
fast-AI path for `τ_C = 0, 0.3, 0.6`). The left side increases and the right side decreases in
`C`, so the split is unique; it is found by bisection. (`splitWealth`)

*Why tax net rather than gross AI income.* A tax on gross rental income `MPC·C` would also
tax the depreciation and obsolescence of AI capital, which are large (`δ_C + g_p = 0.17`), and
its effective rate on the net return would depend on `τ_K`, `δ_C`, `g_p` and the return
itself: a gross tax `τ_C` enters the portfolio condition as `τ_C/(1 − τ_K)` of the gross
rental rate (40% for `τ_C = 0.3`, `τ_K = 0.25`), which is an even larger share of the net
return. Taxing net
AI income after the capital income tax keeps the statutory rate equal to the wedge that
investors face, in the same way as a corporate tax with depreciation allowances; it is
equivalent to a tax at rate `τ_C` on net AI income that is deductible from the base of `τ_K`.

**K2 — Accumulation.** Gross investment `I = s · Y_d` (saving, A6) is added to depreciated
stocks. Investment is irreversible: the target split of next period's wealth is computed with
K1 at next period's prices, technology and employment; AI investment is the amount needed to
reach the target, clamped to `[0, I]`; the rest goes to `K`:

    W' = (1 − δ_K dt) K + p_C' (1 − δ_C dt) C + I dt,
    I_C = clamp(p_C' (C* − (1 − δ_C dt) C), 0, I dt),
    K' = (1 − δ_K dt) K + I dt − I_C,      C' = (1 − δ_C dt) C + I_C / p_C'.

**Initial capital** solves `W = Ω · Y(K(W), C(W))` for the wealth-to-output ratio `Ω` by
fixed-point iteration.

## 6. Labour market

Each group `g` has its own market with the matching function `m(U, V) = μ U^ξ V^{1−ξ}`
(Pissarides 2000). Tightness is `θ_g = V_g / U_g`.

**L1 — Matching rates.** `f(θ) = μ θ^{1−ξ}` (job finding), `q(θ) = μ θ^{−ξ}` (vacancy filling).

**L2 — Job creation.** Free entry of vacancies with flow cost `c_g y_g` per vacancy and the
Nash wage give the standard condition (Pissarides 2000, ch. 1)

    c_g y_g / q(θ_g) = (1 − η) (y_g − z_g) / (r̄ + s_g + η f(θ_g)),

with productivity `y_g = MPL_g`, outside option `z_g`, discount rate `r̄`, separation hazard
`s_g` and worker bargaining power `η`. If `z_g ≥ y_g`, no vacancies are posted (`θ_g = 0`).
The left side increases and the right side decreases in `θ`; bisection on `ln θ`. (`tightness`)

**L3 — Wage.** `w_g = min(y_g, (1 − η) z_g + η y_g (1 + c_g θ_g))`. (`wage`)

**L4 — Outside option.** `z_g = (b + ℓ) · w_g⁻`: unemployment benefit (replacement rate `b`)
plus the value of home production and leisure (`ℓ`), both relative to the previous wage.
Indexing `z` to the *lagged wage* makes `z/y` constant on a balanced growth path and creates
the real-wage rigidity through which a productivity shock (automation) shows up partly as
lower job creation rather than only as lower wages (Shimer 2005; Hagedorn & Manovskii 2008 on
the role of `z`).

**L5 — Employment.**

    E_g' = E_g + H_g − S_g − D_g − X^E_g,

where `X^E_g = (1 − e^{−ϖ dt}) E_g` are retirements at hazard `ϖ` (`population.retirementRate`;
the unemployed and displaced retire at the same hazard).

**L5′ — Matching flows.** Hires `H_g` and separations `S_g` over a step are computed from the
exact solution of `dU/dt = s E − f U` with `E + U` fixed, i.e. `H = f ∫U dt`, `S = s ∫E dt`. The
flow steady state `u* = s / (s + f)` is therefore exact for any step length.
(`matchingFlows`)

**L6 — Job-ready unemployment.**

    U_g' = U_g − H_g + S_g + B_g + R_g + Σ_{g'} (Q_{g'→g} − Q_{g→g'}) − X^U_g.

`B_g` are labour-force entrants — population growth plus the replacement of all retirees —
split across groups by `entrantShare`; they start as job seekers. `R_g` are workers who
finished retraining and `Q` reallocation flows (L8). Because entrants replace retirees, the
labour force stays `(1 − o) N` (tested), but its mix of groups moves towards the entrant mix:
this is how the back-test reproduces the rise of the college share from 19% (1980) to 36%
(2015). The calibrated baseline has no retirement and entrants with the initial mix, so the
mix only changes through reallocation (L8).

**L7 — Structural unemployment (displacement and retraining).** Workers in newly automated
tasks lose their jobs and enter a mismatch pool `M_g`, where they cannot search until they have
retrained:

    D_g = χ · [κ π_g (φ_g − a_g)⁺ dt / (1 − a_g)] · E_g,
    R_g = (1 − exp(−ρ_M β_R dt)) · M_g,
    M_g' = M_g + D_g − R_g − X^M_g.

The bracket is the share of the group's labour tasks automated in this step; `χ ∈ [0, 1]`
(displacement intensity) is the share of the affected workers who lose their job rather
than being redeployed within the firm. `ρ_M` is the retraining hazard; the retraining policy
multiplies it by `β_R = 1 + ι (retrainingBoost − 1)`. Displaced workers' long unemployment
spells and persistent earnings losses (Jacobson, LaLonde & Sullivan 1993; Davis & von Wachter
2011) motivate this separate pool.

**L8 — Reallocation across groups.** Job-ready unemployed workers of group `g` who did not
find a job move to each better-paid group `g'` at hazard

    ρ β_R · (w_{g'} − w_g) / w_{g'} / (G − 1).

This is a reduced form for occupational mobility and upskilling; it slowly erodes wage gaps.

**L9 — Calibration of vacancy costs.** `μ = f₀` (the job-finding hazard at `θ = 1`), and `c_g`
is set so that `θ_g = 1` in the initial steady state. Combining L2–L4 at `θ = 1`, `w⁻ = w`:
with `ζ = b + ℓ` and `A = ζ η / (1 − (1 − η) ζ)`,

    c_g = μ (1 − η)(1 − A) / (r̄ + s_g + η μ + μ (1 − η) A),       w_g / y_g = η (1 + c_g) / (1 − (1 − η) ζ).

The initial state starts each group at its flow steady state `u_g = s_g / (s_g + f₀)`, so the
labour market begins at rest (tested).

**Unemployment measures.** The unemployment rate is `Σ_g (U_g + M_g) / L`. The *frictional*
rate `Σ_g L_g s_g / (s_g + f_g) / L` is the rate current flows would sustain without
displacement; the *structural* rate is `Σ_g M_g / L`. Their difference with the actual rate is
the transitional gap.

## 7. Income accounts and government

All flows per year. These definitions are scalar-generic in `AiSociety/Spec.lean`, and the
identities below are **proved** for every field in `AiSocietyProofs/Accounting.lean`.

| | Definition |
|---|---|
| A1 | rents `Π = Y − Σ_g w_g E_g − MPK·K − MPC·C` (match surplus kept by firms) |
| A2 | capital income `Y_K = MPK·K + MPC·C + Π − V`, with recruiting costs `V = Σ_g c_g y_g θ_g U_g` |
| A3 | taxes `T = τ_L W + τ_K (Y_K − Dep) + τ_C (1 − τ_K)(MPC·C − Dep_C)`, wage bill `W`, depreciation `Dep = δ_K K + Dep_C`, `Dep_C = (δ_C + g_p) p_C C`; the taxes are symmetric: if net AI income `MPC·C − Dep_C` is negative, `τ_C` acts as a subsidy (it does not happen on the scenario paths) |
| A4 | balancing transfer `T_B = T − G − Ben − UBI − Ret` |
| A5 | disposable income `Y_d = W + Y_K − T + Ben + UBI + T_B` |
| A6 | saving `S = s_t · Y_d` |
| A7 | consumption `Cons = Y_d − S` |
| A8 | shares: labour `W/Y`, capital `MPK·K/Y`, AI capital `MPC·C/Y`, rents `Π/Y` |

with government consumption `G = γ_G Y`, benefits `Ben = b Σ_g w_g⁻ (U_g + M_g)`,
`UBI = ι · u_B · Y` (a UBI of `u_B` times output per adult to every adult) and public
retraining cost `Ret = c_R · w̄ · (extra retrained and reallocated workers per year)`, where
only the part due to the policy boost is publicly paid: the share `(β_R − 1)/β_R` of the flows.

**A6′ — Saving rate.** `s_t = clamp(s̄ + ε_s (1 − τ_K)(r_t − r₀), 0, s_max)` with
`r = MPK − δ_K`. In Ramsey models the saving rate rises with the return; this reduced form
keeps that feature without solving an intertemporal problem.

Proved identities (`AiSocietyProofs`):

* `shares_sum_one`: labour + capital + AI-capital + rent shares = 1;
* `budget_balanced`: `T = G + Ben + UBI + Ret + T_B`;
* `netCapitalIncome_split`: owners keep `1 − τ_K` of net non-AI capital income and
  `(1 − τ_K)(1 − τ_C)` of net AI income (the wedge used by K1 and T4);
* `disposable_eq`: `Y_d = Y − V − G − Ret` — taxes and transfers only redistribute;
* `resource_constraint`: `Y = Cons + S + G + V + Ret` (consumption, investment, government
  consumption, recruiting, retraining);
* `labour_force_step`: `E' + U' + M' = E + U + M + B + Q_in − Q_out − X` (retirements `X`);
* `flowSteadyState_balances`: inflows equal outflows at `u* = s/(s + f)`;
* `frontierStep_mem`, `adoptionStep_mem`: `0 ≤ φ ≤ 1` and `0 ≤ a ≤ φ` after every step;
  `adoptionStep_no_adoption`, `adoptionFlow_nonneg`: no adoption without profitability, and
  adoption never reverses automation.

## 8. Distribution

Household types: capital owners (population share `o`, no labour income), and for each group
`g` the employed (`E_g`) and the unemployed (`U_g + M_g`).

**D1 — Capital income.** Net capital income `(1 − τ_K)(Y_K − Dep) − τ_C (1 − τ_K)(MPC·C − Dep_C)` is distributed
in proportion to wealth per person; a member of group `g` holds `ω_g` times average wealth,
an owner `ω_o` (US top-1% wealth shares of 30–40% correspond to `ω_o ≈ 30–40` for `o = 0.01`;
Saez & Zucman 2016).

**D2 — Transfers.** Every adult receives the UBI. The balancing transfer `T_B` is paid (or,
if negative, levied) in proportion to market income — a flat rebate or surcharge on wages and
capital income. (A lump-sum per head would make a UBI financed by it distributionally neutral.)

**D3 — Gini.** Disposable income per adult of each type (net wage or benefit, net capital
income, UBI, rebate) gives a discrete distribution; its Gini coefficient is

    G = Σ_i Σ_j p_i p_j |y_i − y_j| / (2 P Σ_i p_i y_i).

Because incomes are equal within a type, this is a **lower bound** of the true Gini; it is
meant for comparing scenarios, not for matching survey Ginis. The household incomes add up to
net disposable income `Y_d − Dep` (tested).

## 9. Parameters

Values are those of the calibrated baseline `scenarios/baseline.json`; the column
"Provisional" gives the value of the first version (`scenarios/provisional/baseline.json`).
"How" says how the value is set: **data** — a statistic of the data in `data/`; **est.** —
estimated by moment matching; **lit.** — taken from the literature, with the range used in the
sensitivity analysis; **scen.** — a scenario choice. Sources, targets, standard errors and the
sensitivity of the results are in [`calibration.md`](calibration.md) and the generated report
[`calibration/us-2025.md`](calibration/us-2025.md). Survey section numbers refer to
[`survey.md`](survey.md).

### Technology

| Symbol | JSON key | Unit | Value | Provisional | How | Source / reasoning |
|---|---|---|---|---|---|---|
| `β` | `production.capitalElasticity` | – | 0.356 | 0.30 | est. | Labour share 0.59 (PWT 11.0, US 2015–2023) together with the other moments. |
| `σ` | `production.taskElasticity` | – | 0.7 | 0.7 | lit. (0.5–0.9) | Elasticity between AI-performed tasks and the labour bundle. Aggregate capital–labour estimates: 0.4–0.6 (Chirinko 2008), 0.5–0.7 (Oberfield & Raval 2021), ≈ 1.25 (Karabarbounis & Neiman 2014, the survey's baseline). A value at or above 1 lets abundant AI capital replace labour without bound and makes output in the fast-AI scenario explode (§10); 0.7 is at the upper end of the estimates below 1. The key uncertainty of the model. |
| `σ_L` | `production.skillElasticity` | – | 1.4 | (0.7) | lit. (1.0–2.9) | Elasticity between the skill groups' tasks: Katz & Murphy (1992) 1.4; 1.6–2.9 in later estimates (Acemoglu & Autor 2011). The provisional version had a single elasticity, equivalent to `σ_L = σ`. |
| `g_Z` | `production.tfpGrowth` | 1/yr | 0.003 | 0.003 | lit. | Only `g_A + g_Z/(1 − β)` is identified; `g_Z` is kept, `g_A` estimated. |
| `Ω` | `production.wealthToOutput` | yr | 3.34 | 3.0 | data | PWT 11.0 capital stock over output, US 2015–2023 (`cn/cgdpo`); Piketty & Zucman (2014) report private wealth–income ratios of 4–6 including land and housing. |
| `δ_K` | `capital.depreciation` | 1/yr | 0.0366 | 0.05 | data | Depreciation of the non-ICT capital stock, US 2015–2023: PWT 11.0 `delta` (0.045) is the rate of all assets including ICT, which the model depreciates separately at `δ_C`, so `δ_K = (δ·Ω − δ_C·c)/(Ω − c)` with `c` the ICT stock over GDP (BEA, 0.115). |
| `δ_C` | `aiCapital.depreciation` | 1/yr | 0.286 | 0.15 | data | BEA fixed-asset accounts: current-cost depreciation of ICT (information processing equipment and software) over its net stock, 2015–2024; Doms, Dunn, Oliner & Sichel (2004) find ≈ 0.5 for PCs including revaluation. |
| `g_p` | `aiCapital.priceDecline` | 1/yr | 0.041 | 0.02 | data | Decline of the ICT price relative to the GDP deflator, 2010–2024 (BEA). GPU price-performance alone doubles every ≈ 2.5 years (Hobbhahn & Besiroglu 2022), but compute is a small part of the bundle. |
| `t_mid` | `capability.midpointYear` | yr | 2040 | 2040 | scen. | |
| `k` | `capability.steepness` | 1/yr | 0.2 | 0.2 | scen. | Capability goes from 12% to 88% of its ceiling in ≈ 20 years. |
| `κ` | `adoption.speed` | 1/yr | 0.094 | 0.15 | data | Half the median logistic diffusion slope of 31 US household technologies introduced since 1900 (Comin & Hobijn 2004 via Our World in Data); interquartile range 0.048–0.139. Mean lag ≈ 11 years once profitable. |
| `ς` | `adoption.costSensitivity` | – | 0.3 | 0.3 | lit. | Width of the profitability switch in log cost ratio; no direct estimate. |
| `α_g` | `groups[].aiAugmentation` | – | 0.10 / 0.15 | 0.10 / 0.15 | lit. | Productivity gain at full capability; Brynjolfsson, Li & Raymond (2025): ≈ +15% (customer support, +30% for less-experienced agents); Noy & Zhang (2023): 40% less time on writing tasks. |

### Skill groups

Two groups: *routine* (workers without a bachelor's degree, routine-task-intensive
occupations) and *non-routine* (bachelor's degree or more, abstract tasks); cf. Autor, Levy &
Murnane (2003), Acemoglu & Autor (2011). The calibration identifies the groups by education,
because that is what the data measure.

| Symbol | JSON key | Unit | Routine | Non-routine | Provisional | How | Source / reasoning |
|---|---|---|---|---|---|---|---|
| `L_g/L` | `laborForceShare` | – | 0.559 | 0.441 | 0.55 / 0.45 | data | Share of the US labour force aged 25+ without / with a bachelor's degree, 2022–2024 (BLS CPS). |
| `e_g` | `entrantShare` | – | 0.559 | 0.441 | (= `L_g/L`) | scen. | Entrants have the current mix: no further educational upgrading in the scenarios. |
| `m_g` | `taskShare` | – | 0.342 | 0.658 | 0.48 / 0.52 | est. | College premium of mean annual earnings 2.07 (Census CPS Table A-3, 2015–2024). |
| `A_g` | `productivity` | – | 1.0 | 1.0 | 1.0 / 1.0 | – | Normalisation (`A_g` and `m_g` are not separately identified from wages alone). |
| `g_A,g` | `productivityGrowth` | 1/yr | 0.0057 | 0.0057 | 0.01 / 0.01 | est. | Growth of real GDP per capita 1.34%/yr (2000–2024), matched by the growth of output per adult in 2025–2035 *without new AI* (capability frozen at its 2025 level; the ICT price still falls 4%/yr): the data years contain no AI beyond ICT, so the baseline's own AI path must not absorb the trend. Together with TFP (`g_Z/(1 − β) = 0.47` points) and ICT deepening this gives 1.31%/yr; standard error 0.0035. |
| `s_g` | `separationRate` | 1/yr | 0.244 | 0.127 | 0.35 / 0.20 | est. | Unemployment of 4.2% (no bachelor's degree) and 2.25% (bachelor's or more), BLS CPS 2015–2019 and 2022–2024, given `f₀`. |
| `a_g(0)` | `initialAutomation` | – | 0.178 | 0.059 | 0.15 / 0.05 | est. | ICT capital worth 0.115 of GDP (BEA, 2015–2024); non-routine share one third of the routine share. |
| `φ̄_g` | `maxAutomation` | – | 0.45 | 0.40 | 0.45 / 0.40 | scen. | Eloundou et al. (2024): 47–56% of all tasks in the US could be done much faster with LLMs plus complementary software — exposure, which overstates full automation. |
| `ν_g` | `newTaskRate` | 1/yr | 0.004 | 0.006 | 0.004 / 0.006 | lit. (0.002–0.008) | Acemoglu & Restrepo (2019): reinstatement raised labour's task content by ≈ 0.47%/yr in 1947–87 and ≈ 0.35%/yr in 1987–2017, against displacement of ≈ 0.48 and 0.70%/yr. Autor et al. (2024): most current employment is in job types that did not exist in 1940. |
| `ω_g` | `relativeWealth` | – | 0.4 | 1.0 | 0.4 / 1.0 | lit. | Wealth per person relative to the average; with owners at 33 the bottom 99% hold ≈ 2/3 of wealth. |

### Labour market

| Symbol | JSON key | Unit | Value | Provisional | How | Source / reasoning |
|---|---|---|---|---|---|---|
| `ξ` | `labourMarket.matchingElasticity` | – | 0.5 | 0.5 | lit. | Petrongolo & Pissarides (2001): 0.5–0.7. |
| `η` | `labourMarket.bargainingPower` | – | 0.5 | 0.5 | lit. (0.3–0.72) | `η = ξ` (Hosios 1990 condition). |
| `f₀ = μ` | `labourMarket.jobFindingRate` | 1/yr | 5.53 | 4.0 | data | Job-finding hazard from CPS unemployment by duration (Shimer 2012 method), 2015–2019 and 2022–2024; ≈ 0.37 per month. Far below 0.1 per month in Germany, France or Italy (Hobijn & Şahin 2009). |
| `r̄` | `labourMarket.discountRate` | 1/yr | 0.04 | 0.04 | lit. | |
| `ℓ` | `labourMarket.homeProduction` | – | 0.15 | 0.15 | lit. (0.05–0.4) | With `b = 0.4`, `z ≈ 0.55` of the wage: between Shimer (2005, 0.4 of productivity) and Hagedorn & Manovskii (2008, 0.955). |
| `χ` | `labourMarket.displacementIntensity` | – | 0.5 | 0.5 | lit. (0.25–0.75) | Half of the workers in newly automated tasks lose their job; the rest are redeployed. No direct estimate. |
| `ρ_M` | `labourMarket.retrainingRate` | 1/yr | 0.5 | 0.5 | lit. (0.25–1.0) | Mean two years to retrain and search again. Displaced workers lose 1.4 (good times) to 2.8 (recessions) years of earnings in present value (Davis & von Wachter 2011), far more than a standard matching model generates. |
| `ρ` | `labourMarket.reallocationRate` | 1/yr | 0.2 | 0.2 | lit. | Per unit of relative wage gap. |

### Households, government, policy

| Symbol | JSON key | Unit | Value | Provisional | How | Source / reasoning |
|---|---|---|---|---|---|---|
| `s̄` | `savings.rate` | – | 0.272 | 0.25 | est. | Gross domestic investment 21.5% of GDP (BEA, 2015–2024); the model's saving rate applies to disposable income `Y − G − V − Ret`. |
| `ε_s` | `savings.returnSensitivity` | – | 0.5 | 0.5 | lit. | Reduced form; no single estimate. |
| `s_max` | `savings.maxRate` | – | 0.4 | 0.4 | lit. | |
| `n` | `population.growth` | 1/yr | 0.0060 | 0.003 | data | US population growth 2015–2024 (BEA). |
| `ϖ` | `population.retirementRate` | 1/yr | 0 | (0) | scen. | No retirement in the scenarios (the labour force only grows); 0.025 in the back-test. |
| `o` | `population.ownerShare` | – | 0.01 | 0.01 | lit. | Top 1%. |
| `ω_o` | `population.ownerRelativeWealth` | – | 33 | 33 | lit. | Top-1% wealth share ≈ 1/3 (Saez & Zucman 2016 report ≈ 42% for the US in 2012). |
| `τ_L` | `fiscal.laborTax` | – | 0.30 | 0.30 | lit. | Average effective labour tax rates in OECD countries. |
| `τ_K` | `fiscal.capitalTax` | – | 0.25 | 0.25 | lit. | |
| `γ_G` | `fiscal.govConsumptionShare` | – | 0.20 | 0.20 | lit. | |
| `b` | `fiscal.unemploymentReplacement` | – | 0.40 | 0.40 | lit. | OECD net replacement rates for the initial phase of unemployment vary widely around this value. |
| `t_P`, `T_P` | `policy.startYear`, `policy.phaseInYears` | yr | 2027, 5 | 2027, 5 | scen. | |
| `τ_C` | `policy.aiTax` | – | 0 | 0 | scen. | Policy lever: tax on net AI-capital income after the capital income tax (A3). |
| `u_B` | `policy.ubiShare` | – | 0 | 0 | scen. | Policy lever. |
| `β_R` | `policy.retrainingBoost` | – | 1 | 1 | scen. | Policy lever: multiplier on `ρ_M` and `ρ`. Card, Kluve & Weber (2018) find training programmes' effects small in the short run and larger after 2–3 years. |
| `c_R` | `policy.retrainingCost` | mean wages | 0.5 | 0.5 | scen. | |
| `Δh` | `policy.hoursReduction` | – | 0 | 0 | scen. | Policy lever. |

## 10. Scenarios and results

All scenarios are in `scenarios/` (format: [`scenarios.md`](scenarios.md)); `fast-ai` and the
policy variants extend `baseline`.

| Scenario | Changes relative to its base |
|---|---|
| `baseline` | — |
| `fast-ai` | capability midpoint 2031, `k = 0.45`; `φ̄ = 0.75 / 0.70`; `κ = 0.3`; `g_p = 0.05` |
| `slow-adoption` | `κ = 0.04`, `ς = 0.15` |
| `new-tasks` | `ν = 0.015` in both groups |
| `fast-ai-retraining` | fast AI + `β_R = 3` |
| `fast-ai-ai-tax-ubi` | fast AI + `τ_C = 0.3`, `u_B = 0.1` |
| `fast-ai-working-time` | fast AI + `Δh = 0.1` |
| `full-automation` | limiting case: `φ̄ = 1`, `ν = 0`, fast capability, 75 years |

Figures are produced by `scripts/run-all.sh` and `scripts/plot.py`.

![Automated share of routine tasks](figures/automation-routine.svg)

![Unemployment rate](figures/unemployment.svg)

![Labour share](figures/labor-share.svg)

![GDP per adult](figures/gdp-per-adult.svg)

![Routine wage](figures/wage-routine.svg)

The results below are those of the calibrated scenarios (`scripts/run-all.sh`); the
provisional scenarios give the numbers of the first version, and
[`calibration.md`](calibration.md) §3 compares the two. Uncertainty ranges and the
sensitivity to the parameters the data do not pin down are in the calibration report.

![Labour share: calibrated vs. provisional](figures/calibrated-vs-provisional.svg)

**Technology scenarios.** In the baseline the automated share of routine tasks rises from 18%
to 41% by 2075. The labour share falls from 59% to a trough of 53% in the early 2060s and ends
at 54%. Unemployment rises from 3.4% to a peak of 5.1% around 2050, under a third of it structural,
before displaced workers retrain. Output per adult grows 2.9% a year (4.3-fold by 2075); without new AI (capability frozen at its 2025 level) it would grow 1.3% a year, the trend the calibration matches, so AI adds about 1.6 points a year. Fast
AI compresses this into the 2030s: unemployment peaks near 13% in 2037, about two thirds of it
structural (displaced workers who have not yet retrained). The labour share falls to about 37%
in the early 2040s and then *recovers* to 56% by 2075: with `σ < 1`, once AI capital is
abundant the remaining labour tasks become the scarce factor, and new tasks keep diluting
automation. Real wages fall behind output during the transition but are not lower in absolute
terms at any point, because augmentation and capital deepening raise the marginal product of
the remaining labour tasks. The college premium narrows (2.07 → 1.70 by 2075), although routine
tasks are automated faster: unemployed routine workers keep moving to the better-paid group
(L8), and with `σ_L = 1.4` that supply shift outweighs the demand shift. Slow adoption spreads the same frontier over decades: unemployment
barely moves (peak 4.4%), and income gains are smaller. Strong new-task creation keeps the
labour share higher (55% in 2075), but in this model it lowers output (by 12% in 2075), because new
tasks are only modelled as labour-intensive, not as more productive (see limitations).

**Growth and the interest rate.** The fast-AI numbers above come with growth far outside
historical experience: output per adult is about **48 times** its 2025 level by 2075 (7.7% a
year). The net return on capital `r = MPK − δ_K` rises from 7.3% in 2025 to a peak of about
**39%** in 2044 (baseline: 7.4% → 13% around 2065). Both are mechanical consequences of the
model's structure: cheap AI capital makes the automated tasks nearly free, the remaining
labour tasks and traditional capital become scarce (`σ < 1`), and saving cannot rise above
`s_max = 0.4` to arbitrage the return away (K1, A6′). With `σ = 0.9` (re-calibrated) growth is
13.4% a year and the peak return 63%. In `full-automation` the return exceeds 400% at the end
of the run, and output per adult grows by thirteen orders of magnitude. These paths are not
forecasts. They show that the scenario's assumptions on AI prices and capability imply returns
that a model with forward-looking saving, adjustment costs or a finite supply of complementary
inputs (energy, land, data) would cap. Read the labour-share and unemployment results with
this in mind.

![Policy: unemployment](figures/policy-unemployment.svg)

![Policy: Gini](figures/policy-gini.svg)

**Policy variants (fast AI).** Retraining (three times faster) cuts the unemployment peak
from about 13% to about 8.3% at a small fiscal cost. Because it also speeds up reallocation
(L8), more workers end up in the non-routine group; output in 2075 is about 4% higher and the
college premium lower (1.33 instead of 1.70). An AI tax of 30% that funds a UBI of 10% of output per adult lowers
the Gini of disposable income across household types by about 0.06 at the peak (0.33 → 0.28)
and by 0.04 in 2075. Its output cost is at most about 1% (mid-2040s) and vanishes by 2075.
The cost comes from lower AI *investment* (the AI capital stock is about 7% smaller in 2075),
not from slower automation: adoption is bound by the frontier (T4), and the automated shares
are the same with and without the tax (0.73 / 0.68 in 2075). Shorter hours lower output
roughly in proportion and raise hourly wages, but do not reduce unemployment: in a
search-and-matching model job creation depends on the surplus per job, not on the amount of
work to share — in line with the evidence from French and German hours reductions (Crépon &
Kramarz 2002; Chemin & Wasmer 2009; Hunt 1999).

![Full automation](figures/full-automation.svg)

**Limiting cases.** Without automation, new tasks and augmentation, the model converges to a
balanced growth path with growth `g_A + g_Z/(1 − β)` and constant shares and unemployment
(test `limiting case: no automation`). With full automation (`φ̄ = 1`) and no new tasks the
labour share goes to zero (test `limiting case: full automation`). Both hold for every
parameter value in the respective class, but are tested for the defaults only.

**Sensitivity.** The elasticity `σ` dominates the results, and the calibration cannot pin it
down: every value between 0.5 and 0.9 fits today's US data about equally well. Re-calibrated at
`σ = 0.5`, fast-AI output per adult grows 5.5% a year and the labour share returns to 61% by
2075; at `σ = 0.9` growth is 13.4% a year (close to an "AI growth explosion" in the sense of
Aghion, Jones & Jones 2019 and Nordhaus 2021) and the labour share recovers only to 36%. The
unemployment peak depends almost only on the displacement and retraining parameters `χ` and
`ρ_M`, which have no empirical counterpart in our data (8.4–17.7% across their ranges). The
full table is in [`calibration/us-2025.md`](calibration/us-2025.md).

## 11. Assumptions and limitations

* **One final good.** Prices of consumption goods relative to each other (the Baumol cost
  disease, cheaper AI-intensive services) are not modelled; the only relative price is that of
  AI capital. A multi-sector extension (CES over sectors with sector-specific task blocks) is
  the natural next step but needs a numerical equilibrium in factor allocation.
* **Uniform productivity within factor blocks.** Within a group's domain all tasks are equally
  hard for labour and for AI, so the automation decision is all-or-nothing per task block; the
  logistic profitability switch (T4) stands in for heterogeneity.
* **Exogenous technology.** Capability, the automation ceiling, new-task creation and
  productivity growth are paths, not outcomes of R&D or profits. In particular, new-task
  creation does not respond to automation as in Acemoglu & Restrepo (2018).
* **New tasks are not more productive** than old ones here; in the data new work is
  concentrated in high-productivity occupations (Autor et al. 2024).
* **Myopic and representative saving.** No intertemporal optimisation; a single saving rate
  for all households; wealth shares across types are fixed parameters, so wealth concentration
  does not evolve with AI ownership.
* **Closed economy.** No trade, offshoring or capital flows; AI capital is produced from the
  final good at an exogenous relative price.
* **Two skill groups and type-level incomes.** The Gini is a lower bound; there is no
  within-group dispersion, no superstar firms (Autor et al. 2020) and no market power beyond
  match rents.
* **Labour supply** is inelastic apart from the hours policy; participation does not respond
  to wages or UBI.
* **Reduced-form displacement and retraining.** `χ`, `ρ_M` and `ρ` have no direct empirical
  counterparts yet; the calibration should target displaced-worker re-employment rates and
  the transitions observed after computerisation and the China shock.
* **Euler time stepping** (quarterly) for the frontier, adoption and capital; the labour flows
  use the exact within-step solution.

## 12. Implementation and serving

* `AiSociety/Spec.lean` — scalar-generic equations (accounts, flows, frontier, adoption).
* `AiSociety/Equations.lean` — Float equations with `exp`, `log`, powers.
* `AiSociety/Model.lean` — state, one step, simulation, annual records.
* `AiSociety/Scenario.lean` — scenario files (`extends`), results JSON and CSV.
* `AiSocietyProofs/` — proofs of §7 and of the bounds, with core Lean's `grind` (no mathlib).
* `Tests/Main.lean` — `lake test`.

A 50-year run (200 quarterly steps) takes a few milliseconds. Options for the website:

1. **Small Lean HTTP service** wrapping `simulate` (JSON in, JSON out). Simplest, keeps one
   implementation; needs a server.
2. **WebAssembly.** Lean compiles to C; compiling that C together with the Lean runtime with
   Emscripten is possible in principle, but there is no officially supported WASM target, so
   it needs a feasibility test (binary size, runtime initialisation).
3. **Port to TypeScript** for client-side runs, with golden-file tests that compare it with
   the Lean CLI on all scenarios and on random parameter draws.
4. **Precomputed grid**: run the Lean model on a grid of slider values at build time and serve
   static JSON; no runtime code, but only the grid's combinations.

## 13. Value chain: who captures the gains from AI

Sections 1–10 ask how large the gains from AI are and how they divide between labour and
capital. This section asks **who captures them**: the suppliers of compute and energy, the
model providers, the intermediaries that sell AI services, the owners of the firms that use AI
to make other things, their workers, or the consumers of those things. The evidence behind
the design and the parameter values is in [`value-capture.md`](value-capture.md).

The block is an **overlay** on the economy of sections 2–8: it takes a scenario's economy as
given, compares it with a counterfactual without AI progress, and splits the difference. It
does not feed back into the economy, so the phase-1 equations and scenarios are unchanged
(see the limitations below).

### Structure

AI services reach the adopting firms through three layers:

| Layer | Cost share at competitive prices | Markup | Constrained by |
|---|---|---|---|
| compute and energy (chips, data centres, power) | `θ_H` | `μ_H(τ)`, a path | building capacity (the path falls) |
| model providers (closed models) | `θ_M` (serving, staff) | Cournot, `N_M` firms | open-weight models (premium `g`) |
| intermediaries (applications, software vendors, integrators) | `θ_I` (integration, sales, support) | Cournot, `N_I` firms | in-house development (premium `h`) |

Prices are per unit of AI services and measured in units of the **competitive delivered cost**:
if every layer sold at cost, a unit would cost `θ_H + θ_M + θ_I = 1`. A share `ω(τ)` of AI
services is built on open-weight models, which carry no provider markup. Every time-varying
parameter is a path `x(τ) = x_∞ + (x_0 − x_∞) 2^{−τ/h}` that moves from an initial to a final
value with half-life `h`.

### Equations

**Prices (V1–V3).**

```
p_H = (1 + μ_H) θ_H                                      compute in one unit          (V1)
p_M^closed = (1 + μ_M)(p_H + θ_M),   p_M^open = p_H + θ_M                             (V2)
p_M = (1 − ω) p_M^closed + ω p_M^open
m = (1 + μ_I)(p_M + θ_I)                                  delivered price              (V3)
```

**Rents per unit (V4).** `μ_H θ_H` (compute), `(1 − ω) μ_M (p_H + θ_M)` (providers, before
fixed costs), `μ_I (p_M + θ_I)` (intermediaries). They sum to `m − 1` (proved:
`Chain.deliveredPrice_eq`), and `m ≥ 1` whenever markups and cost shares are non-negative
(`Chain.one_le_deliveredPrice`).

**Markups (V5).** A layer with `N` symmetric Cournot competitors facing demand elasticity `ε`
has Lerner index `L = min(1/(N ε), 0.9)` and markup `μ = L/(1 − L)`. The provider markup is
capped by the open-weight premium, `μ_M = min(μ(N_M, ε), g(τ))`: users will not pay more than
`1 + g` times the cost of self-hosting an open model of slightly lower quality. The
intermediary markup is capped by the in-house option, `μ_I = min(μ(N_I, ε), h)`. `N` is the
effective number of firms (the inverse Herfindahl index). The compute markup `μ_H(τ)` is a
path: it reflects scarcity (chips, data-centre capacity, grid connections) and the market
power of a few chip designers, and falls as capacity is built.

**Demand and the competitive benchmark (V6).** The economy of sections 2–8 is the
**competitive benchmark**: AI capital there is rented at its user cost, i.e. the chain sells at
cost. For each year the block takes from the AI scenario and from the counterfactual (same
parameters, but `φ̄_g = a_g(0)` and `α_g = 0`: nothing beyond today's automation becomes
feasible and AI does not augment labour):

```
ΔY*  = (Y − Dep)_AI − (Y − Dep)_0        gain in net output
ΔWB* = (Σ w_g E_g)_AI − (Σ w_g E_g)_0    gain in the wage bill
Q*   = max(0, (MPC·C)_AI − (MPC·C)_0)    spending on AI services at cost
```

Demand for AI services has constant elasticity, `Q(P) = Q* P^{−ε}`, and passes through the
competitive point `(Q*, 1)`. Its elasticity is set so that the surplus under it equals the gain
of the economy: `∫₁^∞ Q(P) dP = Q*/(ε − 1) = ΔY*`, i.e.

```
ε = 1 + Q* / ΔY*                                                                    (V6)
```

So the demand curve is *calibrated to the economy*, not chosen freely. A constant-elasticity
curve has a finite surplus only if `ε > 1`, so (V6) always gives `ε > 1`, whereas the survey
suggests 0.5–1.5 (see the parameters below). Under this calibration: where AI creates a
large gain relative to what is spent on it, demand is inelastic (the uses are worth far more
than they cost) and markups are high; where gain and spending are close, demand is elastic.
Years without a gain yet use the elasticity of the nearest later year.

**Quantity and deadweight loss (V7).** At the delivered price `m`, AI use falls to
`q = m^{−ε}` of the competitive level, spending is `m q Q*`, and the surplus lost is the
deadweight loss

```
DWL = Q* [ (m^{1−ε} − 1)/(1 − ε) − (m − 1) m^{−ε} ]   (log m − (m − 1)/m when ε = 1).
```

**Linear demand (V7′, sensitivity check).** With `valueChain.demand = "linear"` demand is
instead linear through the same competitive point with the same surplus at cost: its choke
price is `P̄ = 1 + 2/(ε − 1)` and

```
q = max(0, 1 − (m − 1)(ε − 1)/2),   DWL = Q* (m − 1)(1 − q)/2   (Q*/(ε − 1) = ΔY* once m ≥ P̄).
```

The markups (V5) are left as they are, so the check compares the two curves at the same chain
prices. Near the competitive point linear demand is much less elastic (point elasticity
`(ε − 1)/2` at `P = 1`), so moderate markups cut AI use less; but it has no tail, so a price
at or above `P̄` loses the whole gain.

**The split (V8–V9).**

```
S   = ΔY* − DWL − F,          F = N_M f_M Y                     AI surplus
S_W = (1 − DWL/ΔY*) ΔWB*                                         workers
S_H = μ_H θ_H q Q*                                               compute and energy
S_M = (1 − ω) μ_M (p_H + θ_M) q Q* − F                            model providers
S_I = μ_I (p_M + θ_I) q Q*                                       intermediaries
A   = S − S_W − S_H − S_M − S_I                                  adopting firms   (V8)
S_C = ρ A,   S_O = (1 − ρ) A                                     consumers, owners (V9)
```

`F` are the providers' fixed costs (training runs, research), `f_M` of output per frontier
provider; more providers means more duplicated fixed costs. The workers' gain shrinks with the
deadweight loss in proportion. `A` is what the adopting firms gain from AI after paying the
chain and the change in wages; a share `ρ(τ)` of it is passed on to their customers through
lower prices (consumers), the rest is retained by their owners. The six parts sum to `S` and
their shares to one (`Split.parts_sum`, `Split.shares_sum_one`, proved in every field;
`lake test` checks them along every path).

**Accounting convention.** Workers' gain is the change in labour income; consumers' gain is
the fall in prices from pass-through, which accrues to all households in proportion to their
spending. A worker is also a consumer and may own shares; the split is by *channel*, not by
person. In the one-good economy of sections 2–8 all of `A` is capital income; the overlay
reinterprets it as firms' gain that is either kept (profits) or passed on (lower prices).

**Summary.** The model reports every part as a share of output each year, and their present
values (discounted at `valueChain.discountRate`) and shares of the present value of `S`.

### A bound on what a monopolist can take, and how it depends on the demand curve

With constant-elasticity demand a monopolist on the whole chain prices at `m = ε/(ε − 1)` and
keeps `(ε − 1)/(2ε − 1)` of the realised surplus (checked in `lake test`), which is below one
half for every `ε`; of the *potential* surplus `Q*/(ε − 1)` it keeps `((ε − 1)/ε)^ε < 1/e`.
So, **with this demand curve**, market power upstream cannot by itself capture most of the
gain from AI; it can only do so when the gain is small relative to AI spending (large `ε`), and
then markups are small. Rents stacked over several layers (double marginalisation) raise the
chain's total take but also the deadweight loss.

The bound is a property of the isoelastic tail: most of the surplus comes from uses that are
worth far more than their cost, and a monopolist cannot price them all without losing the
rest. **With linear demand** (V7′) a monopolist prices at the midpoint `m = 1 + 1/(ε − 1)`,
sells half the competitive quantity and keeps **2/3 of the realised surplus** and 1/2 of the
potential surplus; the deadweight loss is 1/4 of the potential surplus (both checked in
`lake test`). For `ε = 1.5` the isoelastic monopolist keeps 1/4 of the realised surplus and 19%
of the potential, against 2/3 and 1/2 under linear demand. The small-chain-share and
small-deadweight-loss results below therefore depend on the curvature of demand, which no
evidence pins down; the sensitivity scenarios quantify this.

### Parameters

| Parameter | Symbol | Central value | Range in scenarios | Basis |
|---|---|---|---|---|
| `costShares.compute` | `θ_H` | 0.5 | 0.3–0.7 | compute is 55–60% of a frontier provider's operating costs ([value-capture.md](value-capture.md) §2.2); intermediaries add their own costs |
| `costShares.provider` | `θ_M` | 0.2 | 0.1–0.2 | provider staff, serving and sales costs |
| `costShares.intermediary` | `θ_I` | 0.3 | 0.2–0.6 | integration, sales and support of applications (§6) |
| `compute.markup` | `μ_H` | 1.5 → 0.3, half-life 4 y | 0.1–4 | accelerator prices are 3.4–4× their cost of goods (markup 2.4–3), clouds earn 30–40% operating margins, energy is a few per cent of compute cost (§5); assumed to fade as capacity and custom chips arrive |
| `providers.number` | `N_M` | 3 | 1–8 | effective number of providers by enterprise API spend 2.4 (2026) to 3.5 (2025); 3–5 labs at the frontier (§2.3) |
| `providers.fixedCostShare` | `f_M` | 0.05% of output | 0.05–0.1% | research and training of $10–20bn a year per frontier lab in 2025, about 0.03–0.07% of US GDP, growing fast (§2.2, §3.2) |
| `providers.openWeightPremium` | `g` | 1.0 → 0.2, half-life 5 y | 0.02–100 | open-weight models trail the frontier by 3–4 months (about a year in 2023–24), at about a fifth of the price per token (§4); serving gross margins of 30–45% (§2.2) |
| `providers.openWeightShare` | `ω` | 0.2 → 0.35, half-life 5 y | 0–0.7 | 19% of enterprise usage (4% of spend), about a third of OpenRouter tokens (§4.3) |
| `intermediaries.number` | `N_I` | 8 | 1–8 | many application companies with thin or negative gross margins (§6) |
| `intermediaries.inHousePremium` | `h` | 0.3 | 0.3–100 | firms can call model APIs directly; providers sell applications themselves (§6) |
| `adopters.passThrough` | `ρ` | 0.5 → 0.7, half-life 5 y | 0.1–1 | 0.5–0.9 (0.7 central) from cost pass-through studies (§8); the slower start is an assumption |
| `discountRate` | | 3% | | |

The value-chain parameters are provisional (not calibrated); the economies they run on are the
calibrated scenarios of section 10. The demand elasticity is not a parameter: it follows from the
economy by (V6), which forces `ε > 1`. In the scenarios it lies between 1.09 (fast-AI economy,
2075) and 2.05 (full automation, 2040), at or above the upper end of the 0.5–1.5 that the survey suggests for lack of any
credible estimate (§10.2); a lower elasticity would mean higher Cournot markups, up to the cap
of the Lerner index at 0.9. Fixed costs are a constant share of output (`F = N_M f_M Y`): they
are 0.15% of output in every year in the central case and so become negligible relative to the surplus
where the economy grows explosively (full automation, where the present value of `S` is about
6·10¹² in model units), whereas the frontier's actual training costs may grow faster or
slower than output.

### Scenarios and results

Value-chain scenarios are in `scenarios/value-chain/` (format in [`scenarios.md`](scenarios.md));
each names the economy it runs on. Eight run on the fast-AI economy (one on the baseline);
five on the full-automation limiting case, in which AI replaces labour so that workers gain
nothing.

| Scenario | Economy | What changes |
|---|---|---|
| `central` | fast-AI | central values above |
| `central-baseline` | baseline | central values |
| `concentrated-providers` | fast-AI | `N_M = 1.5`, open models far behind (`g = 2`, `ω = 5%`), double fixed costs |
| `commoditised-models` | fast-AI | `N_M = 8`, open models close the gap (`g` 0.3 → 0.02) and carry 30 → 70% of use |
| `compute-bottleneck` | fast-AI | compute markup 3 → 1.5 (half-life 8 y), compute 60% of cost |
| `platform-intermediaries` | fast-AI | `N_I = 1.2`, in-house premium 2 |
| `strong-pass-through` | fast-AI | `ρ` 0.8 → 1 |
| `weak-pass-through` | fast-AI | `ρ` 0.1 → 0.2 |
| `automation-central` | full automation | central values |
| `automation-monopoly-provider` | full automation | one provider, no open models, cheap compute, `ρ = 0.5` |
| `automation-concentrated-chain` | full automation | monopoly provider, one platform, compute markup 2 |
| `automation-strong-pass-through` | full automation | `ρ` 0.8 → 1 |
| `automation-weak-pass-through` | full automation | `ρ` 0.1 → 0.2 |
| `central-linear-demand`, `concentrated-providers-linear-demand`, `automation-central-linear-demand`, `automation-monopoly-provider-linear-demand` | as the scenario named | linear demand (V7′) |

![Shares of the present value of the AI surplus](figures/value-chain-shares.svg)

![Constant-elasticity vs linear demand](figures/value-chain-demand.svg)

![Central value chain on the fast-AI economy](figures/value-chain-central.svg)

![Central value chain on the full-automation economy](figures/value-chain-automation.svg)

**What the scenarios show** (present values over the horizon, discounted at 3%; calibrated
economies, provisional value-chain parameters; constant-elasticity demand unless stated — the first two points are
properties of its tail and change with linear demand, see the last point):

* **The AI value chain takes a small share in most configurations.** In the central case
  compute and energy, model providers and intermediaries together get about 5% of the
  surplus on the fast-AI economy and 15% under full automation; their share is highest early
  (15–17% of the annual surplus from 2028 to 2035 on the fast-AI economy, when compute is scarce) and falls as compute
  markups fade and open-weight models close the gap. Providers' fixed costs exceed their
  margins in the first years. With commoditised models providers' present value is slightly
  negative: their margins do not cover the fixed costs.
  AI use is 33–68% of the competitive level on the fast-AI economy, yet the deadweight loss
  is only 1–13% of the gain each year, because of the isoelastic tail.
* **Concentration moves rents between layers but, with isoelastic demand, cannot capture the
  bulk.** A concentrated
  provider market (`N_M = 1.5`, no open-weight competition) raises providers' share from 1% to
  7%; a monopoly provider on the full-automation economy reaches 23%, close to the
  monopoly bound. Stacking monopolies at every layer (`automation-concentrated-chain`) gives
  the chain 38% of a surplus that is a third as large as in the central case:
  triple marginalisation raises the delivered price thirteenfold in 2025, falling to six- to
  tenfold from the late 2030s, and cuts AI use to 1.6–1.8% of the competitive level, yet a
  quarter to a third of the surplus remains, again because of the isoelastic tail.
* **Workers' share does not respond to the chain — by construction.** On the fast-AI economy
  workers get 56% of the surplus in every value-chain scenario, because the wage gain is taken
  from the competitive run of the economy and only scaled by `1 − DWL/ΔY*` (V8); even where
  AI use falls to a tenth of the competitive level (`platform-intermediaries`), wages are not
  recomputed. This is a consequence of the overlay not feeding back into the economy (see the
  limitations), not a finding about these scenarios: a coupled model, in which higher AI
  prices slow automation, could move workers' share either way. What the overlay does show is
  that the share follows the economy (section 10): low at first (the 2030s, while
  displacement dominates) and rising later, and zero under full automation.
* **Pass-through decides between consumers and owners.** What is left after workers and the
  chain goes to the adopting firms; with strong pass-through consumers get 39% (fast AI) or
  85% (full automation) of the surplus, with weak pass-through the owners of the adopting
  firms get 32% or 68%. Consumers are the largest group in the central full-automation case
  (59%) and from 2035 to 2042 in the central fast-AI case.
* **Linear demand raises the chain's share and lowers the deadweight loss at moderate
  markups, but makes concentration far more profitable and stacked monopolies ruinous.** At
  the same chain prices, linear demand cuts AI use less (to 72–98% of the competitive level in
  the central fast-AI case) and the deadweight loss is 0–8% of the gain. The chain's share
  rises from 5% to 7% (fast AI) and from 15% to 22% (full automation); a concentrated
  provider market gives providers 16% instead of 7%, and a monopoly provider under full
  automation 55% instead of 23%, so a single layer *can* capture most of the surplus. Stacked
  monopolies (`automation-concentrated-chain`) would price above the choke price
  `1 + 2/(ε − 1)` (3–4 here), so nothing would be sold and the whole gain would be lost;
  under linear demand such a chain would have to price lower, which this block does not
  model. Workers' share is unchanged (56%), for the reason above.

So, under these assumptions (in particular constant-elasticity demand), the group that
captures most is **workers** when AI complements
labour enough for wages to rise, and otherwise **consumers** if adopting sectors are
competitive and **owners of adopting firms** if they are not; the AI providers' share is
bounded and is largest early. With less convex demand the bound fails: a concentrated layer
can then take the larger part of the surplus. This mirrors the historical pattern that innovators capture a
small share of the social return of their innovations (Nordhaus 2004; see
[`value-capture.md`](value-capture.md)).

### Limitations

* **No feedback to the economy.** Markups lower AI use along the demand curve (V7), but the
  economy of sections 2–8 is not re-run with the higher price, so adoption, wages and capital
  accumulation do not respond to the chain's market structure except through the
  proportional scaling of the wage gain. A coupled version would pass the delivered markup
  `m(τ)` into the AI user cost (T4, K1).
* **Constant-elasticity demand calibrated to one number.** (V6) pins the elasticity by the
  ratio of AI spending to gain and forces `ε > 1`; the true demand curve may be more or less
  convex. The monopoly bound and the small deadweight losses hold only for the isoelastic
  curve; the linear-demand scenarios show how much this matters. They hold the chain's prices
  fixed instead of recomputing the markups for linear demand.
* **Workers' gain does not respond to the chain.** It is the competitive run's wage gain scaled
  by the deadweight loss; the workers' share is therefore an output of the economy, not of the
  value-chain scenario.
* **The competitive benchmark includes the returns to the extra capital** that AI induces
  households to save; these are part of `ΔY*` and end up in `A`.
* **Static market structure.** `N_M`, `N_I` and the caps are paths, not outcomes of entry,
  exit, vertical integration or regulation. Cournot with symmetric firms ignores product
  differentiation, price discrimination (subscriptions, enterprise contracts) and bundling.
* **Fixed costs scale with output** (a constant 0.15% of it in the central case), not with the
  frontier's compute needs, so they are negligible in the explosive full-automation economy; open-weight
  developers' fixed costs are not counted.
* **Pass-through is a parameter**, not derived from the market structure of the adopting
  sectors; it is uniform across sectors.
* **Ownership is not traced.** The owners of providers, compute firms and adopting firms are
  partly the same households (pension funds, index investors); the split is by channel.
* **Closed economy.** In reality most frontier providers and chip designers are in the United
  States; their rents are, for other countries, payments abroad.

### Implementation

* `AiSociety/ValueChain/Spec.lean` — scalar-generic prices, rents and split (V1–V4, V8, V9).
* `AiSociety/ValueChain/Params.lean` — parameters and paths.
* `AiSociety/ValueChain/Model.lean` — counterfactual, markups, demand, annual records, summary.
* `AiSociety/ValueChain/Scenario.lean` — value-chain scenario files and results.
* `AiSocietyProofs/ValueChain.lean` — the identities and the price bound.
* `Tests/ValueChain.lean` — identities along paths, limits, monotonicity, formulas.
* `ai-society value-chain <file> --out <json> --csv <csv>`; `scripts/run-value-chain.sh`;
  `scripts/plot_value_chain.py`.

## References

Full references with DOIs are in [`survey.md`](survey.md). Cited here: Acemoglu & Autor (2011);
Acemoglu & Restrepo (2018, 2019, 2022); Aghion, Jones & Jones (2019); Autor, Chin, Salomons &
Seegmiller (2024); Autor, Dorn, Katz, Patterson & Van Reenen (2020); Autor, Levy & Murnane (2003); Brynjolfsson, Li & Raymond (2025); Card, Kluve & Weber (2018);
Chemin & Wasmer (2009); Chirinko (2008); Comin & Hobijn (2010); Crépon & Kramarz (2002); Davis &
von Wachter (2011); Doms, Dunn, Oliner & Sichel (2004); Eloundou, Manning, Mishkin & Rock (2024);
Hagedorn & Manovskii (2008); Hobbhahn & Besiroglu (2022); Hobijn & Şahin (2009); Hosios (1990)*;
Hunt (1999); Jacobson, LaLonde & Sullivan (1993); Karabarbounis & Neiman (2014); Noy & Zhang
(2023); Nordhaus (2021); Oberfield & Raval (2021); Petrongolo & Pissarides (2001); Piketty &
Zucman (2014); Pissarides (2000); Saez & Zucman (2016)*; Shimer (2005).

\* Not in the survey:

* Comin, D., & Hobijn, B. (2004). Cross-country technology adoption: making the theories face
  the facts. *Journal of Monetary Economics*, 51(1), 39–83.
  https://doi.org/10.1016/j.jmoneco.2003.07.003
* Shimer, R. (2012). Reassessing the ins and outs of unemployment. *Review of Economic
  Dynamics*, 15(2), 127–148. https://doi.org/10.1016/j.red.2012.02.001
* Hosios, A. J. (1990). On the efficiency of matching and related models of search and
  unemployment. *Review of Economic Studies*, 57(2), 279–298. https://doi.org/10.2307/2297382
* Saez, E., & Zucman, G. (2016). Wealth inequality in the United States since 1913: Evidence
  from capitalized income tax data. *Quarterly Journal of Economics*, 131(2), 519–578.
  https://doi.org/10.1093/qje/qjw004
