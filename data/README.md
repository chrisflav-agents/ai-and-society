# Data

Small, processed annual series used by the calibration (`calibration/`) and the historical
back-tests (`docs/calibration.md`). They are produced by

    python3 -I scripts/fetch_data.py            # download missing raw files, then process
    python3 -I scripts/fetch_data.py --offline  # re-process the cached raw files only

The script uses only the Python standard library. Raw downloads go to `data/raw/` (not
committed; 80 MB) together with `data/raw/manifest.json` (URL, retrieval date and SHA-256 of
each file). Processing is deterministic: the same raw files give byte-identical CSVs. Each CSV
starts with `#` comment lines giving the title, source, licence, method, the raw files with
their retrieval date and SHA-256, and a description of every column; then a header row and
the data. All data were retrieved on **2026-12-20**.

The model itself reads these files: `AiSociety/Data.lean` parses them, and the calibration
targets are computed from them in Lean (`AiSociety/Calibration.lean`), so the chain
data → targets → parameters is reproducible with `lake exe ai-society calibrate`.

## Files

| File | Content | Source | Licence |
|---|---|---|---|
| `us-labour-market.csv` | unemployment rate 1948–2024; job-finding and separation hazards (Shimer 2012 method); unemployment and labour-force share by education 1992– | BLS Current Population Survey | public domain (US government) |
| `us-earnings-by-education.csv` | college share of earners, real mean earnings and college premium 1975–2024; median weekly earnings ratio 2000– | US Census Bureau CPS Historical Table A-3; BLS CPI-U and weekly earnings | public domain |
| `us-national-accounts.csv` | GDP (nominal, real, deflator), population, GDP per capita, compensation share, investment share, depreciation share 1929–2025; BLS nonfarm business labour share and productivity indexes 1947–2024 | BEA NIPA; BLS Productivity and Costs | public domain |
| `us-ict-capital.csv` | ICT (information processing equipment + software) net stock, share of private assets, ratio to GDP, depreciation rate, real stock and relative price 1959–2024 | BEA Fixed Assets Accounts, Tables 2.1, 2.2, 2.4 | public domain |
| `pwt-11.csv` | labour share, depreciation, capital–output ratios, investment share, GDP per capita, employment, hours, human capital, IRR; USA, DEU, FRA, GBR, JPN, 1950–2023 | Penn World Table 11.0, doi:10.34894/FABVLR | CC BY 4.0 |
| `ilo-labour-income-share.csv` | adjusted labour income share (SDG 10.4.1), five economies, 2004–2026 | ILOSTAT, ILO modelled estimates (Nov. 2025) | CC BY 4.0 |
| `eurostat-unemployment.csv` | unemployment rate 15–74, EA21, EU27, DE, FR, IT, ES | Eurostat `une_rt_a` | CC BY 4.0 |
| `oecd-unemployment.csv` | harmonised unemployment rate, five economies, 1980– | OECD `DSD_LFS@DF_IALFS_UNE_M` | CC BY 4.0 |
| `uk-industrial-revolution.csv` | Britain 1700–1913: real GDP, population, employment, output per worker, unemployment, capital services, labour share (1855–), four real-wage series, Clark's wage share of income | Bank of England, *A millennium of macroeconomic data* v3.1; Clark (2010) | see below |
| `technology-diffusion-us.csv` | adoption shares of 45 household technologies in the US, 1860– | Our World in Data, from Comin & Hobijn (2004) and others | CC BY 4.0 |

**Licences of the historical data.** The Bank of England's legal notice states that
reproduction of the Bank's statistical data is subject to the UK Open Government Licence; the
millennium dataset (© Bank of England; Thomas & Dimsdale 2017) carries no separate licence. We
reproduce a small extract with attribution. Gregory Clark's data page states no licence; we
reproduce a derived annual wage share (1209–1869 source, 1700–1869 used) with attribution for
research use. If you reuse these columns, cite the original works:

* Thomas, R., & Dimsdale, N. (2017). *A millennium of UK data*. Bank of England OBRA dataset,
  version 3.1. https://www.bankofengland.co.uk/statistics/research-datasets
* Clark, G. (2010). The macroeconomic aggregates for England, 1209–2008. *Research in Economic
  History* 27, 51–140. https://doi.org/10.1108/S0363-3268(2010)0000027004
* Feinstein, C. H. (1998). Pessimism perpetuated: real wages and the standard of living in
  Britain during and after the industrial revolution. *Journal of Economic History* 58(3),
  625–658. https://doi.org/10.1017/S0022050700021100
* Allen, R. C. (2009). Engels' pause: technical change, capital accumulation, and inequality in
  the British industrial revolution. *Explorations in Economic History* 46(4), 418–435.
  https://doi.org/10.1016/j.eeh.2009.04.004
* Comin, D., & Hobijn, B. (2004). Cross-country technology adoption: making the theories face
  the facts. *Journal of Monetary Economics* 51(1), 39–83.
  https://doi.org/10.1016/j.jmoneco.2003.07.003
* Feenstra, R. C., Inklaar, R., & Timmer, M. P. (2015). The next generation of the Penn World
  Table. *American Economic Review* 105(10), 3150–3182. https://doi.org/10.1257/aer.20130954
* Shimer, R. (2012). Reassessing the ins and outs of unemployment. *Review of Economic
  Dynamics* 15(2), 127–148. https://doi.org/10.1016/j.red.2012.02.001

## Access routes and verification of the survey's series codes

`docs/survey.md` §11 lists FRED codes and marks the ILOSTAT code unverified. What we found
when fetching:

* **FRED** (`fred.stlouisfed.org`) answered the first request from the sandbox and then
  refused all further ones ("Access Denied"). FRED republishes the primary series, so we fetch
  those instead: `UNRATE` = BLS `LNS14000000` (verified: the one FRED file we got agrees with
  the BLS series for all 925 months to within 0.1 point, the size of seasonal-factor revisions); `PRS85006173` = BLS `PRS85006173`; `LABSHPUSA156NRUG` = PWT `labsh` for the
  USA (now from PWT 11.0); `GDPC1` = BEA `A191RX`; `A939RX0Q048SBEA` = BEA `A939RX`;
  `CPIAUCSL` = BLS `CUSR0000SA0` (we use the unadjusted `CUUR0000SA0` for annual averages).
* **BLS** (`bls.gov`, `download.bls.gov`) refuses automated downloads (HTTP 403). BLS series
  are taken from the DBnomics mirror (`api.db.nomics.world`, provider `BLS`), which keeps the
  BLS series codes. The mirror's BLS data currently end in January 2025 (CPS) and 2024 Q4
  (productivity, earnings); the calibration uses years up to 2024.
* **BEA**: the NIPA and Fixed Assets flat files at `apps.bea.gov/national/` load directly.
* **ILOSTAT**: the indicator is `LAP_2GDP_NOC_RT_A`, "Labour income share as a percent of
  GDP — ILO modelled estimates, Nov. 2025 (%)", annual, 2004–2026 (verified through the
  ILOSTAT API metadata, `rplumber.ilo.org/metadata/toc/indicator/`). This confirms the
  survey's "ILO modelled estimates from 2004". All US observations are flagged as imputed
  (status `I`), which ILOSTAT says should not be used for country comparisons; DEU, FRA, GBR
  and JPN are based on national data.
* **Eurostat**: `une_rt_a` verified. The euro-area aggregate is now `EA21` (`EA20` is
  rejected by the API).
* **OECD**: the Data Explorer's SDMX API works; harmonised unemployment rates are in
  `OECD.SDD.TPS:DSD_LFS@DF_IALFS_UNE_M` (annual frequency `A`).
* **PWT**: version 11.0 (doi:10.34894/FABVLR) replaces 10.01; its capital-detail file has four
  asset types only (no ICT split), so ICT capital comes from the BEA.
* **Bank of England** millennium dataset v3.1 and **Clark**'s `England NNI - Clark - 2015.xlsx`
  load directly; the URLs in the survey are correct.

## Derived quantities worth knowing

* *Job-finding and separation hazards* follow Shimer (2012): with unemployment `U`,
  short-term (< 5 weeks) unemployment `Uˢ` and employment `E`, the monthly job-finding
  probability is `F_t = 1 − (U_{t+1} − Uˢ_{t+1}) / U_t`, the hazard `f = −ln(1 − F)`; the
  separation hazard `x` solves `U_{t+1} = (1 − e^{−f−x}) x/(f + x) (U_t + E_t) + e^{−f−x} U_t`.
  The 1994 CPS redesign lowered measured short-term unemployment; we scale `Uˢ` by 1.1 from
  February 1994 on, a correction of the size used in that literature. The unadjusted series is
  in the file too (it lowers the hazard by about 10%).
* *ICT relative price*: current-cost ICT stock divided by a chained Törnqvist aggregate of the
  BEA quantity indexes for information processing equipment and software, relative to the GDP
  deflator.
* *College premium*: ratio of mean annual earnings of workers with a bachelor's degree or
  more to those without; this includes differences in hours and weeks worked and is higher than
  the ratio of median weekly earnings of full-time workers (also in the file, from 2000).
