# Who captures the gains from AI: evidence on value capture along the AI value chain

> **Status.** This is a companion to [`survey.md`](survey.md). It collects evidence on how the surplus from AI is split between chip and energy suppliers, model providers, intermediaries, adopting firms, their workers and consumers. Every number is an **input for a later calibration step, not a final parameter value.** Figures are dated; this market changes by the quarter. We checked academic references against Crossref (and DataCite for arXiv), and checked company and press figures against SEC filings (EDGAR, including XBRL data), company releases or at least two independent reports (checked December 2026). Tags used in addition to those of `survey.md` (*[WP]*, *[secondary]*, *[unverified]*):
> - *[filing]*: from an SEC filing. Annual figures are audited; interim (quarterly, nine-month) figures are unaudited.
> - *[press]*: press report based on unnamed sources or leaked documents. Not audited and not confirmed by the company.
> - *[run-rate]*: an annualised snapshot (e.g. last 4 weeks × 13), not recognised revenue.
> - *[our calc.]*: our own arithmetic on the cited figures.
>
> *Disclosure:* this survey was drafted with the help of an Anthropic model. Anthropic is one of the firms discussed. We use its SEC prospectus figures in the same way as the other firms' filings.

## 1. Introduction and framing

### 1.1 The value chain

We split the AI economy into six layers. Each layer buys from the one above it and sells to the one below it.

| Layer | Examples | What it sells | Revenue observable? |
|---|---|---|---|
| 1. Energy and physical inputs | utilities, grid operators, gas turbine makers | electricity, capacity, sites | yes, but AI share not reported |
| 2. Chips and compute | Nvidia, TSMC, AMD, Broadcom; hyperscaler clouds (AWS, Azure, Google Cloud), "neoclouds" | accelerators, rented compute | yes (10-K) |
| 3. Model providers | OpenAI, Anthropic, Google DeepMind, Meta, xAI, Mistral, DeepSeek, Alibaba (Qwen) | API tokens, subscriptions | partly (Anthropic S-1; OpenAI press/leaks) |
| 4. Intermediaries | application companies (Cursor, Harvey, …), SaaS incumbents adding AI (Microsoft Copilot, Salesforce), consultancies and integrators (Accenture) | AI products and services built on models | partly |
| 5. Adopting firms | any firm that uses AI to cut costs or improve products in non-AI production | ordinary goods and services | AI share not separable |
| 6. Households | workers (wages), consumers (prices, free products), owners (profits) | — | via national accounts and surveys |

Layers 1–4 are the "AI sector". Their revenues are visible. Layer 5 is where most of the cost saving from AI should arise if AI is a general-purpose technology (Bresnahan & Trajtenberg 1995). Its gains are invisible in AI-sector accounts: they show up as profits of adopting firms, as wages, or as lower prices.

### 1.2 How to measure who captures what

Four concepts organise the evidence.

- **Markup and the Lerner index.** For a firm with price *P* and marginal cost *MC*, the Lerner index is *L = (P − MC)/P*. Gross margin (revenue minus cost of goods sold, over revenue) is an upper-bound proxy for *L*. It ignores R&D and other costs that are fixed per period but not per unit. Operating margin is a lower-bound proxy. For chips, the gap between the two is small (R&D is under 10% of Nvidia's revenue, §5). For model providers, R&D (training) is the main cost, so the two margins differ a lot (§2).
- **Pass-through.** When an adopting firm's unit cost falls by Δc, its price falls by ρ·Δc. ρ is the pass-through rate. Weyl & Fabinger (2013) show that, under imperfect competition, the split of a small cost change between consumers and producers depends on ρ and on the conduct of the industry. In their symmetric-oligopoly formulation, the ratio of the change in consumer surplus to the change in producer surplus is *I = ρ / (1 − (1 − θ)ρ)*, where θ indexes conduct (θ = 0 is perfect competition, θ = 1 is monopoly). Under monopoly with linear demand, ρ = 1/2 and consumers get one third of a cost saving. Under perfect competition with flat supply, ρ = 1 and consumers get all of it.
- **Schumpeterian profit vs. social return.** An innovator captures a profit stream until imitation or competition erodes it. Nordhaus (2004) estimates that US innovators in the non-farm business sector captured about **2.2%** of the social surplus from their innovations over 1948–2001. This comes from an estimated instantaneous appropriability of 7% and a 20%/yr depreciation of Schumpeterian profits. The abstract concludes that "only a miniscule fraction of the social returns from technological advances" went to producers. This is the benchmark the AI evidence should be read against.
- **Consumer surplus of new and free goods.** Many AI services are free or priced far below willingness to pay. Their value then shows up as consumer surplus, not in GDP. Choice experiments measure it (Brynjolfsson, Collis & Eggers 2019; §9).

### 1.3 A caution about the data

AI-sector revenues are well measured; the gains of adopters, workers and consumers are not. A naive comparison ("Nvidia earns $120 billion, consumers earn nothing visible") therefore biases conclusions towards the AI sector. Also, firms in layers 2–4 report revenue in different ways: GAAP revenue, gross vs. net of partner revenue shares, and run-rates. We say which one we use.

## 2. Model providers

### 2.1 Revenues

| Firm | Figure | Date | Source and status |
|---|---|---|---|
| Anthropic | Revenue $41m (2023), $386m (2024), $4,585m (2025) | FY | Prospectus (424B4, Nov 2026) *[filing, audited]* |
| Anthropic | Revenue $33,242m in Jan–Sep 2026 (vs. $2,545m in Jan–Sep 2025); $17.0bn in Q3 2026 | 9M 2026 | Prospectus *[filing, unaudited interim]* |
| Anthropic | Run-rate revenue ≈ $81bn | 31 Oct 2026 | Prospectus *[filing, run-rate]* (consumption fees of the last 28 days × 13 plus monthly subscriptions × 12) |
| Anthropic | Consumption-based (mostly API) revenue $26.3bn, subscriptions $6.9bn | 9M 2026 | Prospectus *[filing]*: 79% of revenue is usage-based *[our calc.]* |
| OpenAI | Revenue $3.7bn (2024), $13.07bn (2025) | FY | Audited statements obtained by Ed Zitron and confirmed by the *Financial Times*, June 2026 *[press]*; OpenAI did not comment |
| OpenAI | Annualised revenue ≈ $50bn, roughly flat since end-September and ~20% below its internal Q4 target | end-Nov 2026 | *Wall Street Journal*, 4 Dec 2026, reported by TechCrunch *[press, run-rate]* |
| Google | Google Cloud revenue $30.7bn in Q3 2026 (+103% y/y), segment operating income ≈ $11.1bn; first-party model APIs ≈ 32bn tokens/minute | Q3 2026 | Alphabet Q3 2026 results as reported by trade press *[secondary]* |

Two things stand out. First, provider revenue grew very fast: Anthropic's GAAP revenue rose roughly tenfold in a year, and OpenAI's run-rate roughly quadrupled from 2025 revenue. Second, by late 2026 the two US frontier labs together had run-rates of about $130bn/yr. That is about 0.4% of US GDP, which was roughly $30 trillion in 2025 *[our calc.]*.

Google and Meta do not report model revenue separately. Google monetises models through Cloud, Workspace and Search. Meta's open-weight Llama models earn no direct revenue; Meta captures their value inside its advertising business.

### 2.2 Costs and margins

**Anthropic (filing).** The prospectus does not report a GAAP gross margin. It reports one line, "Compute and infrastructure", that covers both training and serving.

| $m | 2024 | 2025 | 9M 2025 | 9M 2026 |
|---|---|---|---|---|
| Revenue | 386 | 4,585 | 2,545 | 33,242 |
| Compute and infrastructure | 2,522 | 7,326 | 4,381 | 18,808 |
| Personnel | 454 | 1,839 | 1,027 | 4,863 |
| Sales, marketing, partnerships | 43 | 568 | 322 | 5,529 |
| Other (incl. $1.5bn Bartz copyright settlement in 2025) | 347 | 2,912 | 2,039 | 5,302 |
| Operating loss | −2,980 | −8,060 | −5,224 | −1,260 |
| Compute as % of total operating expenses *[our calc.]* | 75% | 58% | 56% | 55% |
| Compute as % of revenue *[our calc.]* | 653% | 160% | 172% | 57% |

In Q3 2026 Anthropic reported an operating loss of $567m and an "Adjusted Operating Margin" (non-GAAP) of 15%, down from 19% in Q2 2026. It attributes the fall to $5.0bn of short-term compute that "costs significantly more than comparable compute procured under our multi-year commitments" *[filing, unaudited]*. Net losses are much larger ($42.0bn in 2025, $104.0bn in 9M 2026). They come mostly from fair-value changes on convertible notes and SAFEs, which are a consequence of the rising valuation, not operating costs. Compute purchase commitments total about **$900.9bn**, of which $451.6bn falls before end-2030 *[filing]*.

**OpenAI (leaked audited figures, press).** For 2025: revenue $13.07bn, cost of revenue about $7.5bn (2024: $2.65bn), R&D about $19.2bn, sales and marketing nearly $6bn, loss from operations $20.92bn (2024: $8.78bn). The net loss (about $38.5bn) includes a large non-cash charge linked to the restructuring *[press]*. Of the cost of revenue, about $6.0bn was charged by Microsoft *[press]*. Implied gross margin: about **43% in 2025 and 28% in 2024** *[our calc., press]*. The *WSJ* reported an adjusted operating loss of about $10.9bn on about $10bn of revenue in Q3 2026 *[press, secondary]*. It also reported compute commitments of about $750bn through the end of the decade *[press]*.

**Model-level estimate.** Sevilla, Petrovic & Ho (2026, Epoch AI) estimate the economics of the GPT-5 model bundle for August–December 2025. Revenue was about $6bn, inference compute about $4bn, and the gross margin about **30% (90% CI 25–45%)**. That compares with 60–80% for typical software firms. The operating margin before R&D was about −5% (90% CI −30% to +10%). They conclude that OpenAI spent more on R&D in the four months before GPT-5's launch than GPT-5 earned in gross profit during its four-month life as the lead model. Competition made frontier models "rapidly depreciating infrastructure". This is the central fact about provider economics. Serving a model is profitable at the margin. Recovering the fixed cost of training it before a better or cheaper model replaces it is not yet demonstrated.

**Synthesis for providers (late 2026).**
- Serving margins (revenue minus inference compute): roughly 30–45% at OpenAI (2025) *[press/estimate]*. Higher margins have been claimed for Anthropic in secondary write-ups of its prospectus, but we could not find a GAAP gross margin in the filing *[unverified]*.
- Margin after all compute, training included: Anthropic 43% in 9M 2026, negative in 2025 *[our calc., filing]*.
- Operating margin: about −4% (GAAP, Anthropic 9M 2026), +15–19% adjusted (Q2–Q3 2026); deeply negative at OpenAI in 2025 (−160%) *[our calc.]*.
- Compute is **55–60%** of a frontier lab's total operating costs once revenue is large (Anthropic 2025 and 9M 2026). Personnel is about 14%, sales and marketing 5–16%.

### 2.3 Concentration and market shares

Menlo Ventures publishes annual surveys of US enterprise spending. **Note: Menlo Ventures is an investor in Anthropic.** The figures are survey-based estimates, not audited.

| Enterprise LLM API spend share | 2023 | mid-2025 (usage share) | 2025 report | 2026 report (Nov 2026) |
|---|---|---|---|---|
| Anthropic | 12% | 32% | 40% | 55% |
| OpenAI | 50% | 25% | 27% | 31% |
| Google | — | 20% | 21% | 9% |
| Open-source / open-weight | — | (Llama 9%, DeepSeek 1%) | 6% | 4% of spend, 19% of usage |

Sources: Menlo Ventures (2025a, mid-year update; 2025b; 2026). The 2026 report (survey of about 400 US enterprise decision-makers, 8–26 Sep 2026) estimates:
- enterprise spending on *using* AI at $176.8bn, at an annualised rate: $99.5bn on infrastructure (including model APIs) and $77.3bn on applications;
- spending on *building* models at $102.5bn, so $1.70 of deployment revenue per $1 of development;
- frontier labs' share of deployment dollars at 69% (50% a year earlier);
- 55% of new AI spending came from new budgets, not from existing software or labour budgets.

Implied effective number of providers (1/HHI of enterprise API spend shares): about 2.4 in 2026 and about 3.5 in 2025 *[our calc.]*. Token-weighted measures are much less concentrated (§4). This is the expected pattern when cheap open-weight models carry much of the volume and frontier models carry most of the revenue.

Korinek & Vipra (2024) argue that large fixed training costs, economies of scope and data feedback create a tendency towards concentration. They also note that rapid imitation and open-weight releases push the other way. The 2025–26 data show both forces. Concentration of revenue is high, but the lead keeps changing: OpenAI went from 50% to 25–31% of enterprise spend, and Google rose and then fell.

## 3. Price declines

### 3.1 Price per token at constant capability

- **Epoch AI** (Cottier, Snodin, Owen & Adamczewski, March 2025). Across six benchmarks, the price of the cheapest model that reaches a given performance threshold fell by **9× to 900× per year**, depending on the threshold. Example: the price of GPT-4-level performance on PhD-level science questions (GPQA Diamond) fell about **40× per year**. The fastest declines are recent, and the authors warn they may not persist.
- **a16z "LLMflation"** (Appenzeller, November 2024). For a model of given (MMLU) capability, cost falls by about **10× per year**.
- **Stanford AI Index 2025** (Maslej et al.). The price of GPT-3.5-level performance (MMLU 64.8%) fell from $20 to $0.07 per million tokens between November 2022 and October 2024, a fall of more than 280×. Hardware costs fell about 30%/yr and energy efficiency improved about 40%/yr over the same period.
- **Within one provider.** Anthropic reports that Opus 5.5 cut customer cost per task by about 40% compared with Opus 5, and attributes this to the model's efficiency, not to a lower price. Lower prices and contractual discounts together lowered revenue by about $600m between Q2 and Q3 2026, against much larger usage growth *[filing]*.
- **Average paid price on OpenRouter.** The average price per million paid tokens fell 84%, from $0.88 to $0.14, between January and November 2026 (Walker 2026). The author says most of this is a mix effect: more cached input, more open-weight usage, and more input relative to output tokens. List-price cuts explain only a small part.

**Interpretation.** Constant-capability prices fall by roughly an order of magnitude per year. Prices at the frontier fall much more slowly, because each new frontier model sells at roughly the old frontier's price. For value capture, this means a provider earns a premium only while its model is at or near the frontier, and loses it within a year. Consumers and downstream firms inherit the rest.

### 3.2 Training cost

Cottier et al. (2024) estimate that the amortised hardware-and-energy cost of the most compute-intensive training runs has grown **2.4× per year since 2016 (90% CI 2.0–2.9×)**. In their breakdown, accelerator chips and staff are the largest items. Server components are 15–22%, cluster interconnect 9–13% and energy 2–6%. They projected that the largest runs would cost more than $1bn by 2027. At the firm level, research compute is much larger than the final training run (§2.2, §4.2).

## 4. Open-weight competition

### 4.1 The capability gap

- Epoch AI's 2024 open-models report (Cottier et al.) found that open models reached frontier capabilities with a lag of **about one year**, and about 15 months in training compute *[secondary]*.
- Emberson (2025, Epoch AI) uses the Epoch Capabilities Index (ECI) for January 2023 to October 2025. Frontier open-weight models lag the best closed models by **3.5 months on average (90% CI 1.1–5.3)**, with an average capability gap of 7 ECI points (90% CI 0–14). The gap sometimes closed completely.
- Later Epoch updates put the lag at **about 4 months** since January 2026, and at 6–7 months on cyber capabilities *[secondary]*.

So the quality premium of closed models is real but short-lived: a few months, not years. It is larger on harder and private benchmarks.

### 4.2 DeepSeek and the January 2025 market reaction

The DeepSeek-V3 technical report (DeepSeek-AI 2024) describes a 671B-parameter mixture-of-experts model (37B active) pre-trained on 14.8 trillion tokens. Training used 2.788 million H800 GPU-hours, which the report prices at $5.576m assuming $2 per GPU-hour. This covers the final run only. It excludes research, ablations, data and the cost of the cluster itself. Analysts (e.g. SemiAnalysis, reported by the FT) estimated DeepSeek's hardware spending at over $500m *[press]*. DeepSeek-R1 (DeepSeek-AI 2025) followed in January 2025 under an open licence.

On 27 January 2025 Nvidia's share price fell about **17%**, removing about **$589bn** of market value. This was the largest one-day loss of market value in US history (Bloomberg). The reaction did not last. Nvidia's revenue rose 65% in the following fiscal year (§5). The episode is still informative. Markets briefly priced the possibility that cheap imitation would erode both model-layer and chip-layer rents. What happened instead was that lower cost per unit of capability raised the quantity of compute demanded.

### 4.3 Usage share

- **OpenRouter, Nov 2024–Nov 2025** (Aubakirova et al. 2026, OpenRouter and a16z; about 100 trillion tokens). Open-weight models reached **about one third of tokens by late 2025**, settling at about 30%. Chinese open-weight models averaged 13.0% of weekly tokens (from 1.2% in late 2024 to nearly 30% in some weeks). The largest token volumes by model family were DeepSeek (14.4T), Qwen (5.6T), Llama (4.0T) and Mistral (2.9T). Programming rose from about 11% to over 50% of tokens. Anthropic held more than 60% of programming-related *spend* for most of the period. Caveat: OpenRouter is a router used by developers. It over-represents price-sensitive and non-US users (over half of usage is from outside the US) and misses self-hosted and direct-API traffic.
- **OpenRouter, 2026** (Walker 2026). Between January and November 2026, open-weight paid token volume grew 123× and closed-weight volume 15×; open-weight spend grew 26× and closed-weight spend more than 6×. Agent API keys sent 79% of tokens in November 2026.
- **Enterprise (Menlo Ventures 2026).** Open-source models were 19% of usage but 4% of spend.

**Implied price ratio.** If open-weight models carry 19% of tokens and 4% of spend, their average price per token is about **1/5.6** that of closed models *[our calc.]*. Open-weight models therefore capture volume, not revenue. Their main effect on value capture is to cap the price that closed providers can charge for below-frontier capability.

## 5. Compute and energy

### 5.1 Chips

**Nvidia** (10-K and 10-Q XBRL data, SEC; fiscal years end in late January):

| | FY2024 (to Jan 2024) | FY2025 (to Jan 2025) | FY2026 (to Jan 2026) | Q3 FY2027 (Aug–Oct 2026) |
|---|---|---|---|---|
| Revenue ($bn) | 60.9 | 130.5 | 215.9 | 115.8 |
| Data Center revenue ($bn) | — | 115.2 | ≈193.7 *[secondary]* | 107.6 (93% of total) |
| Gross margin | 72.7% | 75.0% | 71.1% | 74.8% |
| Operating margin | 54.1% | 62.4% | 60.4% | 66.9% |
| R&D / revenue | 14.2% | 9.9% | 8.6% | 6.4% |
| Net income ($bn) | 29.8 | 72.9 | 120.1 | 65.3 |

Margins are computed from XBRL Revenues, GrossProfit and OperatingIncomeLoss *[our calc., filing]*. Nvidia guided to about $130bn of revenue for Q4 FY2027.

A gross margin of 71–75% means that the price of Nvidia's product is **3.4–4.0×** its cost of goods sold. The Lerner index on a cost-of-goods basis is 0.71–0.75; on an operating basis it is 0.60–0.67. Nvidia is the most profitable layer of the chain by a wide margin. Its FY2026 operating income ($130bn) was several times the combined *revenue* of OpenAI and Anthropic in 2025 (about $17.7bn) *[our calc.]*.

**TSMC**, which manufactures nearly all leading accelerators, had a 2025 gross margin of 59.9% (56.1% in 2024) on revenue of $122.4bn. High-performance computing was 58% of revenue, but TSMC does not report AI accelerators separately (TSMC 4Q25 results).

### 5.2 Clouds and hyperscaler capital spending

Purchases of property and equipment (cash, excluding finance leases), from 10-K XBRL data:

| $bn | 2024 | 2025 | 2026 (guidance) |
|---|---|---|---|
| Alphabet | 52.5 | 91.4 | 195–205 |
| Amazon | 83.0 | 131.8 | ≈220 |
| Meta | 37.3 | 69.7 | 135–145 (incl. finance-lease principal) |
| Microsoft (FY to June) | 44.5 (FY24) | 64.6 (FY25) | 115.9 (FY26, actual) |
| **Total (approx.)** | ≈230 | ≈380 | ≈720–745 *[secondary]* |

The 2026 guidance comes from company calls as compiled by trade trackers *[secondary]*; definitions differ (cash capex vs. including leases). The calendar-year totals for Microsoft are approximated by averaging fiscal years *[our calc.]*. Alphabet signalled 2027 capex above $300bn *[secondary]*.

Hyperscalers capture value in two ways: as clouds renting compute (Google Cloud's segment operating margin was about 36% in Q3 2026 *[secondary, our calc.]*) and as model providers or equity holders in providers (Microsoft–OpenAI; Amazon and Google–Anthropic). Their own consolidated operating margins were stable over 2024–25: Alphabet 32%, Meta 41–42%, Microsoft 46–47%, Amazon 11% *[filing, our calc.]*. So far the capex boom has not raised or lowered their margins visibly. It has lowered free cash flow.

### 5.3 Electricity

- **IEA (2025)**: data centres used about **415 TWh** in 2024, about 1.5% of world electricity. In the Base Case this reaches about **945 TWh** by 2030, just under 3%. A later IEA update put 2025 at about 485 TWh *[secondary]*.
- **LBNL (Shehabi et al. 2024)**: US data centres used 176 TWh in 2023 (58 TWh in 2014), about 4.4% of US electricity *[secondary for the share]*. The projection for 2028 is **325–580 TWh**, or 6.7–12% of US consumption.
- **Power as a bottleneck.** In the PJM capacity market (13 US states), the auction price rose from $28.92/MW-day for 2024/25 to **$269.92** for 2025/26. It then cleared at the administrative cap of **$329.17** for 2026/27 and $333.44 for 2027/28. PJM attributes the load growth mainly to data centres (PJM 2025, 2026). The 2028/29 auction cleared at the cap and fell about 6.8 GW short of the reliability requirement *[secondary]*.

**Who gets the energy rent?** Energy is a small share of compute cost: 2–6% of the amortised cost of frontier training runs (Cottier et al. 2024). Combined with compute being 55–60% of provider costs, electricity is roughly **1–4% of a model provider's costs** *[our calc.]*. Utilities therefore capture little of AI's value per unit of compute, and regulated utilities earn regulated returns. The scarcity rent from power shows up elsewhere. It goes to owners of generation and of sites with grid connections, through capacity prices. Part of the bill is paid by other electricity consumers. It also shows up as the high price of short-term compute (§2.2).

## 6. Intermediaries

### 6.1 Application companies

Application companies resell model output. Their largest cost is usually API fees to providers. This gives them lower gross margins than classic SaaS, and makes them exposed when providers integrate downstream.

- **Cursor (Anysphere)**, the largest AI coding application. Annualised revenue was $2bn in February 2026 (Bloomberg) and about $4bn by around May–June 2026 *[press, run-rate]*. The Information reported a gross margin of **−23%** in the quarter ending January 2026, turning slightly positive by spring 2026. Use of its own models and cheaper routing drove the improvement *[press, paywalled; secondary]*. Its Composer 2 model is built on the open-weight Kimi K2.5 (Menlo Ventures 2026). Meanwhile Anthropic (Claude Code) and OpenAI (Codex) sell competing products directly. In June 2026 SpaceX (which had merged with xAI) agreed to acquire Anysphere for $60bn in stock *[press]*. The largest application company was absorbed by a firm that owns a model provider: vertical integration from the other direction.
- **Jasper**, an early AI writing tool built on OpenAI models. In 2023 it cut its internal valuation by about 20%, reportedly cut its revenue forecast by at least 30%, and laid off staff. Analysts attribute this to ChatGPT offering similar capability directly and more cheaply (The Information, reported by Maginative) *[press]*. This is the clearest early case of "wrapper risk": an application whose differentiation was access to a model lost it when the model provider sold to end users.
- **Market size.** Menlo Ventures (2026) puts US enterprise application spending at $77.3bn (run-rate). Coding ($34.0bn) and chat assistants ($25.0bn) make up 76%. Coding is 96% "AI-native" vendors. In IT, data science and HR, incumbents gained share.

### 6.2 SaaS incumbents and consultancies

- Menlo Ventures (2026) estimates that 22% of incremental AI spend came from existing software budgets. Of that, 13 points stayed with incumbents converting licences to AI products (e.g. Microsoft 365 Copilot), and 9 points ($12.6bn) moved to AI-native vendors. That is about a 2-point headwind to the growth of the $600bn+ application SaaS market.
- **Accenture**, fiscal year to 31 August 2025: generative-AI new bookings of **$5.9bn** (nearly double FY2024) and generative-AI revenue of **$2.7bn** (about triple), against total revenue of $69.7bn *[filing/company report]*. That puts generative AI at about 3.9% of revenue *[our calc.]*. Services firms earn on integration work. The amounts are an order of magnitude below chip revenue.

### 6.3 Assessment

Intermediaries capture value where they own a workflow, distribution or proprietary data, and lose it where they only resell model capability. The Cursor margins and the Jasper decline show the squeeze from both sides: providers charge for tokens upstream and compete for the customer downstream. Three things protect intermediaries: the falling price of below-frontier models (§3), open-weight substitutes (§4), and their own fine-tuned models.

## 7. Adopting firms and productivity

### 7.1 Adoption

- **US Census BTOS.** The share of firms using AI to produce goods or services rose from 3.7% to 5.4% between September 2023 and February 2024 (Bonney et al. 2024) *[WP]*. After the question was broadened in November 2025, about **17–20%** of firms reported AI use (December 2025–May 2026), and 37% of firms with at least 250 employees (US Census Bureau 2026). The two series are not comparable.
- **McKinsey "State of AI" 2025.** 88% of respondents' organisations use AI in at least one business function. 39% report any EBIT impact, mostly under 5% of EBIT. About 6% are "high performers" with at least 5% of EBIT from AI. The 2026 edition reports 37% with any EBIT impact. These are self-selected respondents at large firms.

Adoption is widespread in large firms, still a minority in the population of firms, and mostly not yet visible in profits.

### 7.2 Micro productivity

| Study | Setting | Effect |
|---|---|---|
| Brynjolfsson, Li & Raymond (2025, QJE) | 5,172 customer-support agents, staggered rollout | +15% issues resolved per hour on average; largest gains for less experienced workers |
| Noy & Zhang (2023, Science) | 453 professionals, writing tasks, RCT | −40% time, +18% quality |
| Dell'Acqua et al. (2026, Org. Sci.; WP 2023) | 758 BCG consultants, RCT | Inside the "frontier": +12.2% tasks completed, 25.1% faster, higher quality; outside it: 19 pp less likely to be correct |
| Peng et al. (2023) | developers, Copilot RCT | 55.8% faster on one coding task |
| Humlum & Vestergaard (2025) | Danish administrative data, 11 exposed occupations, 25,000 workers | average time savings 2.8% of work hours; precise null effects on earnings and hours (effects above 1% ruled out; above 2% in the NBER revision) |

See `survey.md` §5 for a fuller discussion. These are task-level gains. They are large where they apply. Firm-level and aggregate effects are smaller, because the share of tasks affected is small.

### 7.3 Macro estimates

- Acemoglu (2025): TFP gain **≤0.66% over 10 years** (≤0.53% allowing for hard tasks).
- Aghion & Bunel (2024): **0.8–1.3 pp per year** of extra productivity growth over the next decade. A task-based calculation gives a median of 0.68 pp per year (range 0.07–1.24) *[WP]*.
- Goldman Sachs (Briggs & Kodnani 2023): generative AI could raise global GDP by **7%** over ten years once adopted, and US labour-productivity growth by about 1.5 pp per year.

The range spans more than an order of magnitude. Because the size of the pie is this uncertain, the *shares* in §10 are more robust than the *levels*.

### 7.4 Who gets the gains inside adopting firms

- **Workers.** Humlum & Vestergaard (2025) find that only about **3–7%** of the productivity gains reached workers' earnings (stated in the working paper; its abstract says only "weak wage pass-through"). The working paper rules out effects on earnings or hours above 1%; the revised NBER version (w33777, retitled "Still Waters, Rapid Currents") rules out effects above 2%, two years after ChatGPT's launch. The adjustment happens through task reorganisation and occupational moves.
- **Benchmarks from other innovations.** Kline, Petkova, Williams & Zidar (2019) find that workers capture about **30 cents per dollar** of patent-induced surplus. Most of it goes to incumbent, senior and higher-paid workers. Card, Cardoso, Heining & Kline (2018) report rent-sharing elasticities of wages with respect to value added per worker of **0.05–0.15**.
- **Profits vs. prices.** No study yet measures how much of AI-driven cost savings adopting firms pass on to prices. §8 gives indirect evidence.

## 8. Pass-through of cost savings to prices

- **Theory.** Weyl & Fabinger (2013): with constant marginal cost, pass-through ρ depends on the curvature of demand. ρ < 1 with linear demand (½ for a monopolist), ρ > 1 with constant-elasticity demand under monopoly, and ρ = 1 under perfect competition with flat supply. The consumers' share of a cost saving is *ρ/(1 + ρ)* for monopoly. It rises towards 1 as competition increases (§1.2).
- **Empirics on cost shocks.** Ganapati, Shapiro & Walker (2020) find that **70%** of energy-driven changes in input costs in US manufacturing are passed to consumers in the short to medium run. The consumers' share of the burden is 25–75% smaller than models with complete pass-through and perfect competition imply. Cost decreases are generally thought to be passed through more slowly than cost increases, but we did not verify a specific estimate for this asymmetry.
- **Markups.** De Loecker, Eeckhout & Unger (2020) estimate that the aggregate US markup rose from 21% above marginal cost in 1980 to 61% (2016), and the average profit rate from 1% to 8%. The rise is concentrated in the upper tail. AI cost savings arrive in an economy with higher markups, and therefore probably lower pass-through, than the ICT wave of the 1990s.
- **The ICT precedent.** Over 1948–2001, falling prices passed most gains from technical change through to users and consumers (Nordhaus 2004). IT generated about three times its cost in consumer value (Brynjolfsson 1996; §9).

**Implication.** In competitive adopting sectors, most AI cost savings should eventually reach consumers as lower prices (ρ ≈ 0.7–1). In concentrated sectors, ρ ≈ 0.5 or below in the short run, and firms keep more. With rising markups, a sector-weighted pass-through of 0.5–0.9 is a reasonable range *[our assumption]*.

## 9. Historical analogues

### 9.1 Electricity

David (1990) shows that electrification raised manufacturing productivity only after factories were redesigned around unit drive, decades after the dynamo. The gains then went mainly to users of electricity: manufacturers and, through prices, consumers. Utilities became regulated natural monopolies under state commissions. Their returns were capped, although Stigler & Friedland (1962) found that early regulation had little measurable effect on electricity prices. Read across to AI: owning the scarce input (power then, compute now) gave steady but bounded returns. The large gains went to adopters who reorganised production, and arrived with a lag.

### 9.2 Computing

The price of computing per unit of performance fell by orders of magnitude. Official price indices understate the decline (Nordhaus 2007). Jorgenson & Stiroh (2000) attribute much of the late-1990s US growth acceleration to IT production and investment. Brynjolfsson (1996) estimates that in 1987 IT spending generated $50–70bn of net consumer value in the US, about three times its cost, and argues that because of competition firms may be unable to capture these gains. Some suppliers earned large rents (Intel in microprocessors, Microsoft in operating systems). Hardware assemblers faced competitive margins. Most of the surplus went to users. The structure is similar to today's: a near-monopoly component (Nvidia, like Intel then) earns high margins, while the layers around it compete.

### 9.3 Internet platforms

Digital platforms combine high margins (Alphabet 32%, Meta 41% operating margin in 2025 *[filing, our calc.]*) with large consumer surplus from free services. In choice experiments, the median user needed about **$48** to give up Facebook for one month (Brynjolfsson, Collis & Eggers 2019). For AI, Brynjolfsson, Collis, Eggers, Kazinnik & Nguyen (2026) find that mean willingness to accept for giving up generative-AI chatbots for a month rose from $98 (July 2025) to $124.50 (March 2026). The median rose from $3.40 to $11.40. With 98–115 million US adult users, aggregate US consumer surplus was **$116bn to $172bn per year**. That is several times US generative-AI revenue at the time *[WP]*. The mean is driven by a minority of heavy users, so the aggregate is sensitive to the upper tail.

### 9.4 Summary of analogues

| Episode | Who captured most | Key evidence |
|---|---|---|
| Innovation in general, 1948–2001 | consumers and users; innovators ~2% | Nordhaus 2004 |
| Electricity | users, with a long lag; utilities regulated | David 1990; Stigler & Friedland 1962 |
| Computing | users and consumers; rents to bottleneck components (CPU, OS) | Brynjolfsson 1996; Nordhaus 2007 |
| Internet platforms | consumers (free goods) *and* platforms (high margins, network effects) | Brynjolfsson, Collis & Eggers 2019 |

## 10. Synthesis

### 10.1 What the evidence says about shares (late 2026)

1. **Chips are capturing the largest *measured* share today.** Nvidia's operating income over the four quarters to October 2026 was about $239bn *[our calc. from quarterly XBRL: FY2026 total minus Q1–Q3 FY2026, plus Q1–Q3 FY2027]*, at a 60–67% operating margin. That exceeds the combined revenue of all model providers. TSMC and memory suppliers also earn high margins. These are scarcity rents during a build-out. Whether they last depends on competition from custom chips (TPU, Trainium) and on whether demand for compute keeps outrunning supply.
2. **Model providers have captured little so far, on a full-cost basis.** They had large operating losses through 2025. By mid-2026 Anthropic was near break-even (GAAP) and had positive adjusted margins; OpenAI was still losing heavily *[press]*. Their gross margin on serving (30–45%) is well below software norms. Constant-capability prices fall about 10× per year, and open-weight models trail by about 3–4 months. Together these put a ceiling on how long a capability premium lasts. Revenue is very concentrated (effective number of enterprise providers about 2.4 in 2026 and 3.5 in 2025), so a durable oligopoly margin is possible if the fixed cost of staying at the frontier keeps rising faster than entrants can fund. This is the key uncertainty for the model.
3. **Energy captures a small share per unit of compute** (about 1–4% of provider costs). It does capture growing scarcity rents through capacity prices, and part of the bill is paid by other electricity users.
4. **Intermediaries are squeezed.** Coding apps are a large market, but margins have been near zero or negative where costs are pass-through API fees. Vertical integration runs in both directions: providers sell apps, and a provider-owner bought the largest app. Consultancies earn integration revenue of a few percent of their business.
5. **Adopting firms and workers: the gains are not yet measurable in profits or wages.** Most firms report no or small EBIT effects. Worker pass-through in the only administrative-data study is a few percent of measured productivity gains. Patent-rent benchmarks suggest up to 30% in the long run.
6. **Consumers are probably the largest recipients**, through free or cheap services and, later, lower prices. The only direct estimate (US chatbot consumer surplus of $116–172bn/yr) is several times provider revenue *[WP]*. History (Nordhaus 2004; Brynjolfsson 1996) points the same way.

**Overall.** The evidence fits a pattern familiar from past general-purpose technologies. A bottleneck input earns large rents during the build-out. The innovating layer competes away much of its surplus through rapid imitation and price cuts. Most of the social return ends up with users and consumers. The main departures from history are (i) the concentration of frontier revenue in two or three firms with rapidly rising fixed costs, which could make the model layer more like a durable oligopoly than past software layers; and (ii) the possibility that, if AI substitutes for labour on a large scale, the consumer gain comes with a loss of labour income (see `survey.md`). Both are open questions. The data so far cover about three years.

### 10.2 Parameter ranges for a value-chain model

The value-chain block of the model ([`model.md`](model.md) §13) uses these ranges; its parameter table says which value it takes from which row.

*Inputs only. Confidence: H = several consistent primary sources; M = one primary source or several secondary; L = indirect, press-based or our assumption.*

| Parameter | Range (central) | Source(s) | Confidence |
|---|---|---|---|
| Chip markup: price / cost of goods sold (accelerators) | 3.4–4.0× (gross margin 71–75%) | Nvidia 10-K/10-Q FY2024–Q3 FY2027 | H |
| Chip Lerner index on operating basis | 0.60–0.67 | Nvidia filings *[our calc.]* | H |
| Foundry gross margin | 0.56–0.60 | TSMC 2024–25 | H |
| Cloud (compute rental) operating margin | 0.3–0.4 | Google Cloud Q3 2026 *[secondary]* | M |
| Energy share of compute cost | 0.02–0.06 | Cottier et al. 2024 | M |
| Compute share of provider operating costs | 0.55–0.60 (0.75 in an early-stage year) | Anthropic prospectus 2024–9M 2026 | H (one firm) |
| Provider gross margin on serving (revenue minus inference compute) | 0.30–0.45 | OpenAI 2025 *[press]*; Sevilla et al. 2026 | M |
| Provider operating margin | −1.6 (OpenAI 2025) to +0.15–0.19 (Anthropic adjusted, mid-2026) | as above | M |
| Price decline at constant capability | 10×/yr central; 9×–900×/yr range; 40×/yr on GPQA | Epoch 2025; a16z 2024; AI Index 2025 | H for direction, M for rate |
| Frontier price per task decline per generation | ~40% | Anthropic prospectus (one example) | L |
| Open-weight capability lag | 3–4 months (ECI); ~12 months in 2023–24 | Emberson 2025; Epoch 2024 | M |
| Open-weight usage share | 19% of enterprise usage, 4% of spend; ~30% of OpenRouter tokens (late 2025) | Menlo 2026; Aubakirova et al. 2026 | M |
| Open vs. closed price per token | ~1/5 | *[our calc.]* from Menlo 2026 | L |
| Number of significant frontier providers | 3–5 (Anthropic, OpenAI, Google; plus xAI, Meta, and DeepSeek/Qwen near the frontier) | Menlo 2026; Emberson 2025 | M |
| Effective number (1/HHI, enterprise API spend) | 2.4 (2026), 3.5 (2025) | Menlo 2025, 2026 *[our calc.]* | M (vendor-affiliated survey) |
| Market shares, enterprise API spend 2026 | Anthropic 55%, OpenAI 31%, Google 9%, open 4% | Menlo 2026 | M |
| R&D (incl. training compute) per frontier lab | ~$10–20bn/yr in 2025 (OpenAI R&D $19.2bn; Anthropic compute $7.3bn + personnel $1.8bn); growing ~2–3×/yr | OpenAI *[press]*; Anthropic *[filing]*; Cottier et al. 2024 | M |
| Industry model-development spend relative to GDP | ~$100bn/yr (Sep 2026 run-rate) ≈ 0.3% of US GDP, ≈ 0.1% of world GDP | Menlo 2026 *[our calc.]* | L |
| Long-run compute commitments | OpenAI ~$750bn to 2030; Anthropic $901bn (of which $452bn by 2030) | WSJ *[press]*; prospectus | M |
| Application-layer gross margin | −0.23 to ~0 (Cursor, early 2026); higher for firms with own models | *[press]* | L |
| Demand elasticity for AI services | **Not credibly estimated.** OpenRouter cross-section suggests 0.05–0.07 (not causal; dominated by mix); firm reports describe strong usage response to price cuts. Use 0.5–1.5 for scenarios (the model's value-chain block instead derives it from the economy and needs it above 1; [`model.md`](model.md) §13) | Aubakirova et al. 2026; Anthropic prospectus; *[our assumption]* | L |
| Pass-through of cost savings in adopting sectors | 0.5–0.9 (0.7 central) | Ganapati et al. 2020; Weyl & Fabinger 2013; De Loecker et al. 2020 | L (one empirical study, of cost *increases*) |
| Worker share of firm-level productivity gains | 0.03–0.07 short run (chatbots, Denmark); ~0.3 long run (patent rents) | Humlum & Vestergaard 2025; Kline et al. 2019 | L–M |
| Rent-sharing elasticity (wage wrt value added per worker) | 0.05–0.15 | Card et al. 2018 | H |
| Innovators' share of social surplus (historical) | ~0.02 | Nordhaus 2004 | M |
| US consumer surplus from chatbots | $116–172bn/yr (2025–26) | Brynjolfsson et al. 2026 *[WP]* | L–M |

### 10.3 Open questions

- Will the fixed cost of staying at the frontier keep rising fast enough to deter entry? If so, provider margins could approach those of chips. If open-weight lags stay at a few months, they will not.
- Will custom accelerators (TPU, Trainium, in-house chips at OpenAI and Anthropic) compress Nvidia's margin, as competing x86 and ARM chips eventually did for Intel?
- How elastic is demand for AI services? This decides whether price cuts raise or lower provider revenue and how much of the cost decline reaches users. No credible estimate exists.
- How much of adopting firms' cost savings is passed to prices in concentrated sectors? This needs sector-level price data, which do not yet exist for AI.
- Revenue and run-rate figures here mix GAAP and non-GAAP measures and gross and net of partner revenue shares. A careful calibration should use GAAP revenue from filings wherever possible.

## References

*Academic works were checked against Crossref (DataCite for arXiv). Company and press sources were accessed December 2026.*

- Acemoglu, D. (2025). The simple macroeconomics of AI. *Economic Policy* 40(121), 13–58. https://doi.org/10.1093/epolic/eiae042 (NBER WP 32487, 2024: https://doi.org/10.3386/w32487)
- Accenture (2025). Fourth-quarter and full-year fiscal 2025 results (8-K exhibit) and Annual Report 2025. https://www.sec.gov/Archives/edgar/data/1467373/000146737325000213/q4fy25earnings8-kexhibit.htm ; https://www.accenture.com/us-en/about/company/integrated-reporting-financial
- Aghion, P., & Bunel, S. (2024). AI and growth: Where do we stand? Working paper (June 2024). https://www.frbsf.org/wp-content/uploads/AI-and-Growth-Aghion-Bunel.pdf
- Alphabet, Amazon, Meta Platforms, Microsoft (2024–2026). Forms 10-K; financial data via SEC XBRL API (`PaymentsToAcquirePropertyPlantAndEquipment`, `PaymentsToAcquireProductiveAssets`, `Revenues`, `OperatingIncomeLoss`). https://data.sec.gov/api/xbrl/companyconcept/
- Anthropic, PBC (2026). Prospectus (Form 424B4), filed 19 November 2026; Form S-1 and amendments, October–November 2026. https://www.sec.gov/Archives/edgar/data/2130357/000162828026074944/anthropicpbc-424b4.htm
- Appenzeller, G. (2024). Welcome to LLMflation – LLM inference cost is going down fast. Andreessen Horowitz, 12 November 2024. https://a16z.com/llmflation-llm-inference-cost/
- Aubakirova, M., Atallah, A., Clark, C., Summerville, J., & Midha, A. (2026). State of AI: An empirical 100 trillion token study with OpenRouter. arXiv:2601.10088. https://arxiv.org/abs/2601.10088
- Bloomberg (2025). Nvidia's $589 billion DeepSeek rout is largest in market history. 27 January 2025. https://www.bloomberg.com/news/articles/2025-01-27/asml-sinks-as-china-ai-startup-triggers-panic-in-tech-stocks
- Bloomberg (2026). AI coding startup Cursor hits $2 billion annual sales rate. 2 March 2026. https://www.bloomberg.com/news/articles/2026-03-02/cursor-recurring-revenue-doubles-in-three-months-to-2-billion
- Bonney, K., Breaux, C., Buffington, C., Dinlersoz, E., Foster, L., Goldschlag, N., Haltiwanger, J., Kroff, Z., & Savage, K. (2024). Tracking firm use of AI in real time: A snapshot from the Business Trends and Outlook Survey. NBER WP 32319. https://doi.org/10.3386/w32319
- Bresnahan, T. F., & Trajtenberg, M. (1995). General purpose technologies 'Engines of growth'? *Journal of Econometrics* 65(1), 83–108. https://doi.org/10.1016/0304-4076(94)01598-T
- Briggs, J., & Kodnani, D. (2023). The potentially large effects of artificial intelligence on economic growth. Goldman Sachs Global Economics Analyst, 26 March 2023. Summary: https://www.goldmansachs.com/insights/articles/generative-ai-could-raise-global-gdp-by-7-percent
- Brynjolfsson, E. (1996). The contribution of information technology to consumer welfare. *Information Systems Research* 7(3), 281–300. https://doi.org/10.1287/isre.7.3.281
- Brynjolfsson, E., Collis, A., & Eggers, F. (2019). Using massive online choice experiments to measure changes in well-being. *PNAS* 116(15), 7250–7255. https://doi.org/10.1073/pnas.1815663116
- Brynjolfsson, E., Collis, A., Eggers, F., Kazinnik, S., & Nguyen, D. (2026). What is generative AI worth? Stanford Digital Economy Lab working paper, 13 April 2026. https://digitaleconomy.stanford.edu/publication/what-is-generative-ai-worth/
- Brynjolfsson, E., Li, D., & Raymond, L. (2025). Generative AI at work. *Quarterly Journal of Economics* 140(2), 889–942. https://doi.org/10.1093/qje/qjae044
- Card, D., Cardoso, A. R., Heining, J., & Kline, P. (2018). Firms and labor market inequality: Evidence and some theory. *Journal of Labor Economics* 36(S1), S13–S70. https://doi.org/10.1086/694153
- Cottier, B., Rahman, R., Fattorini, L., Maslej, N., Besiroglu, T., & Owen, D. (2024). The rising costs of training frontier AI models. arXiv:2405.21015. https://doi.org/10.48550/arXiv.2405.21015
- Cottier, B., Snodin, B., Owen, D., & Adamczewski, T. (2025). LLM inference prices have fallen rapidly but unequally across tasks. Epoch AI data insight, 12 March 2025. https://epoch.ai/data-insights/llm-inference-price-trends
- David, P. A. (1990). The dynamo and the computer: An historical perspective on the modern productivity paradox. *American Economic Review* 80(2), 355–361. (No DOI; JSTOR.)
- De Loecker, J., Eeckhout, J., & Unger, G. (2020). The rise of market power and the macroeconomic implications. *Quarterly Journal of Economics* 135(2), 561–644. https://doi.org/10.1093/qje/qjz041
- DeepSeek-AI (2024). DeepSeek-V3 technical report. arXiv:2412.19437. https://doi.org/10.48550/arXiv.2412.19437
- DeepSeek-AI (2025). DeepSeek-R1: Incentivizing reasoning capability in LLMs via reinforcement learning. arXiv:2501.12948. https://doi.org/10.48550/arXiv.2501.12948
- Dell'Acqua, F., McFowland III, E., Mollick, E., Lifshitz-Assaf, H., Kellogg, K. C., Rajendran, S., Krayer, L., Candelon, F., & Lakhani, K. R. (2026). Navigating the jagged technological frontier: Field experimental evidence of the effects of artificial intelligence on knowledge worker productivity and quality. *Organization Science* 37(2), 403–423. https://doi.org/10.1287/orsc.2025.21838 (HBS WP 24-013, 2023: https://doi.org/10.2139/ssrn.4573321)
- Emberson, L. (2025). Open-weight models lag state-of-the-art by around 3 months on average. Epoch AI data insight, 30 October 2025. https://epoch.ai/data-insights/open-weights-vs-closed-weights-models
- Epoch AI (2024). How far behind are open models? (open models report). https://epoch.ai/publications/open-models-report *[secondary for the one-year figure]*
- Ganapati, S., Shapiro, J. S., & Walker, R. (2020). Energy cost pass-through in US manufacturing: Estimates and implications for carbon taxes. *American Economic Journal: Applied Economics* 12(2), 303–342. https://doi.org/10.1257/app.20180474
- Humlum, A., & Vestergaard, E. (2025). Large language models, small labor market effects. BFI Working Paper 2025-56 / SSRN. https://doi.org/10.2139/ssrn.5219933 ; revised as: Still waters, rapid currents: Early labor market transformation under generative AI. NBER WP 33777. https://doi.org/10.3386/w33777
- IEA (2025). *Energy and AI*. International Energy Agency, Paris, April 2025. https://www.iea.org/reports/energy-and-ai
- Jorgenson, D. W., & Stiroh, K. J. (2000). Raising the speed limit: U.S. economic growth in the information age. *Brookings Papers on Economic Activity* 2000(1), 125–210. https://doi.org/10.1353/eca.2000.0008
- Kline, P., Petkova, N., Williams, H., & Zidar, O. (2019). Who profits from patents? Rent-sharing at innovative firms. *Quarterly Journal of Economics* 134(3), 1343–1404. https://doi.org/10.1093/qje/qjz011
- Korinek, A., & Vipra, J. (2024). Concentrating intelligence: Scaling and market structure in artificial intelligence. NBER WP 33139. https://doi.org/10.3386/w33139
- Maginative (2023). Jasper appoints new CEO and cuts internal valuation as AI growth slows (reporting *The Information*). https://www.maginative.com/article/jasper-cuts-internal-valuation-as-ai-growth-slows/
- Maslej, N., et al. (2025). *The AI Index 2025 Annual Report*. Stanford HAI. https://hai.stanford.edu/ai-index/2025-ai-index-report
- McKinsey & Company (2025). The state of AI in 2025: Agents, innovation, and transformation. 5 November 2025. https://www.mckinsey.com/capabilities/quantumblack/our-insights/the-state-of-ai-2025 ; (2026) The state of AI in 2026: On the road to ROI. https://www.mckinsey.com/capabilities/quantumblack/our-insights/the-state-of-ai
- Menlo Ventures (2025a). 2025 mid-year LLM market update. https://menlovc.com/perspective/2025-mid-year-llm-market-update/
- Menlo Ventures (2025b). 2025: The state of generative AI in the enterprise. https://menlovc.com/perspective/2025-the-state-of-generative-ai-in-the-enterprise/
- Menlo Ventures (Tully, T., Redfern, J., Das, D., & Xiao, D.) (2026). 2026: The state of enterprise AI. 3 November 2026. https://menlovc.com/wp-content/uploads/2026/11/menlo_ventures_enterprise_ai_report-2026-110326.pdf
- Nordhaus, W. D. (2004). Schumpeterian profits in the American economy: Theory and measurement. NBER WP 10433. https://doi.org/10.3386/w10433 (2.2% figure: NBER Digest, October 2004, https://www.nber.org/digest/oct04/who-gains-innovation)
- Nordhaus, W. D. (2007). Two centuries of productivity growth in computing. *Journal of Economic History* 67(1), 128–159. https://doi.org/10.1017/S0022050707000058
- Noy, S., & Zhang, W. (2023). Experimental evidence on the productivity effects of generative artificial intelligence. *Science* 381(6654), 187–192. https://doi.org/10.1126/science.adh2586
- NVIDIA Corporation (2024–2026). Forms 10-K (FY2024–FY2026) and 10-Q; XBRL data via SEC. Press release: NVIDIA announces financial results for third quarter fiscal 2027, 17 November 2026. https://investor.nvidia.com/news/press-release-details/2026/NVIDIA-Announces-Financial-Results-for-Third-Quarter-Fiscal-2027/
- OpenAI 2025 financial statements (leaked; reported by E. Zitron and confirmed by the *Financial Times*, June 2026). Summaries: https://www.wheresyoured.at/exclusive-openai-financials ; https://dealroom.co/news/134851-openai-spending-hit-34bn-in-2025-ahead-of-planned-ipo/ *[press]*
- Peng, S., Kalliamvakou, E., Cihon, P., & Demirer, M. (2023). The impact of AI on developer productivity: Evidence from GitHub Copilot. arXiv:2302.06590. https://doi.org/10.48550/arXiv.2302.06590
- PJM Interconnection (2025, 2026). Base Residual Auction reports, 2026/2027 and 2027/2028 delivery years. https://www.pjm.com/-/media/DotCom/markets-ops/rpm/rpm-auction-info/2026-2027/2026-2027-bra-report.pdf ; https://www.pjm.com/-/media/DotCom/markets-ops/rpm/rpm-auction-info/2027-2028/2027-2028-bra-report.pdf
- Sevilla, J., Petrovic, H., & Ho, A. (2026). Can AI companies become profitable? Epoch AI Gradient Updates, 28 January 2026 (updated 6 March 2026). https://epoch.ai/gradient-updates/can-ai-companies-become-profitable
- Shehabi, A., et al. (2024). *2024 United States Data Center Energy Usage Report*. Lawrence Berkeley National Laboratory, LBNL-2001637. https://eta-publications.lbl.gov/sites/default/files/2024-12/us_data_center_energy_usage_report_lbnl-2001637.pdf
- SpaceX–Anysphere acquisition (June 2026), as reported by SiliconANGLE and Crunchbase News. https://siliconangle.com/2026/06/16/spacex-acquire-vibe-coding-startup-cursor/ *[press]*
- Stigler, G. J., & Friedland, C. (1962). What can regulators regulate? The case of electricity. *Journal of Law and Economics* 5, 1–16. https://doi.org/10.1086/466579
- TechCrunch (2026). OpenAI's annualized revenue reportedly hovers at $50B (reporting the *Wall Street Journal*). 4 December 2026. https://techcrunch.com/2026/12/04/openais-annualized-revenue-reportedly-hovers-at-50b/ *[press]*
- TSMC (2026). 4Q25 earnings conference transcript and results. https://investor.tsmc.com/
- US Census Bureau (2026). Large firms with at least 20 employees biggest AI users. America Counts, May 2026. https://www.census.gov/library/stories/2026/05/ai-use-businesses.html
- Walker, P. (2026). What 3.13 quadrillion tokens processed on OpenRouter show about the AI economy in 2026. Stripe blog, 8 December 2026. https://stripe.com/blog/analyzing-quadrillions-of-tokens-processed-on-openrouter-2026
- Weyl, E. G., & Fabinger, M. (2013). Pass-through as an economic tool: Principles of incidence under imperfect competition. *Journal of Political Economy* 121(3), 528–583. https://doi.org/10.1086/670401
