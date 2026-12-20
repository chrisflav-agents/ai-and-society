# Model specification

This document states the model completely: every equation, every parameter with its unit,
default value and source, the assumptions behind them and what the model cannot do. The Lean
code in `AiSociety/` implements exactly these equations; equation labels (P1, L3, …) appear in
the docstrings of the corresponding definitions. The literature behind the design choices is
surveyed in [`survey.md`](survey.md).

> **Status: provisional.** The parameter values below are placeholders chosen to be in the
> range of published estimates. The model has not yet been calibrated to data or back-tested
> on historical episodes, so the scenario results are illustrations of the mechanisms, not
> forecasts.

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

*In all current scenarios the switch is practically inert: adoption is bound by the frontier,
not by cost.* From 2025 on, `π_g` stays between 0.985 and 1.000 in every scenario except
`full-automation`, also with a 30% AI tax, so adoption is effectively `κ (φ_g − a_g)⁺`. The
reason is the calibration: initially labour costs about four times as much per effective unit
as AI capital in the automatable tasks, and with `ς = 0.3` a log cost ratio of `ln 4 ≈ 1.4` is
4.6 widths into the switch (`π ≈ 0.99`); the AI tax and the rising interest rate move the
ratio by far less than that. An AI tax therefore reduces AI *investment* (K1) but in these
scenarios not *automation*. Only in `full-automation`, where the interest rate climbs above
60%, does `π_g` fall to about 0.41 (mid-2040s) — by then over 90% of tasks are already
automated. Making the switch bind needs a calibration of `ς` and of the initial cost ratio,
e.g. from the share of technically automatable tasks that are not automated.

## 4. Production

**P1 — Output**

    Y = Z · K^β · X^{1−β}

**P2 — Task aggregate.** With `S_i` the share of tasks factor `i` performs and `x_i` its
effective input, and `ρ = (σ − 1)/σ`,

    X = ( Σ_i S_i^{1/σ} x_i^{ρ} )^{1/ρ}     (σ ≠ 1),        X = Π_i (x_i / S_i)^{S_i}     (σ = 1).

This is the reduced form of the Acemoglu–Restrepo task aggregate `ln X = ∫ ln y(i) di` (σ = 1)
or `X = (∫ y(i)^ρ di)^{1/ρ}` when all tasks performed by one factor have equal productivity:
each factor is spread evenly over its tasks. (`taskAggregate`)

**P3 — Task shares.** The factors are AI capital, with `S_C = Σ_g a_g m_g`, and the labour of
each group, with `S_g = (1 − a_g) m_g`, where `m_g` is the share of all tasks that belong to
group `g`'s domain (`Σ_g m_g = 1`, so `Σ_i S_i = 1`).

**P4 — Effective inputs.** `x_C = C`, `x_g = h · A_g · E_g`.

**P5 — Marginal products.** `∂X/∂x_i = (S_i X / x_i)^{1/σ}` (Euler: `Σ_i x_i ∂X/∂x_i = X`), so

    MPK   = β Y / K,
    MPC   = (1 − β) (Y / X) · (S_C X / C)^{1/σ},
    MPL_g = (1 − β) (Y / X) · (S_g X / x_g)^{1/σ} · h A_g        (per worker).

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

    E_g' = E_g + H_g − S_g − D_g.

**L5′ — Matching flows.** Hires `H_g` and separations `S_g` over a step are computed from the
exact solution of `dU/dt = s E − f U` with `E + U` fixed, i.e. `H = f ∫U dt`, `S = s ∫E dt`. The
flow steady state `u* = s / (s + f)` is therefore exact for any step length.
(`matchingFlows`)

**L6 — Job-ready unemployment.**

    U_g' = U_g − H_g + S_g + B_g + R_g + Σ_{g'} (Q_{g'→g} − Q_{g→g'}).

`B_g` are labour-force entrants (population growth, distributed by `laborForceShare`), `R_g`
workers who finished retraining and `Q` reallocation flows (L8).

**L7 — Structural unemployment (displacement and retraining).** Workers in newly automated
tasks lose their jobs and enter a mismatch pool `M_g`, where they cannot search until they have
retrained:

    D_g = χ · [κ π_g (φ_g − a_g)⁺ dt / (1 − a_g)] · E_g,
    R_g = (1 − exp(−ρ_M β_R dt)) · M_g,
    M_g' = M_g + D_g − R_g.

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
| A3 | taxes `T = τ_L W + τ_K (Y_K − Dep) + τ_C (1 − τ_K)(MPC·C − Dep_C)`, wage bill `W`, depreciation `Dep = δ_K K + Dep_C`, `Dep_C = (δ_C + g_p) p_C C` |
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
* `labour_force_step`: `E' + U' + M' = E + U + M + B + Q_in − Q_out`;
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

Defaults are those of `scenarios/baseline.json`. "Source" gives the evidence the value is
anchored on; most values are rounded points inside published ranges, to be replaced by the
calibration. Survey section numbers refer to [`survey.md`](survey.md).

### Technology

| Symbol | JSON key | Unit | Default | Source / reasoning |
|---|---|---|---|---|
| `β` | `production.capitalElasticity` | – | 0.30 | Capital share of roughly 1/3 in national accounts (PWT `labsh` ≈ 0.6); `β` is the part of it not tied to automatable tasks. |
| `σ` | `production.taskElasticity` | – | 0.7 | Aggregate capital–labour elasticity estimates range from about 0.4–0.6 (Chirinko 2008) and 0.5–0.7 (Oberfield & Raval 2021) to ≈ 1.25 (Karabarbounis & Neiman 2014). The survey's baseline (§10 there) is Karabarbounis & Neiman's 1.25; the model departs from it because here `σ` is the elasticity between *tasks* — between AI-performed and labour-performed tasks and between the two groups' tasks — not between capital and labour within a task, and a value at or above 1 lets abundant AI capital replace labour without bound and makes output in the fast-AI scenario explode (see §10, sensitivity); 0.7 is at the upper end of the estimates below 1. The key uncertainty of the model (§10). |
| `g_Z` | `production.tfpGrowth` | 1/yr | 0.003 | Together with `g_A` gives ≈ 1.4% per-capita growth without AI, close to post-2000 advanced-economy trend growth. |
| `Ω` | `production.wealthToOutput` | yr | 3.0 | Capital–output ratios of about 3 in PWT (`rnna/rgdpna`); Piketty & Zucman (2014) report private wealth–income ratios of 4–6 including land and housing. |
| `δ_K` | `capital.depreciation` | 1/yr | 0.05 | PWT 10.01 `delta` ≈ 3.6–4.5% in the 2010s for large advanced economies; rounded up for the equipment-heavy mix. |
| `δ_C` | `aiCapital.depreciation` | 1/yr | 0.15 | Between machinery and robots (≈ 10%) and computers, which lose about half of their remaining value per year (Doms, Dunn, Oliner & Sichel 2004). |
| `g_p` | `aiCapital.priceDecline` | 1/yr | 0.02 | Effective price of the whole automation-capital bundle. GPU price-performance alone doubles every ≈ 2.5 years (Hobbhahn & Besiroglu 2022), but compute is a small part of the bundle. |
| `t_mid` | `capability.midpointYear` | yr | 2040 | Scenario choice. |
| `k` | `capability.steepness` | 1/yr | 0.2 | Scenario choice: capability goes from 12% to 88% of its ceiling in ≈ 20 years. |
| `κ` | `adoption.speed` | 1/yr | 0.15 | Mean lag ≈ 7 years once profitable; Comin & Hobijn (2010) find average lags of about 45 years after invention historically, shorter for newer technologies. |
| `ς` | `adoption.costSensitivity` | – | 0.3 | Width of the profitability switch in log cost ratio; no direct estimate. |
| `α_g` | `groups[].aiAugmentation` | – | 0.10 / 0.15 | Productivity gain at full capability; Brynjolfsson, Li & Raymond (2025): ≈ +15% (customer support, +30% for less-experienced agents); Noy & Zhang (2023): 40% less time on writing tasks. |

### Skill groups

Two groups: *routine* (roughly: workers without a college degree, routine-task-intensive
occupations) and *non-routine* (college-educated, abstract tasks); cf. Autor, Levy & Murnane
(2003), Acemoglu & Autor (2011).

| Symbol | JSON key | Unit | Routine | Non-routine | Source / reasoning |
|---|---|---|---|---|---|
| `L_g/L` | `laborForceShare` | – | 0.55 | 0.45 | Roughly the share of the US labour force without / with a bachelor's degree. |
| `m_g` | `taskShare` | – | 0.48 | 0.52 | Set so that the initial wage premium is ≈ 1.7, of the order of the US college wage premium (Acemoglu & Autor 2011). |
| `A_g` | `productivity` | – | 1.0 | 1.0 | Normalisation (with `σ < 1`, `A_g` and `m_g` are not separately identified from wages alone). |
| `g_A,g` | `productivityGrowth` | 1/yr | 0.01 | 0.01 | Trend labour-augmenting growth. |
| `s_g` | `separationRate` | 1/yr | 0.35 | 0.20 | Below the US monthly separation probability of ≈ 3.4% (≈ 0.41/yr; Shimer 2005) and above continental-European rates of 0.7–2%/month (Hobijn & Şahin 2009), like `f₀`; ranked as in the data, where less-educated workers separate more often. Group-specific rates are a calibration target. |
| `a_g(0)` | `initialAutomation` | – | 0.15 | 0.05 | Share of tasks already done by software/robots; chosen so that AI-capital income is ≈ 4% of output initially (order of ICT capital income shares). |
| `φ̄_g` | `maxAutomation` | – | 0.45 | 0.40 | Eloundou et al. (2024): 47–56% of all tasks in the US could be done much faster with LLMs plus complementary software — exposure, which overstates full automation. |
| `ν_g` | `newTaskRate` | 1/yr | 0.004 | 0.006 | Acemoglu & Restrepo (2019): reinstatement raised labour's task content by ≈ 0.47%/yr in 1947–87 and ≈ 0.35%/yr in 1987–2017, against displacement of ≈ 0.48 and 0.70%/yr. Autor et al. (2024): most current employment is in job types that did not exist in 1940. |
| `ω_g` | `relativeWealth` | – | 0.4 | 1.0 | Wealth per person relative to the average; with owners at 33 the bottom 99% hold ≈ 2/3 of wealth. |

### Labour market

| Symbol | JSON key | Unit | Default | Source / reasoning |
|---|---|---|---|---|
| `ξ` | `labourMarket.matchingElasticity` | – | 0.5 | Petrongolo & Pissarides (2001): 0.5–0.7. |
| `η` | `labourMarket.bargainingPower` | – | 0.5 | `η = ξ` (Hosios 1990 condition). |
| `f₀ = μ` | `labourMarket.jobFindingRate` | 1/yr | 4.0 | Monthly job-finding probabilities of ≈ 0.45 in the US (Shimer 2005) but well below 0.1 in Germany, France or Italy (Hobijn & Şahin 2009); 4/yr (≈ 0.28 monthly) is in between. Initial unemployment 8% (routine) and 4.8% (non-routine). |
| `r̄` | `labourMarket.discountRate` | 1/yr | 0.04 | |
| `ℓ` | `labourMarket.homeProduction` | – | 0.15 | With `b = 0.4`, `z ≈ 0.55` of the wage: between Shimer (2005, 0.4 of productivity) and Hagedorn & Manovskii (2008, 0.955). |
| `χ` | `labourMarket.displacementIntensity` | – | 0.5 | Half of the workers in newly automated tasks lose their job; the rest are redeployed. No direct estimate. |
| `ρ_M` | `labourMarket.retrainingRate` | 1/yr | 0.5 | Mean two years to retrain and search again. Displaced workers lose 1.4 (good times) to 2.8 (recessions) years of earnings in present value (Davis & von Wachter 2011), far more than a standard matching model generates. |
| `ρ` | `labourMarket.reallocationRate` | 1/yr | 0.2 | Per unit of relative wage gap. |

### Households, government, policy

| Symbol | JSON key | Unit | Default | Source / reasoning |
|---|---|---|---|---|
| `s̄` | `savings.rate` | – | 0.25 | Gross investment ≈ 20% of GDP. |
| `ε_s` | `savings.returnSensitivity` | – | 0.5 | Reduced form; no single estimate. |
| `s_max` | `savings.maxRate` | – | 0.4 | |
| `n` | `population.growth` | 1/yr | 0.003 | |
| `o` | `population.ownerShare` | – | 0.01 | Top 1%. |
| `ω_o` | `population.ownerRelativeWealth` | – | 33 | Top-1% wealth share ≈ 1/3 (Saez & Zucman 2016 report ≈ 42% for the US in 2012). |
| `τ_L` | `fiscal.laborTax` | – | 0.30 | Average effective labour tax rates in OECD countries. |
| `τ_K` | `fiscal.capitalTax` | – | 0.25 | |
| `γ_G` | `fiscal.govConsumptionShare` | – | 0.20 | |
| `b` | `fiscal.unemploymentReplacement` | – | 0.40 | OECD net replacement rates for the initial phase of unemployment vary widely around this value. |
| `t_P`, `T_P` | `policy.startYear`, `policy.phaseInYears` | yr | 2027, 5 | |
| `τ_C` | `policy.aiTax` | – | 0 | Policy lever: tax on net AI-capital income after the capital income tax (A3). |
| `u_B` | `policy.ubiShare` | – | 0 | Policy lever. |
| `β_R` | `policy.retrainingBoost` | – | 1 | Policy lever: multiplier on `ρ_M` and `ρ`. Card, Kluve & Weber (2018) find training programmes' effects small in the short run and larger after 2–3 years. |
| `c_R` | `policy.retrainingCost` | mean wages | 0.5 | |
| `Δh` | `policy.hoursReduction` | – | 0 | Policy lever. |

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

**Technology scenarios.** In the baseline the automated share of routine tasks rises from 15%
to about 43% by 2075, the labour share falls from 64% to 54% and unemployment rises by
about two points around 2050 before receding as displaced workers retrain; output per adult
grows about 3% a year (4.6-fold by 2075). Fast AI compresses this into the 2030s: unemployment
peaks near 16% in 2037 — more than half of it structural (displaced workers who have not yet
retrained) — the labour share falls to about 34% in the mid-2040s, and then *recovers*: with `σ < 1`, once AI
capital is abundant the remaining labour tasks become the scarce factor, and new tasks keep
diluting automation. Real wages fall behind output during the transition but are not lower in
absolute terms at any point, because augmentation and capital deepening raise the marginal
product of the remaining labour tasks. Slow adoption spreads the same frontier over decades:
unemployment barely moves, and income gains are smaller. Strong new-task creation keeps the
labour share higher, but in this model it slightly lowers output: new tasks are only modelled
as labour-intensive, not as more productive (see limitations).

**Growth and the interest rate.** The fast-AI numbers above come with growth far outside
historical experience: output per adult is about **38 times** its 2025 level by 2075 (about
7.6% a year). The net return on capital `r = MPK − δ_K` rises from 5.6% in 2025 to a peak of
about **39%** in 2044 and is still 19% in 2075 (baseline: 5.7% → 15% around 2062). Both are
mechanical consequences of the model's structure: cheap AI capital makes the automated tasks
nearly free, the remaining labour tasks and traditional capital become scarce (`σ < 1`), and
saving cannot rise above `s_max = 0.4` to arbitrage the return away (K1, A6′). The peak
interest rate is about 30% with `σ = 0.5`, 50% with `σ = 0.9`, and 181% at the end of the
`full-automation` run, where output per adult grows by seven orders of magnitude. These paths
are not forecasts; they show that the scenario's assumptions on AI prices and capability imply
returns that a model with forward-looking saving, adjustment costs or a finite supply of
complementary inputs (energy, land, data) would cap. Read the labour-share and unemployment
results with this in mind.

![Policy: unemployment](figures/policy-unemployment.svg)

![Policy: Gini](figures/policy-gini.svg)

**Policy variants (fast AI).** Retraining (three times faster) cuts the unemployment peak
from about 16% to about 11.5% at a small fiscal cost, without changing the long-run outcome.
An AI tax of 30% that funds a UBI of 10% of output per adult lowers the Gini of disposable
income across household types by about 0.06 at the peak (0.34 → 0.28) and by about 0.05 in
2075, at a cost of up to about 3.5% of output around 2050 and 1% by 2075. The cost comes from
lower AI *investment* (the AI capital stock is about 15% smaller), not from slower automation:
adoption is bound by the frontier (T4), `π_g` stays above 0.98 with the tax, and the automated
shares are the same with and without it (0.73 / 0.68 in 2075). Shorter hours lower output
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

**Sensitivity.** The elasticity `σ` dominates the growth results. With the default
`σ = 0.7` output per adult in the fast-AI scenario grows about 38-fold in 50 years; with
`σ = 0.9` it grows about 200-fold (close to an "AI growth
explosion" in the sense of Aghion, Jones & Jones 2019 and Nordhaus 2021), and the labour share
recovers only to about 32%; with `σ = 0.5` it grows about sixteen-fold and the labour share
returns to about 61%, close to its initial level. These numbers show what drives the model, not what
the model predicts; pinning down `σ` for AI-relevant tasks is a priority for the calibration.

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

All values are provisional. The demand elasticity is not a parameter: it follows from the
economy by (V6), which forces `ε > 1`. In the scenarios it lies between 1.17 (baseline economy,
2025–26) and 2, at or above the upper end of the 0.5–1.5 that the survey suggests for lack of any
credible estimate (§10.2); a lower elasticity would mean higher Cournot markups, up to the cap
of the Lerner index at 0.9. Fixed costs are a constant share of output (`F = N_M f_M Y`): they
are 0.15% of output in every year in the central case and so become negligible relative to the surplus
where the economy grows explosively (full automation, where the present value of `S` is about
1.9·10⁷ in model units), whereas the frontier's actual training costs may grow faster or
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

**What the scenarios show** (present values over the horizon, discounted at 3%; all
parameters provisional; constant-elasticity demand unless stated — the first two points are
properties of its tail and change with linear demand, see the last point):

* **The AI value chain takes a small share in most configurations.** In the central case
  compute and energy, model providers and intermediaries together get about 8% of the
  surplus on the fast-AI economy and 16% under full automation; their share is highest early
  (about 16% of the annual surplus in the 2030s on the fast-AI economy, when compute is scarce) and falls as compute
  markups fade and open-weight models close the gap. Providers' fixed costs exceed their
  margins in the first years. With commoditised models providers' present value is slightly
  negative: their margins do not cover the fixed costs.
  AI use is 31–66% of the competitive level on the fast-AI economy, yet the deadweight loss
  is only 1–11% of the gain each year, because of the isoelastic tail.
* **Concentration moves rents between layers but, with isoelastic demand, cannot capture the
  bulk.** A concentrated
  provider market (`N_M = 1.5`, no open-weight competition) raises providers' share from 2% to
  10%; a monopoly provider on the full-automation economy reaches 24%, close to the
  monopoly bound. Stacking monopolies at every layer (`automation-concentrated-chain`) gives
  the chain 40% of a surplus that is less than a third as large as in the central case:
  triple marginalisation raises the delivered price twentyfold in 2025, falling to seven- to
  tenfold from the late 2030s, and cuts AI use to 1.4–1.8% of the competitive level, yet a
  third of the surplus remains, again because of the isoelastic tail.
* **Workers' share does not respond to the chain — by construction.** On the fast-AI economy
  workers get 49% of the surplus in every value-chain scenario, because the wage gain is taken
  from the competitive run of the economy and only scaled by `1 − DWL/ΔY*` (V8); even where
  AI use falls to a tenth of the competitive level (`platform-intermediaries`), wages are not
  recomputed. This is a consequence of the overlay not feeding back into the economy (see the
  limitations), not a finding about these scenarios: a coupled model, in which higher AI
  prices slow automation, could move workers' share either way. What the overlay does show is
  that the share follows the economy (section 10): low at first (the 2030s, while
  displacement dominates) and rising later, and zero under full automation.
* **Pass-through decides between consumers and owners.** What is left after workers and the
  chain goes to the adopting firms; with strong pass-through consumers get 43% (fast AI) or
  84% (full automation) of the surplus, with weak pass-through the owners of the adopting
  firms get 35% or 67%. Consumers are the largest group in the central full-automation case
  (58%) and from 2033 to 2048 in the central fast-AI case.
* **Linear demand raises the chain's share and lowers the deadweight loss at moderate
  markups, but makes concentration far more profitable and stacked monopolies ruinous.** At
  the same chain prices, linear demand cuts AI use less (to 75–96% of the competitive level in
  the central fast-AI case) and the deadweight loss is 0–5% of the gain. The chain's share
  rises from 8% to 12% (fast AI) and from 16% to 24% (full automation); a concentrated
  provider market gives providers 22% instead of 10%, and a monopoly provider under full
  automation 55% instead of 24%, so a single layer *can* capture most of the surplus. Stacked
  monopolies (`automation-concentrated-chain`) would price above the choke price
  `1 + 2/(ε − 1)` (3–6 here), so nothing would be sold and the whole gain would be lost;
  under linear demand such a chain would have to price lower, which this block does not
  model. Workers' share is unchanged (49%), for the reason above.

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

* Hosios, A. J. (1990). On the efficiency of matching and related models of search and
  unemployment. *Review of Economic Studies*, 57(2), 279–298. https://doi.org/10.2307/2297382
* Saez, E., & Zucman, G. (2016). Wealth inequality in the United States since 1913: Evidence
  from capitalized income tax data. *Quarterly Journal of Economics*, 131(2), 519–578.
  https://doi.org/10.1093/qje/qjw004
