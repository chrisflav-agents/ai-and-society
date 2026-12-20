# AI, labour markets, wages and prosperity: a literature and data survey

> **Status.** This survey supports the model specification and calibration in this repository. Every number here is an **input for a later calibration step. None of them is a final parameter value.** References were checked against Crossref, OpenAlex, doi.org, publisher and author pages, and full texts where we could get them (checked December 2026). Three tags appear in the text:
> - *[WP]*: the figure comes from a working-paper version. The published version may report it differently.
> - *[secondary]*: we confirmed the figure only through a secondary summary, not the primary text.
> - *[unverified]*: we could not confirm the detail. Treat it as a placeholder.

## 1. Introduction

Our model has six building blocks:

1. A continuum of tasks with an AI capability frontier that moves over time (Acemoglu–Restrepo).
2. A Cobb–Douglas aggregate of traditional capital and a CES task aggregate.
3. AI/automation capital that can take over tasks.
4. Two skill groups.
5. Diamond–Mortensen–Pissarides (DMP) search frictions for each skill group.
6. A government that taxes labour, capital and AI, and funds UBI, retraining and working-time reduction.

For each block, the literature has to tell us three things: the size of the elasticities, how fast technology arrives and spreads, and how costly and persistent the adjustment is for displaced workers. Sections 2–9 cover these by theme. Each section ends with "implications for our model". Section 10 collects parameter ranges, Section 11 lists data sources, and Section 12 discusses open questions.

## 2. The task-based framework

**Core theory.** Acemoglu & Autor (2011) set out the task framework. Workers of different skills have comparative advantage across a continuum of tasks, and technology can substitute for labour in some tasks. Acemoglu & Restrepo (2018, AER) add two forces:

- **automation**, which moves tasks from labour to capital;
- **new tasks**, in which labour has a comparative advantage.

In the static model with capital fixed, automation lowers employment and the labour share and can lower wages. New tasks do the opposite. In the dynamic version, research is directed and capital accumulates. If the long-run rental rate of capital is low enough relative to the wage, all tasks end up automated. Otherwise there is a stable balanced growth path on which automation and new-task creation proceed together. Inequality rises during transitions driven by either force.

**Displacement vs. reinstatement.** Acemoglu & Restrepo (2019, JEP) split the growth of the wage bill per capita into three effects: productivity, composition/substitution, and task content (displacement minus reinstatement). The figures below are reported in the JEP article (and in the NBER working paper w25684).

| Period | Wage bill per capita | Productivity effect | Displacement | Reinstatement |
|---|---|---|---|---|
| 1947–1987 | +2.5%/yr | +2.4%/yr | −0.48%/yr | +0.47%/yr |
| 1987–2017 | +1.33%/yr | +1.54%/yr | −0.70%/yr | +0.35%/yr |

In 1987–2017 the net change in task content was −0.35%/yr, about −10% cumulatively. In manufacturing, displacement reduced labour demand by about 1.1%/yr, or about 30% cumulatively.

**Robots.** Acemoglu & Restrepo (2020, JPE) study US commuting zones. One more robot per thousand workers reduces the employment-to-population ratio by **0.2 percentage points** and wages by **0.42%**.

**Wage structure.** Acemoglu & Restrepo (2022, Econometrica) find that **50–70%** of the change in the US wage structure over 1980–2016 is accounted for by relative wage declines of worker groups specialised in routine tasks in industries that automated rapidly. Their quantitative model also shows how large inequality changes can coexist with modest productivity gains.

**AI specifically.** Acemoglu (2025, *Economic Policy*; NBER w32487, 2024) applies a Hulten-style aggregation. The aggregate gain is approximately the share of tasks affected times the average cost saving in those tasks.

- About **20%** of US labour tasks are exposed to AI.
- About **23%** of exposed tasks can be automated profitably within 10 years, so roughly **4.6%** of all tasks are affected.
- TFP gains are therefore **no more than 0.66% over 10 years**, about 0.06%/yr. Allowing for "hard-to-learn" tasks lowers this below **0.53%**.
- In the working-paper version, GDP gains are **0.93–1.16%** over 10 years, or about 1.4–1.56% with an investment response *[WP]*.

Acemoglu also argues that AI which raises low-skill productivity in existing tasks can still increase inequality.

**Implications for our model**
- The task-frontier block has two drivers: an automation rate (frontier speed) and a new-task creation rate. Using AR (2019) for 1987–2017, target gross displacement ≈ 0.5–0.7%/yr and reinstatement ≈ 0.35–0.5%/yr of labour demand. This is historical automation, not AI, so treat it as the baseline before AI.
- The 50–70% share of wage-structure change gives a back-test target for the two-skill-group wage gap.
- Acemoglu's ~0.7% TFP over 10 years is a conservative lower anchor for an "AI as ordinary automation" scenario. Section 6 covers high scenarios.

## 3. Routine-biased change and polarisation; new work

**Routine tasks.** Autor, Levy & Murnane (2003) argue that computers substitute for routine cognitive and manual tasks and complement non-routine problem-solving and communication. Task shifts explain **60%** of the estimated relative demand shift towards college labour over 1970–1998.

**US polarisation.** Autor & Dorn (2013) link US employment and wage polarisation over 1980–2005 to the falling cost of automating routine tasks, combined with consumer preferences for services. Local labour markets specialised in routine tasks:
- adopted IT more;
- moved low-skill labour into service occupations;
- saw wage growth at both tails of the distribution.

**European polarisation.** Goos, Manning & Salomons (2014) document polarisation in 16 Western European countries over 1993–2010. Their model explains much of it through routine-biased technological change and offshoring, both within and between industries.

**New work.** Autor, Chin, Salomons & Seegmiller (2024, QJE) build eight decades of new job titles (1940–2018).
- Most current employment is in job specialties introduced after 1940.
- New work arises from innovations that *augment* occupations' outputs and from demand shocks. Automation innovations slow the arrival of new work.
- Since 1980, new work has shifted towards high-paid professional jobs and, secondarily, low-paid services.
- The demand-eroding effect of automation innovations has grown over the past four decades. The demand-raising effect of augmentation innovations has not.

**Implications for our model**
- The two skill groups should be mapped to tasks with different routine and AI exposure. Use O*NET task content as in ALM (2003) and Autor & Dorn (2013).
- Reinstatement should be endogenous, or at least scenario-dependent, and skewed towards the high-skill group. Since 1980, new work has favoured professional occupations.
- Polarisation means the "middle" can lose even when both skill groups gain on average. Two groups cannot capture this; record it as a known limitation.

## 4. History: transition costs, lags and displaced workers

**Engels' pause.** Allen (2009) documents the British industrial revolution:
- From 1780 to 1840, output per worker rose **46%** while Feinstein's real wage rose only **12%**.
- From 1840 to 1900, output per worker rose 90% and real wages rose 123%.
- Labour's share fell from **50% (1801) to 45% (1841)**, and the profit rate roughly doubled.

Allen's calibrated model attributes the pause to technical change that raised the demand for capital. The pause ended once capital accumulation caught up.

Feinstein (1998) finds that the living standard of the average working-class family rose by **less than 15%** between the 1780s and 1850s. Clark (2005) builds building-worker wages for 1209–2004. He finds real wages were trendless before 1800 and dates the break from Malthusian stagnation to about 1640.

These sources disagree on exact timing and magnitude. Allen notes that Clark's index also shows a pause, but a weaker one. The stylised fact that survives is a **wage stagnation of roughly 40–60 years** while productivity grew.

**Productivity lags.** David (1990, AER P&P) argues that factory electrification did not raise manufacturing productivity until the early 1920s, decades after the dynamo arrived. Brynjolfsson, Rock & Syverson (2021) formalise this as a "productivity J-curve": unmeasured intangible investment depresses measured TFP early and inflates it later. Adjusting for intangibles related to computer hardware and software puts US TFP **15.9% higher** than official measures by end-2017. Comin & Hobijn (2010) study 15 technologies in 166 countries over two centuries. On average, countries adopt technologies **45 years** after invention, with large variation, and newer technologies diffuse faster.

**Displacement shock benchmark.** Autor, Dorn & Hanson (2013) find that Chinese import competition over 1990–2007 raised unemployment, lowered participation and wages, and raised transfer receipt in exposed local labour markets. It explains about **one quarter** of the contemporaneous decline in US manufacturing employment.

**Displaced workers.**
- Jacobson, LaLonde & Sullivan (1993) find that high-tenure workers separated from distressed Pennsylvania firms (1980–86) have long-term earnings losses averaging **25% per year**. These persist at least five years and begin before separation.
- Davis & von Wachter (2011) use Social Security records for 1974–2008. Men displaced in mass layoffs lose a present value of **1.4 years** of pre-displacement earnings when unemployment is below 6%, and **2.8 years** when it exceeds 8% (20-year horizon, 5% discount rate). A standard Mortensen–Pissarides model with on-the-job search produces only **one quarter** of the observed losses.

**Implications for our model**
- Calibrate the diffusion of AI capability into use with lags. Comin–Hobijn's 45-year average is an upper bound for old technologies. For AI, use scenario lags of several years to two decades.
- Add a J-curve: measured TFP lags while complementary intangibles build up.
- Back-test: the model should be able to produce an Engels-type pause of 40–60 years in which output per worker rises ~40–50% and real wages ~10%, given a fast automation frontier and slow capital accumulation.
- A DMP block with homogeneous workers will understate displacement costs by about 4×. The model needs an explicit human-capital loss on displacement or skill-group downgrading, with a target of ~15–25% persistent earnings loss.

## 5. Exposure to AI and early micro evidence

**Exposure measures.**
- Eloundou, Manning, Mishkin & Rock ("GPTs are GPTs"; arXiv 2303.10130, 2023; *Science* 2024):
  - about **80%** of US workers could have at least 10% of their tasks affected by LLMs;
  - about **19%** could have at least 50% affected;
  - about **15%** of all tasks could be done significantly faster at equal quality with LLMs alone;
  - this rises to **47–56%** when software built on LLMs is included.
- Felten, Raj & Seamans (2021) construct the AI Occupational Exposure (AIOE) index and its industry and county counterparts.
- Webb (2020 working paper) matches patent text to task descriptions. He finds AI, unlike software and robots, is directed at high-skill tasks, so high-wage occupations are more exposed.
- **Exposure is not displacement.** Every one of these measures captures technical feasibility, not adoption or a labour-demand effect.

**Productivity experiments.**
- Noy & Zhang (2023, *Science*) ran an experiment with 453 professionals. ChatGPT cut time taken by **40%** and raised quality by **18%**, and inequality between workers fell.
- Brynjolfsson, Li & Raymond (2025, QJE) study 5,172 customer-support agents.
  - Productivity (issues resolved per hour) rose **15%** on average; the NBER working paper reported 14% *[WP]*.
  - Less-skilled and less-experienced workers gained about **30%** in the published version, and the lowest skill quintile gained **36%**. The working paper reported 34% for novice and low-skilled workers *[WP]*.
  - The most skilled agents saw little gain.

**Labour-market effects so far.**
- Humlum & Vestergaard link Danish adoption surveys to administrative records. The original title was "Large Language Models, Small Labor Market Effects" (2025); NBER w33777 was later retitled "Still Waters, Rapid Currents". They estimate precise null effects on earnings and recorded hours. The original 2025 paper rules out effects larger than **1%**; the later NBER version rules out effects larger than **2%** two years after ChatGPT's launch. Chatbot users report average time savings of about **3%** *[secondary]*. Tasks are being reorganised.
- Brynjolfsson, Chandar & Chen ("Canaries in the Coal Mine?", Stanford Digital Economy Lab) use ADP payroll data.
  - The August 2025 version reported a **13%** relative employment decline for 22–25-year-olds in the most AI-exposed occupations *[secondary]*.
  - The August 2026 version finds no economy-wide displacement. Employment of 22–25-year-olds in exposed occupations is **19%** below the path of less-exposed peers.
  - The gap works mainly through reduced hiring, and is concentrated where AI substitutes rather than complements.
  - The authors describe the evidence as descriptive, not causal. Some divergence predates generative AI, and the pattern weakens when controlling for education.

**Implications for our model**
- Set the share of tasks the AI frontier can reach in the near term at 15–20% of tasks under strict feasibility, and 47–56% with complementary software. Acemoglu's profitable-automation share (~4.6% in 10 years) is the low end.
- Micro productivity gains of 15–40% *within* treated tasks are an input to task-level productivity. They are not GDP effects.
- Early AI effects should load on young and entry-level workers and on hiring (the job-finding rate), not on separations. This supports modelling AI shocks through vacancy creation per skill group.

## 6. Growth with automation and AGI scenarios

**Origins and growth limits.**
- Zeira (1998) is the origin of task-based automation in growth theory. Innovations reduce labour requirements but raise capital requirements, and they are adopted only where productivity is high.
- Aghion, Jones & Jones (2019, NBER volume *The Economics of Artificial Intelligence*) model AI as continuing automation. With Baumol-type complementarity, growth is limited by "what is essential and yet hard to improve". Balanced growth with a stable capital share is possible even under ongoing automation. Their singularity scenarios need AI to automate idea production.
- Nordhaus (2021, AEJ: Macro) runs empirical tests for an approaching "economic singularity", including capital share and the share of information capital. He concludes the singularity is **not near**.
- Trammell & Korinek (NBER w31815, 2023; published *Annual Review of Economics* 2026) survey how AI could break stable growth and a stable labour share. Paths include:
  - higher capital–labour substitutability or task automation ("self-replicating" capital);
  - automation of knowledge production ("self-improving" capital).

**AGI scenarios.** Korinek & Suh (2024, NBER w32255) model tasks of bounded or unbounded complexity and an automation frontier that advances over time.
- Wages depend on a race between automation and capital accumulation.
- If full automation is reached, wages collapse.
- Wages can fall even earlier if automation outpaces capital accumulation.
- Fixed factors that cannot be reproduced make the fall worse.

**Safety and growth.** Jones (2024, AER: Insights) studies optimal AI use when growth benefits trade off against existential risk.

**Implications for our model**
- The AI frontier needs scenario paths:
  1. slow, Acemoglu-like;
  2. Korinek–Suh "baseline" (the frontier asymptotes below 1);
  3. "aggressive" (full automation within 20 years);
  4. "AGI in 5 years".
- Because traditional capital is Cobb–Douglas and enters alongside the task aggregate, the labour share under full automation depends on σ in the task CES (Section 8). Report σ sensitivity in every scenario.
- A fixed factor (land, energy, compute supply) is worth adding as an option, because it changes the wage path in Korinek–Suh.

## 7. Search and matching

**Theory.** Diamond (1982) shows that search equilibria with matching frictions can be multiple and inefficient. Mortensen & Pissarides (1994) add endogenous job destruction. Pissarides (2000) is the textbook treatment (*Equilibrium Unemployment Theory*, 2nd ed., MIT Press, ISBN 0-262-16187-7).

**Matching elasticity.** Petrongolo & Pissarides (2001) survey estimates. A constant-returns Cobb–Douglas matching function fits well, and the elasticity with respect to unemployment lies in the range **0.5–0.7**.

**Shimer (2005) calibration** (quarterly):

| Parameter | Value |
|---|---|
| Separation rate s | 0.10 (monthly data ≈ 0.034) |
| Monthly job-finding rate | 0.45 (≈ 1.35 quarterly) |
| Matching elasticity α | 0.72 |
| Bargaining power β | 0.72 (Hosios) |
| Value of non-work z | 0.4 (productivity = 1) |
| Discount rate r | 0.012 |
| Matching efficiency μ | 1.355 |
| Vacancy cost c | 0.213 |

With these values, the model produces less than 10% of observed v/u volatility. This is the Shimer puzzle.

**Hagedorn & Manovskii (2008)** (weekly; numbers from ECB WP 853, which matches the AER version per secondary sources):

| Parameter | Value |
|---|---|
| Job-finding rate f | 0.139/week |
| Separation rate s | 0.0081/week |
| Value of non-market activity z | 0.955 (net of taxes; implied "true" z = 0.677) |
| Bargaining power β | 0.052 |

These values target wage cyclicality and vacancy costs.

**Cross-country flows.** Hobijn & Şahin (2007 NY Fed SR 298; 2009 *Economics Letters*) estimate monthly job-finding and separation rates for 1968–2004.

| Country | Job-finding rate (monthly) | Separation rate (monthly) |
|---|---|---|
| US | ≈ 56% | 1.06% |
| UK | ≈ 11% | 1.53% |
| Germany | ≈ 7% | 1.06% |
| France | ≈ 7% | 1.14% |
| Italy | ≈ 2.6% | 0.69% |
| Spain | ≈ 4% | 2.03% |
| Sweden | ≈ 25% | — |

These separation rates come from tenure data and are lower than CPS-based rates. Job-finding rates differ across countries by a factor of 20 or more, while separation rates range only from 0.70% to 2.03%.

Elsby, Hobijn & Şahin (2013) split unemployment variation into inflow and outflow contributions. The split is about 15:85 in Anglo-Saxon economies and about 45:55 in continental Europe and the Nordics.

**Implications for our model**
- Use a matching elasticity of 0.5–0.72. Set bargaining power β equal to it (Hosios) as the baseline. Treat the HM-style low β / high z as an alternative calibration, since it makes unemployment much more sensitive to productivity and therefore to AI shocks.
- The choice of z is critical. UBI raises the flow value of non-work. With z near 0.955, even a small UBI has large employment effects. With z = 0.4 the effects are modest. Both calibrations must be reported.
- Calibrate country variants with Hobijn–Şahin flows. US: f ≈ 0.45–0.56/month, s ≈ 0.01–0.034/month. Continental Europe: f ≈ 0.03–0.07/month.

## 8. Elasticities, factor shares and compute prices

**Capital–labour substitution.**
- Karabarbounis & Neiman (2014) document a **~5 pp** decline in the global corporate labour share since the mid-1970s. Their preferred capital–labour elasticity is **σ ≈ 1.25**, identified from cross-country and cross-industry variation in investment-price declines. Falling investment prices explain about half of the decline.
- Oberfield & Raval (2021) aggregate plant-level behaviour and find an aggregate elasticity of **0.5–0.7** for US manufacturing.
- Chirinko (2008) reviews 75 years of estimates and concludes σ is about **0.40–0.60**.
- **This disagreement (σ above vs. below 1) is first-order for us.** With σ > 1, cheaper AI capital lowers the labour share. With σ < 1, it raises it.

**Skill substitution.** Katz & Murphy (1992) estimate an elasticity of substitution between college and high-school labour of about **1.4** *[secondary for the exact 1.41 value]*. Later estimates range up to about 1.6–2.9 with flexible trends (Acemoglu & Autor 2011).

**Concentration and markups.** Autor, Dorn, Katz, Patterson & Van Reenen (2020) attribute much of the US labour-share decline to reallocation towards "superstar" firms with high markups and low labour shares. Labour shares can therefore fall for reasons other than technology substitution.

**Wealth.** Piketty & Zucman (2014) find that wealth-income ratios in rich countries rose from **200–300% (1970) to 400–600% (2010)**, consistent with β = s/g.

**Factor shares and depreciation from Penn World Table 10.01** (our computation from `pwt1001.dta`; decade means):

| Country | Labour share 1970s | Labour share 2010s | Depreciation δ 2010s |
|---|---|---|---|
| US | 0.632 | 0.594 | 0.043 |
| Germany | 0.668 | 0.630 | 0.038 |
| France | 0.671 | 0.622 | 0.036 |
| Japan | 0.621 | 0.564 | 0.043 |
| UK | 0.551 | 0.591 | 0.038 |

In 2019, the cross-country median δ was 0.045. This gives a capital share of roughly 0.37–0.44 in rich economies.

**Depreciation of IT hardware.** Doms, Dunn, Oliner & Sichel (2004) find that personal computers lose about **half their remaining value per year**. This combines age-related depreciation with revaluation from falling quality-adjusted prices.

**Compute prices.** Hobbhahn & Besiroglu (Epoch AI, 2022) study 470 GPUs released 2006–2021. FLOP/s per dollar doubles every:
- **2.46 years** for all GPUs (95% CI 2.24–2.72), i.e. a price decline of about 25%/yr per FLOP/s;
- **2.07 years** for ML GPUs (CI 1.54–3.13);
- **2.95 years** for top GPUs.

**Implications for our model**
- Task-aggregate σ (labour vs. AI capital): baseline 1.25, sensitivity range 0.5–2. Our model nests Cobb–Douglas traditional capital, so the aggregate capital–labour elasticity it implies should be checked against the 0.4–1.25 range.
- Elasticity between the two skill groups: 1.4 (range 1.4–2.9).
- Depreciation: traditional capital δ ≈ 0.04–0.045/yr. AI capital δ ≈ 0.3–0.5/yr; the PC value-loss evidence suggests ~0.5 including obsolescence.
- AI capital price: −25%/yr baseline (from the 2.5-year doubling), with a range of −20% to −30%/yr. This is hardware price-performance only. Algorithmic efficiency gains would add to it but are not surveyed here.
- Use the PWT labour-share decline (−3 to −6 pp in the US, Germany, France and Japan since the 1970s) as a back-test. Part of it may reflect markups, which our model does not include.

## 9. Policy evidence

**Working-time reduction.**
- Crépon & Kramarz (2002): France's 1982 cut from 40 to 39 hours, with monthly earnings held constant, raised job-loss probabilities for affected workers by **2–4%**.
- Chemin & Wasmer (2009) use Alsace-Moselle's less stringent implementation of the 35-hour week. They find **no significant employment effect**.
- Hunt (1999) studies German industry-level cuts in standard hours (1984–94). Hourly wages rose enough to give "full wage compensation", and employment **may have fallen**.
- The evidence that mandated cuts create jobs is weak. When hourly wages adjust upward, it tends towards negative.

**Cash transfers and UBI.**
- **Finland, 2017–2018.** 2,000 randomly selected unemployed people aged 25–58 received €560/month net, unconditionally.
  - Year 1: no employment difference.
  - Year 2: the treatment group worked about **6 more days**, but this is confounded by the 2018 "activation model" reform.
  - Wellbeing and life satisfaction were higher.
  - Sources: University of Helsinki and STM summaries of the May 2020 final report *[secondary; final report edited by Kangas, Jauhiainen, Simanainen & Ylikännö — report series number unverified]*.
- **OpenResearch (Vivalt, Rhodes, Bartik, Broockman, Krause & Miller; QJE 2026, NBER w32719).** 1,000 low-income US participants received $1,000/month for three years; the control group got $50/month.
  - Labour-market participation fell **4.2 pp**.
  - Hours fell **1–2 hours/week**, and partners' hours fell by a similar amount.
  - Earned income excluding transfers fell about **$1,900/yr**.
  - The freed time went mostly to leisure, with no measurable improvement in job quality.

**Retraining and ALMPs.** Card, Kluve & Weber (2018) meta-analyse more than 200 evaluations.
- Effects are near zero in the short run and larger 2–3 years after the programme.
- Human-capital programmes have the most back-loaded gains.
- Effects are larger for women and the long-term unemployed, and in recessions.
- The working paper puts employment effects at about 1–3 pp in the short run, 3–5 pp in the medium run and 5–12 pp in the long run *[WP]*.

**Robot and automation taxes.**
- Guerreiro, Rebelo & Teles (2022) find it optimal to tax robots only while current routine workers, who cannot retrain, remain in the labour force. Optimal robot taxes go to zero once they retire. The first-decade rate is a few percent in working-paper versions (5.1% or 7%, depending on the version) *[WP]*.
- Costinot & Werning (2023) derive sufficient-statistic formulas. Distributional concerns justify non-zero robot taxes, but these can *fall* as automation deepens and inequality rises.

**Implications for our model**
- Working-time reduction: model it as a cut in hours with partial or full hourly-wage compensation. The baseline employment effect should be zero or slightly negative, not proportional work-sharing.
- UBI: an unconditional transfer raises z in the DMP block. Calibrate to a participation elasticity of about −4 pp and −1 to −2 hours/week for a transfer worth roughly 30–40% of recipients' prior income *[our approximation; check against the paper]*. Finland suggests near-zero effects for the unemployed when the transfer replaces benefits.
- Retraining: a skill-group transition rate with a lag of about 2–3 years before payoff. Its effect on the transition probability should be modest (a few pp).
- AI or robot tax: a transitional, declining tax is the theoretical benchmark. Model it as a time-varying tax on AI capital.

## 10. Calibration-relevant summary of parameter ranges

*Inputs only. The final values belong in the model specification and calibration documents.*

| Parameter | Baseline / range | Source(s) | Notes |
|---|---|---|---|
| Elasticity of substitution, labour vs. AI/automation capital in tasks | 1.25 (0.5–2) | Karabarbounis & Neiman 2014; Oberfield & Raval 2021; Chirinko 2008 | Sign of labour-share response flips at 1. The model uses 0.7 between tasks; see `model.md` §9 |
| Elasticity between skill groups | 1.4 (1.4–2.9) | Katz & Murphy 1992; Acemoglu & Autor 2011 | |
| Capital share (1 − labour share) | 0.37–0.44 (rich economies, 2010s) | PWT 10.01 `labsh` (own computation) | Labour share fell 3–6 pp since the 1970s (US, DEU, FRA, JPN) |
| Depreciation, traditional capital | 0.036–0.045/yr | PWT 10.01 `delta` | Median across all countries in 2019: 0.045 |
| Depreciation, AI/IT capital | ~0.3–0.5/yr | Doms, Dunn, Oliner & Sichel 2004 | ~0.5 including revaluation |
| Compute price decline | ~25%/yr (doubling 2.46 yr; ML GPUs 2.07 yr) | Hobbhahn & Besiroglu 2022 | Hardware only |
| Matching elasticity (w.r.t. unemployment) | 0.5–0.72 | Petrongolo & Pissarides 2001; Shimer 2005 | |
| Worker bargaining power | 0.72 (Hosios) or 0.052 (HM) | Shimer 2005; Hagedorn & Manovskii 2008 | |
| Value of non-work z (relative to productivity) | 0.4–0.955 | Shimer 2005; Hagedorn & Manovskii 2008 | UBI enters here |
| Separation rate | 0.034/month (US, CPS); 0.7–2.0%/month (OECD, tenure-based) | Shimer 2005; Hobijn & Şahin 2007/2009 | |
| Job-finding rate | 0.45/month (US, CPS); 0.03–0.25/month (Europe) | Shimer 2005; Hobijn & Şahin 2007/2009 | |
| Technology adoption lag | 45 yr mean historically; faster for newer technologies | Comin & Hobijn 2010; David 1990 | AI scenario lags: 3–20 yr *[our assumption]* |
| Mismeasured TFP from intangibles (J-curve) | +15.9% TFP level by 2017 | Brynjolfsson, Rock & Syverson 2021 | |
| AI task exposure | 80% of workers ≥10% of tasks; 19% ≥50%; 15% of tasks (LLM alone), 47–56% (with software) | Eloundou et al. 2023/2024 | Feasibility, not adoption |
| AI tasks profitably automatable within 10 yr | 4.6% (20% exposed × 23%) | Acemoglu 2025 | Low anchor |
| Within-task productivity gain | 14–15% average; 30–36% for low-skill; −40% time in writing | Brynjolfsson, Li & Raymond 2025; Noy & Zhang 2023 | |
| Displacement / reinstatement (US) | −0.48 / +0.47 %/yr (1947–87); −0.70 / +0.35 %/yr (1987–2017) | Acemoglu & Restrepo 2019 | |
| Robot exposure effect | −0.2 pp E/P and −0.42% wages per robot per 1,000 workers | Acemoglu & Restrepo 2020 | |
| Automation share of wage-structure change | 50–70% (1980–2016) | Acemoglu & Restrepo 2022 | |
| Displaced-worker earnings loss | 25%/yr persistent; PV 1.4–2.8 years of earnings | Jacobson, LaLonde & Sullivan 1993; Davis & von Wachter 2011 | |
| Wage stagnation during a technological transition | ~40–60 yr; output per worker +46% vs. real wage +12% (1780–1840) | Allen 2009; Feinstein 1998 | |
| AI TFP effect over 10 years (conservative) | ≤0.66% (≤0.53% with hard tasks) | Acemoglu 2025 | |
| UBI labour-supply response | −4.2 pp participation; −1 to −2 h/week | Vivalt et al. 2026 | US, $1,000/month |
| Working-time cut employment effect | 0 to −(2–4)% job-loss risk | Crépon & Kramarz 2002; Chemin & Wasmer 2009; Hunt 1999 | |
| ALMP / retraining effect | ~0 short run; +3–12 pp after 2–3 years | Card, Kluve & Weber 2018 *[WP magnitudes]* | |

## 11. Data sources

| Source | Series / code | Measures | Coverage | URL | Intended use |
|---|---|---|---|---|---|
| FRED (BLS CPS) | `UNRATE` | Civilian unemployment rate, monthly, SA | US 1948– | https://fred.stlouisfed.org/series/UNRATE | Steady-state u target, back-test |
| FRED (BLS Productivity & Costs) | `PRS85006173` | Nonfarm business sector labour share, index 2017=100, quarterly | US 1947– | https://fred.stlouisfed.org/series/PRS85006173 | Labour-share trend, back-test |
| FRED (PWT) | `LABSHPUSA156NRUG` | Share of labour compensation in GDP at current national prices, annual | US 1950–2023 (now sourced from PWT 11.0) | https://fred.stlouisfed.org/series/LABSHPUSA156NRUG | Labour-share level |
| FRED (BEA) | `GDPC1` | Real GDP, chained dollars, quarterly SAAR | US 1947– | https://fred.stlouisfed.org/series/GDPC1 | Output path |
| FRED (BEA) | `A939RX0Q048SBEA` | Real GDP per capita, chained 2017 dollars, quarterly | US 1947– | https://fred.stlouisfed.org/series/A939RX0Q048SBEA | Prosperity metric |
| FRED (BLS) | `CPIAUCSL` | CPI-U, all items, SA, monthly | US 1947– | https://fred.stlouisfed.org/series/CPIAUCSL | Deflator |
| BLS | CPS microdata/tables; JOLTS (hires, separations, openings); OEWS (occupational employment and wages) | Flows, vacancies, occupation wages | US | https://www.bls.gov/cps/ ; https://www.bls.gov/jlt/ ; https://www.bls.gov/oes/ | Job-finding/separation rates; v/u; occupational exposure weights |
| O*NET | O*NET 31.1 Database (current release as of Dec 2026) | Task statements, work activities, abilities by occupation | US SOC occupations | https://www.onetcenter.org/database.html | Task exposure mapping (ALM, Eloundou, Felten) |
| OECD | Annual Labour Force Statistics (ALFS); unemployment; Compendium of Productivity Indicators (labour income share) | Employment, unemployment, labour share | OECD countries | https://data-explorer.oecd.org/ ; Compendium: https://www.oecd.org/en/publications/oecd-compendium-of-productivity-indicators-2018_pdtvy-2018-en/full-report/component-26.html (one edition; check for latest) | Country variants |
| ILO ILOSTAT | SDG 10.4.1 "Labour income share as a percent of GDP" (ILOSDG database); ILO modelled estimates | Labour income share incl. self-employed | Global (ILO modelled estimates from 2004 *[secondary]*) | https://ilostat.ilo.org/topics/labour-income/ ; https://ilostat.ilo.org/databases/ilosdg/ | Labour-share cross-check. Indicator `LAP_2GDP_NOC_RT_A` (ILO modelled estimates, 2004–2026), verified when fetching the data; see `data/README.md` |
| Eurostat | `une_rt_a` (unemployment by sex and age, annual); `lfsa_ergan` (employment rates); other `lfsa_*` tables | EU-LFS labour-market aggregates | EU member states, recent years (historical `une_rt_a_h` covers 1992–2020) | https://ec.europa.eu/eurostat/databrowser/view/une_rt_a/default/table | EU calibration |
| Penn World Table 10.01 | `labsh`, `rgdpna`, `rnna` (capital stock), `rkna` (capital services), `hc`, `delta` | Factor shares, output, capital, human capital, depreciation | 183 countries, 1950–2019 | https://www.rug.nl/ggdc/productivity/pwt/ ; DOI **10.34894/QT5BCC** (10.01). Note: **10.15141/S5Q94M is PWT 10.0**. PWT 11.0 (Oct 2025, 1950–2023): DOI 10.34894/FABVLR | Capital share, δ, K/Y, back-tests |
| Bank of England | "A millennium of macroeconomic data" v3.1 (Excel) | UK GDP, wages, prices, labour share, 13th c.–2016 | UK | https://www.bankofengland.co.uk/statistics/research-datasets | Industrial-revolution back-test |
| Clark | "Nominal and Real Wages, England, 1209–1869"; national income, prices, wages, rents (Excel) | Long-run English wages and prices | England 1209–1869 (extended to 2004/2008 in papers) | https://faculty.econ.ucdavis.edu/faculty/gclark/data.html | Engels' pause back-test |
| Feinstein (1998) | Real-earnings index 1770–1870 (published tables) | Real earnings and cost of living | Britain | https://doi.org/10.1017/S0022050700021100 | Engels' pause back-test |
| Maddison Project Database 2023 | GDP per capita, population | Long-run output | World, 1 CE–2022 | https://www.rug.nl/ggdc/historicaldevelopment/maddison/releases/maddison-project-database-2023 ; DOI 10.34894/INZBF2 | Long-run prosperity context |
| Our World in Data | Graphers, e.g. `labor-share-of-gdp`, `gpu-price-performance` | Redistributed series | Various | https://ourworldindata.org/ | Convenience/visual cross-checks only; cite the original source |
| Epoch AI | GPU price-performance; ML hardware; Data on AI models | Compute price and quantity | 2006– | https://epoch.ai/data ; https://epoch.ai/blog/trends-in-gpu-price-performance | AI capital price path |

**Update (calibration).** The data were fetched for the calibration; `data/README.md` records the access route of each series, the verified codes (ILOSTAT `LAP_2GDP_NOC_RT_A`; Eurostat's euro area is now `EA21`) and the mapping of the FRED codes to the BLS and BEA originals. PWT 11.0 replaces 10.01 in the calibration.

**URL notes.** From our sandbox, the O*NET, PWT, Epoch and DataverseNL pages loaded directly, and the O*NET page lists release 31.1. FRED, BLS, ILOSTAT, Eurostat and the OECD Data Explorer were blocked or returned 403 to automated fetches; we confirmed their series titles through search-engine indexes instead. The BoE and Clark URLs were confirmed the same way. Re-check all URLs when downloading.

## 12. Open questions and uncertainty

1. **σ above or below one.** Karabarbounis–Neiman (~1.25) and the micro or long-run estimates (0.4–0.7) imply opposite labour-share responses to cheaper AI capital. No single estimate settles it, and AI capital may differ from historical capital. The model must present results across σ.
2. **Speed of the AI frontier.** Estimates range from ≤0.7% TFP over a decade (Acemoglu) to AGI-type scenarios (Korinek–Suh). This is a forecasting disagreement, not a measurement problem. Scenario analysis is the only honest approach.
3. **Reinstatement.** History (AR 2019; Autor et al. 2024) shows new tasks offsetting displacement for long periods, but with weakening reinstatement since 1980. Whether AI creates labour-intensive new tasks is unknown.
4. **Early evidence conflicts.** The Danish administrative data show precise nulls on earnings and hours, while the US payroll data show entry-level declines in exposed occupations. The two differ in country, outcome (hiring vs. earnings) and identification. Both are early.
5. **Value of non-work and the Shimer puzzle.** Policy results, especially UBI, depend strongly on z and β, and the literature has not converged on them.
6. **Displacement costs.** Standard DMP models understate them by roughly 4× (Davis–von Wachter). Our results on welfare and inequality depend on how we model the loss of human capital.
7. **Measurement.** The J-curve, mismeasured intangibles, and markups (Autor et al. 2020) mean measured TFP and labour shares are imperfect targets.
8. **Historical analogies.** Engels' pause magnitudes depend on which wage series is used (Allen/Feinstein vs. Clark). Comin–Hobijn lags are means over very heterogeneous technologies.
9. **Version drift.** Several key AI papers changed numbers between versions: BLR 14% → 15%; Canaries 13% → 19%; Humlum–Vestergaard were retitled; the Acemoglu GDP range may differ between the WP and the published paper. Always cite a specific version.

## References

- Acemoglu, D. (2025). The simple macroeconomics of AI. *Economic Policy* 40(121), 13–58. https://doi.org/10.1093/epolic/eiae042 (NBER WP 32487, 2024: https://doi.org/10.3386/w32487)
- Acemoglu, D., & Autor, D. (2011). Skills, tasks and technologies: Implications for employment and earnings. In *Handbook of Labor Economics* Vol. 4B, 1043–1171. https://doi.org/10.1016/S0169-7218(11)02410-5
- Acemoglu, D., & Restrepo, P. (2018). The race between man and machine: Implications of technology for growth, factor shares, and employment. *American Economic Review* 108(6), 1488–1542. https://doi.org/10.1257/aer.20160696
- Acemoglu, D., & Restrepo, P. (2019). Automation and new tasks: How technology displaces and reinstates labor. *Journal of Economic Perspectives* 33(2), 3–30. https://doi.org/10.1257/jep.33.2.3 (NBER WP 25684: https://doi.org/10.3386/w25684)
- Acemoglu, D., & Restrepo, P. (2020). Robots and jobs: Evidence from US labor markets. *Journal of Political Economy* 128(6), 2188–2244. https://doi.org/10.1086/705716
- Acemoglu, D., & Restrepo, P. (2022). Tasks, automation, and the rise in U.S. wage inequality. *Econometrica* 90(5), 1973–2016. https://doi.org/10.3982/ECTA19815
- Aghion, P., Jones, B. F., & Jones, C. I. (2019). Artificial intelligence and economic growth. In A. Agrawal, J. Gans & A. Goldfarb (eds.), *The Economics of Artificial Intelligence: An Agenda*, ch. 9 (from p. 237). University of Chicago Press. Book DOI https://doi.org/10.7208/chicago/9780226613475.001.0001; NBER WP 23928: https://doi.org/10.3386/w23928
- Allen, R. C. (2009). Engels' pause: Technical change, capital accumulation, and inequality in the British industrial revolution. *Explorations in Economic History* 46(4), 418–435. https://doi.org/10.1016/j.eeh.2009.04.004
- Autor, D., Chin, C., Salomons, A., & Seegmiller, B. (2024). New frontiers: The origins and content of new work, 1940–2018. *Quarterly Journal of Economics* 139(3), 1399–1465. https://doi.org/10.1093/qje/qjae008
- Autor, D. H., & Dorn, D. (2013). The growth of low-skill service jobs and the polarization of the US labor market. *American Economic Review* 103(5), 1553–1597. https://doi.org/10.1257/aer.103.5.1553
- Autor, D. H., Dorn, D., & Hanson, G. H. (2013). The China syndrome: Local labor market effects of import competition in the United States. *American Economic Review* 103(6), 2121–2168. https://doi.org/10.1257/aer.103.6.2121
- Autor, D., Dorn, D., Katz, L. F., Patterson, C., & Van Reenen, J. (2020). The fall of the labor share and the rise of superstar firms. *Quarterly Journal of Economics* 135(2), 645–709. https://doi.org/10.1093/qje/qjaa004
- Autor, D. H., Levy, F., & Murnane, R. J. (2003). The skill content of recent technological change: An empirical exploration. *Quarterly Journal of Economics* 118(4), 1279–1333. https://doi.org/10.1162/003355303322552801
- Bolt, J., & van Zanden, J. L. (2024/2025). Maddison-style estimates of the evolution of the world economy: A new 2023 update. *Journal of Economic Surveys*. https://doi.org/10.1111/joes.12618 (data: https://doi.org/10.34894/INZBF2)
- Brynjolfsson, E., Chandar, B., & Chen, R. (2025; rev. 2026). Canaries in the coal mine? Six facts about the recent employment effects of artificial intelligence. Stanford Digital Economy Lab working paper. https://digitaleconomy.stanford.edu/publication/canaries-in-the-coal-mine/
- Brynjolfsson, E., Li, D., & Raymond, L. (2025). Generative AI at work. *Quarterly Journal of Economics* 140(2), 889–942. https://doi.org/10.1093/qje/qjae044 (NBER WP 31161, 2023: https://doi.org/10.3386/w31161)
- Brynjolfsson, E., Rock, D., & Syverson, C. (2021). The productivity J-curve: How intangibles complement general purpose technologies. *American Economic Journal: Macroeconomics* 13(1), 333–372. https://doi.org/10.1257/mac.20180386
- Card, D., Kluve, J., & Weber, A. (2018). What works? A meta analysis of recent active labor market program evaluations. *Journal of the European Economic Association* 16(3), 894–931. https://doi.org/10.1093/jeea/jvx028
- Chemin, M., & Wasmer, E. (2009). Using Alsace-Moselle local laws to build a difference-in-differences estimation strategy of the employment effects of the 35-hour workweek regulation in France. *Journal of Labor Economics* 27(4), 487–524. https://doi.org/10.1086/605426
- Chirinko, R. S. (2008). σ: The long and short of it. *Journal of Macroeconomics* 30(2), 671–686. https://doi.org/10.1016/j.jmacro.2007.10.010
- Clark, G. (2005). The condition of the working class in England, 1209–2004. *Journal of Political Economy* 113(6), 1307–1340. https://doi.org/10.1086/498123
- Comin, D., & Hobijn, B. (2010). An exploration of technology diffusion. *American Economic Review* 100(5), 2031–2059. https://doi.org/10.1257/aer.100.5.2031
- Costinot, A., & Werning, I. (2023). Robots, trade, and Luddism: A sufficient statistic approach to optimal technology regulation. *Review of Economic Studies* 90(5), 2261–2291. https://doi.org/10.1093/restud/rdac076
- Crépon, B., & Kramarz, F. (2002). Employed 40 hours or not employed 39: Lessons from the 1982 mandatory reduction of the workweek. *Journal of Political Economy* 110(6), 1355–1389. https://doi.org/10.1086/342807
- David, P. A. (1990). The dynamo and the computer: An historical perspective on the modern productivity paradox. *American Economic Review* 80(2), 355–361. (No DOI; JSTOR.)
- Davis, S. J., & von Wachter, T. (2011). Recessions and the costs of job loss. *Brookings Papers on Economic Activity* 2011(2), 1–72. https://doi.org/10.1353/eca.2011.0016
- Diamond, P. A. (1982). Aggregate demand management in search equilibrium. *Journal of Political Economy* 90(5), 881–894. https://doi.org/10.1086/261099
- Doms, M., Dunn, W., Oliner, S., & Sichel, D. (2004). How fast do personal computers depreciate? Concepts and new estimates. *Tax Policy and the Economy* 18, 37–79. https://doi.org/10.1086/tpe.18.20061886
- Eloundou, T., Manning, S., Mishkin, P., & Rock, D. (2023). GPTs are GPTs: An early look at the labor market impact potential of large language models. arXiv:2303.10130. https://doi.org/10.48550/arXiv.2303.10130 — published as: (2024) GPTs are GPTs: Labor market impact potential of LLMs. *Science* 384(6702), 1306–1308. https://doi.org/10.1126/science.adj0998
- Elsby, M. W. L., Hobijn, B., & Şahin, A. (2013). Unemployment dynamics in the OECD. *Review of Economics and Statistics* 95(2), 530–548. https://doi.org/10.1162/REST_a_00277
- Feenstra, R. C., Inklaar, R., & Timmer, M. P. (2015). The next generation of the Penn World Table. *American Economic Review* 105(10), 3150–3182. https://doi.org/10.1257/aer.20130954 (PWT 10.01 data: https://doi.org/10.34894/QT5BCC; PWT 10.0: https://doi.org/10.15141/S5Q94M; PWT 11.0: https://doi.org/10.34894/FABVLR)
- Feinstein, C. H. (1998). Pessimism perpetuated: Real wages and the standard of living in Britain during and after the industrial revolution. *Journal of Economic History* 58(3), 625–658. https://doi.org/10.1017/S0022050700021100
- Felten, E., Raj, M., & Seamans, R. (2021). Occupational, industry, and geographic exposure to artificial intelligence: A novel dataset and its potential uses. *Strategic Management Journal* 42(12), 2195–2217. https://doi.org/10.1002/smj.3286
- Goos, M., Manning, A., & Salomons, A. (2014). Explaining job polarization: Routine-biased technological change and offshoring. *American Economic Review* 104(8), 2509–2526. https://doi.org/10.1257/aer.104.8.2509
- Guerreiro, J., Rebelo, S., & Teles, P. (2022). Should robots be taxed? *Review of Economic Studies* 89(1), 279–311. https://doi.org/10.1093/restud/rdab019
- Hagedorn, M., & Manovskii, I. (2008). The cyclical behavior of equilibrium unemployment and vacancies revisited. *American Economic Review* 98(4), 1692–1706. https://doi.org/10.1257/aer.98.4.1692 (ECB WP 853: https://www.ecb.europa.eu/pub/pdf/scpwps/ecbwp853.pdf)
- Hobbhahn, M., & Besiroglu, T. (2022). Trends in GPU price-performance. Epoch AI, 27 June 2022. https://epoch.ai/blog/trends-in-gpu-price-performance
- Hobijn, B., & Şahin, A. (2009). Job-finding and separation rates in the OECD. *Economics Letters* 104(3), 107–111. https://doi.org/10.1016/j.econlet.2009.04.013 (FRBNY Staff Report 298, 2007: https://www.newyorkfed.org/research/staff_reports/sr298.html)
- Humlum, A., & Vestergaard, E. (2025). Large language models, small labor market effects. NBER WP 33777 (later retitled "Still Waters, Rapid Currents: Early Labor Market Transformation under Generative AI"). https://doi.org/10.3386/w33777 ; SSRN https://doi.org/10.2139/ssrn.5219933
- Hunt, J. (1999). Has work-sharing worked in Germany? *Quarterly Journal of Economics* 114(1), 117–148. https://doi.org/10.1162/003355399555963
- Jacobson, L. S., LaLonde, R. J., & Sullivan, D. G. (1993). Earnings losses of displaced workers. *American Economic Review* 83(4), 685–709. (No DOI; Upjohn WP 92-11: https://doi.org/10.17848/wp92-11)
- Jones, C. I. (2024). The AI dilemma: Growth versus existential risk. *American Economic Review: Insights* 6(4), 575–590. https://doi.org/10.1257/aeri.20230570
- Kangas, O., Jauhiainen, S., Simanainen, M., & Ylikännö, M. (eds.) (2020). Final evaluation of the Finnish basic income experiment 2017–2018. Ministry of Social Affairs and Health, Helsinki. *[report series number unverified]* Summary: https://www.helsinki.fi/en/news/fair-society/basic-income-experiment-finland-yields-surprising-results
- Karabarbounis, L., & Neiman, B. (2014). The global decline of the labor share. *Quarterly Journal of Economics* 129(1), 61–103. https://doi.org/10.1093/qje/qjt032
- Katz, L. F., & Murphy, K. M. (1992). Changes in relative wages, 1963–1987: Supply and demand factors. *Quarterly Journal of Economics* 107(1), 35–78. https://doi.org/10.2307/2118323
- Korinek, A., & Suh, D. (2024). Scenarios for the transition to AGI. NBER WP 32255. https://doi.org/10.3386/w32255
- Mortensen, D. T., & Pissarides, C. A. (1994). Job creation and job destruction in the theory of unemployment. *Review of Economic Studies* 61(3), 397–415. https://doi.org/10.2307/2297896
- Nordhaus, W. D. (2021). Are we approaching an economic singularity? Information technology and the future of economic growth. *American Economic Journal: Macroeconomics* 13(1), 299–332. https://doi.org/10.1257/mac.20170105
- Noy, S., & Zhang, W. (2023). Experimental evidence on the productivity effects of generative artificial intelligence. *Science* 381(6654), 187–192. https://doi.org/10.1126/science.adh2586
- Oberfield, E., & Raval, D. (2021). Micro data and macro technology. *Econometrica* 89(2), 703–732. https://doi.org/10.3982/ECTA12807
- Petrongolo, B., & Pissarides, C. A. (2001). Looking into the black box: A survey of the matching function. *Journal of Economic Literature* 39(2), 390–431. https://doi.org/10.1257/jel.39.2.390
- Piketty, T., & Zucman, G. (2014). Capital is back: Wealth-income ratios in rich countries 1700–2010. *Quarterly Journal of Economics* 129(3), 1255–1310. https://doi.org/10.1093/qje/qju018
- Pissarides, C. A. (2000). *Equilibrium Unemployment Theory* (2nd ed.). MIT Press. ISBN 0-262-16187-7.
- Shimer, R. (2005). The cyclical behavior of equilibrium unemployment and vacancies. *American Economic Review* 95(1), 25–49. https://doi.org/10.1257/0002828053828572
- Trammell, P., & Korinek, A. (2026). Economic growth under transformative AI. *Annual Review of Economics* 18, 589–611. https://doi.org/10.1146/annurev-economics-051624-061002 (NBER WP 31815, 2023: https://doi.org/10.3386/w31815)
- Vivalt, E., Rhodes, E., Bartik, A. W., Broockman, D. E., Krause, P., & Miller, S. (2026). The employment effects of a guaranteed income: Experimental evidence from two U.S. states. *Quarterly Journal of Economics* 141(4), 2675–2734. https://doi.org/10.1093/qje/qjag042 (NBER WP 32719, 2024: https://doi.org/10.3386/w32719)
- Webb, M. (2020). The impact of artificial intelligence on the labor market. Working paper, Stanford University. https://doi.org/10.2139/ssrn.3482150
- Zeira, J. (1998). Workers, machines, and economic growth. *Quarterly Journal of Economics* 113(4), 1091–1117. https://doi.org/10.1162/003355398555847
