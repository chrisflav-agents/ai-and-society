#!/usr/bin/env python3
"""Fetch the calibration and back-test data and write the processed series to data/.

Standard library only. Raw downloads are cached in data/raw/ (not committed) together with
data/raw/manifest.json, which records URL, retrieval date and SHA-256 of every file. The
processed files in data/*.csv are small annual series; each starts with comment lines
(`# key: value`) that give title, sources, URLs, retrieval date, licence and notes, then a
header row and the data. `docs/calibration.md` and `data/README.md` describe the series and
how they are used.

    python3 -I scripts/fetch_data.py            # download what is missing, then process
    python3 -I scripts/fetch_data.py --refresh  # download everything again
    python3 -I scripts/fetch_data.py --offline  # only process the cached raw files

Processing is deterministic: the same raw files give byte-identical outputs.
"""

import csv
import datetime
import hashlib
import io
import json
import math
import re
import sys
import time
import urllib.request
import zipfile
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
DATA = ROOT / "data"
RAW = DATA / "raw"
MANIFEST = RAW / "manifest.json"

COUNTRIES = ["USA", "DEU", "FRA", "GBR", "JPN"]

DBNOMICS = "https://api.db.nomics.world/v22/series/{}?observations=1&format=json"
BLS_SERIES = {
    # CPS (BLS series LN...), monthly, seasonally adjusted, thousands or percent
    "LNS14000000": "unemployment rate, 16+",
    "LNS13000000": "unemployed, 16+",
    "LNS13008396": "unemployed less than 5 weeks, 16+",
    "LNS12000000": "employed, 16+",
    "LNS14027659": "unemployment rate, 25+, less than high school",
    "LNS14027660": "unemployment rate, 25+, high school, no college",
    "LNS14027689": "unemployment rate, 25+, some college or associate degree",
    "LNS14027662": "unemployment rate, 25+, bachelor's degree and higher",
    "LNS11027659": "labour force, 25+, less than high school",
    "LNS11027660": "labour force, 25+, high school, no college",
    "LNS11027689": "labour force, 25+, some college or associate degree",
    "LNS11027662": "labour force, 25+, bachelor's degree and higher",
    # Productivity and costs, nonfarm business, quarterly, 2017 = 100
    "PRS85006173": "labour share, nonfarm business (index)",
    "PRS85006093": "labour productivity, nonfarm business (index)",
    # CPI-U, U.S. city average, all items, not seasonally adjusted
    "CUUR0000SA0": "CPI-U",
    # weekly earnings, full-time wage and salary workers 25+, median, quarterly, NSA
    "LEU0252917300": "median weekly earnings, 25+, high school, no college",
    "LEU0252918500": "median weekly earnings, 25+, bachelor's degree and higher",
}
BLS_DATASET = {"LN": "ln", "PR": "pr", "CU": "cu", "LE": "le"}

BEA_NIPA = "https://apps.bea.gov/national/Release/TXT/NipaDataA.txt"
BEA_NIPA_REGISTER = "https://apps.bea.gov/national/Release/TXT/SeriesRegister.txt"
BEA_FA = "https://apps.bea.gov/national/FixedAssets/Release/TXT/FixedAssets.txt"
BEA_FA_REGISTER = "https://apps.bea.gov/national/FixedAssets/Release/TXT/SeriesRegister.txt"
CENSUS_A3 = ("https://www2.census.gov/programs-surveys/demo/tables/educational-attainment/"
             "time-series/cps-historical-time-series/hst_attain03.xlsx")
PWT = "https://dataverse.nl/api/access/datafile/554105"  # pwt110.xlsx, doi:10.34894/FABVLR
ILO = ("https://rplumber.ilo.org/data/indicator/?id=LAP_2GDP_NOC_RT_A&ref_area={}"
       "&format=.csv")
EUROSTAT = ("https://ec.europa.eu/eurostat/api/dissemination/sdmx/2.1/data/une_rt_a/"
            "A.Y15-74.PC_ACT.T.EA21+EU27_2020+DE+FR+IT+ES?format=SDMX-CSV")
OECD = ("https://sdmx.oecd.org/public/rest/data/OECD.SDD.TPS,DSD_LFS@DF_IALFS_UNE_M,1.0/"
        "USA+DEU+FRA+GBR+JPN..._Z.Y._T.Y_GE15..A?startPeriod=1980&format=csvfile")
BOE = ("https://www.bankofengland.co.uk/-/media/boe/files/statistics/research-datasets/"
       "a-millennium-of-macroeconomic-data-for-the-uk.xlsx")
CLARK_NNI = ("https://faculty.econ.ucdavis.edu/faculty/gclark/English%20Data/"
             "England%20NNI%20-%20Clark%20-%202015.xlsx")
OWID_DIFFUSION = ("https://ourworldindata.org/grapher/technology-adoption-by-households-in-the-"
                  "united-states.csv?v=1&csvType=full&useColumnShortNames=true")

LICENCES = {
    "us": "BLS, BEA and Census data are works of the US federal government (public domain, "
          "17 U.S.C. 105)",
    "pwt": "CC BY 4.0",
    "ilo": "CC BY 4.0 (ILOSTAT terms of use)",
    "eurostat": "CC BY 4.0 (Eurostat reuse policy, Commission Decision 2011/833/EU)",
    "oecd": "CC BY 4.0 (OECD terms and conditions)",
    "boe": "Bank of England copyright; the Bank's terms allow reuse of its statistical data "
           "under the UK Open Government Licence v3.0. Source: Bank of England, A millennium "
           "of macroeconomic data, version 3.1",
    "clark": "No licence stated by the author; a small derived extract is reproduced with "
             "attribution for research use. Cite Clark (2010) and the data page",
    "owid": "CC BY 4.0 (Our World in Data); underlying data from Comin & Hobijn (2004) and "
            "others as listed by Our World in Data",
}


# ---------------------------------------------------------------------------
# downloads


def load_manifest():
    if MANIFEST.exists():
        return json.loads(MANIFEST.read_text())
    return {}


def fetch(name, url, manifest, refresh=False, offline=False, pause=0.0):
    """Download `url` to data/raw/<name> unless cached; return the path."""
    path = RAW / name
    if path.exists() and not refresh:
        return path
    if offline:
        raise SystemExit(f"missing raw file {path} (run without --offline)")
    req = urllib.request.Request(url, headers={"User-Agent": "ai-and-society data fetch"})
    last = None
    for attempt in range(4):
        try:
            with urllib.request.urlopen(req, timeout=300) as r:
                body = r.read()
            break
        except Exception as e:  # noqa: BLE001 - retried, then re-raised
            last = e
            time.sleep(3 * (attempt + 1))
    else:
        raise SystemExit(f"download failed: {url}: {last}")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(body)
    manifest[name] = {
        "url": url,
        "retrieved": datetime.date.today().isoformat(),
        "sha256": hashlib.sha256(body).hexdigest(),
        "bytes": len(body),
    }
    MANIFEST.write_text(json.dumps(manifest, indent=1, sort_keys=True) + "\n")
    if pause:
        time.sleep(pause)
    return path


# ---------------------------------------------------------------------------
# a minimal xlsx reader (values only)

NS = {"m": "http://schemas.openxmlformats.org/spreadsheetml/2006/main",
      "r": "http://schemas.openxmlformats.org/officeDocument/2006/relationships"}


def _col(ref):
    n = 0
    for ch in re.match(r"[A-Z]+", ref).group(0):
        n = n * 26 + ord(ch) - 64
    return n - 1


class Workbook:
    def __init__(self, path):
        self.z = zipfile.ZipFile(path)
        self.shared = []
        if "xl/sharedStrings.xml" in self.z.namelist():
            root = ET.fromstring(self.z.read("xl/sharedStrings.xml"))
            for si in root.findall("m:si", NS):
                self.shared.append("".join(t.text or "" for t in si.iter(f"{{{NS['m']}}}t")))
        wb = ET.fromstring(self.z.read("xl/workbook.xml"))
        rels = ET.fromstring(self.z.read("xl/_rels/workbook.xml.rels"))
        target = {r.get("Id"): r.get("Target") for r in rels}
        self.sheets = {}
        for s in wb.find("m:sheets", NS):
            t = target[s.get(f"{{{NS['r']}}}id")].lstrip("/")
            self.sheets[s.get("name")] = t if t.startswith("xl/") else "xl/" + t

    def rows(self, sheet):
        """{row index: {column index: value}} with numbers as float."""
        out = {}
        for _, el in ET.iterparse(self.z.open(self.sheets[sheet])):
            if el.tag != f"{{{NS['m']}}}row":
                continue
            vals = {}
            for c in el.findall("m:c", NS):
                v = c.find("m:v", NS)
                t = c.get("t")
                if t == "inlineStr":
                    val = "".join(x.text or "" for x in c.iter(f"{{{NS['m']}}}t"))
                elif v is None:
                    continue
                elif t == "s":
                    val = self.shared[int(v.text)]
                elif t in ("str", "e"):
                    val = v.text
                else:
                    try:
                        val = float(v.text)
                    except ValueError:
                        val = v.text
                vals[_col(c.get("r"))] = val
            out[int(el.get("r")) - 1] = vals
            el.clear()
        return out


def by_year(rows, year_col=0, first_row=0):
    """Map integer year -> row for rows whose year cell is a number (first occurrence)."""
    out = {}
    for r in sorted(rows):
        if r < first_row:
            continue
        y = rows[r].get(year_col)
        if isinstance(y, float):
            out.setdefault(int(round(y)), rows[r])
    return out


# ---------------------------------------------------------------------------
# output


def fmt(x, digits=6):
    if x is None or (isinstance(x, float) and (math.isnan(x) or math.isinf(x))):
        return ""
    if isinstance(x, int):
        return str(x)
    if isinstance(x, str):
        return x
    s = f"{x:.{digits}g}"
    return s


def write_csv(name, meta, columns, rows, manifest, raw_names):
    """Write data/<name> with metadata comments. `columns` is a list of (name, description)."""
    lines = []
    for k, v in meta.items():
        for part in v.split("\n"):
            lines.append(f"# {k}: {part}")
    for rn in raw_names:
        m = manifest.get(rn, {})
        lines.append(f"# raw: {rn} retrieved {m.get('retrieved', '?')} sha256 "
                     f"{m.get('sha256', '?')}")
    for c, d in columns:
        lines.append(f"# column {c}: {d}")
    buf = io.StringIO()
    w = csv.writer(buf, lineterminator="\n")
    w.writerow([c for c, _ in columns])
    for row in rows:
        w.writerow([fmt(v) for v in row])
    (DATA / name).write_text("\n".join(lines) + "\n" + buf.getvalue())
    print(f"wrote data/{name} ({len(rows)} rows)")


def mean(xs):
    xs = [x for x in xs if x is not None]
    return sum(xs) / len(xs) if xs else None


# ---------------------------------------------------------------------------
# sources


def dbnomics_series(code, manifest, args):
    ds = BLS_DATASET[code[:2]]
    path = fetch(f"bls-{code}.json", DBNOMICS.format(f"BLS/{ds}/{code}"), manifest, *args,
                 pause=0.3)
    doc = json.loads(path.read_text())["series"]["docs"][0]
    out = {}
    for p, v in zip(doc["period"], doc["value"]):
        if isinstance(v, (int, float)):
            out[p] = float(v)
    return out, doc.get("series_name", "")


def annual_mean(series, min_periods):
    """Average monthly ('YYYY-MM') or quarterly ('YYYY-Qn') values by calendar year; years with
    fewer than `min_periods` observations are dropped."""
    acc = {}
    for p, v in series.items():
        acc.setdefault(int(p[:4]), []).append(v)
    return {y: sum(vs) / len(vs) for y, vs in acc.items() if len(vs) >= min_periods}


def shimer_rates(U, Us, E, redesign_factor=1.1):
    """Monthly job-finding and separation hazards from unemployment duration data
    (Shimer 2012). F_t = 1 − (U_{t+1} − U^s_{t+1}) / U_t, f_t = −ln(1 − F_t); the separation
    hazard x_t solves U_{t+1} = (1 − e^{−f−x}) x/(f + x) L_t + e^{−f−x} U_t with L = U + E.
    After the 1994 CPS redesign short-term unemployment is scaled by `redesign_factor`."""
    months = sorted(set(U) & set(Us) & set(E))
    out = {}
    for a, b in zip(months, months[1:]):
        ys, ms = int(b[:4]), int(b[5:7])
        us = Us[b] * (redesign_factor if (ys, ms) >= (1994, 2) else 1.0)
        F = 1 - (U[b] - us) / U[a]
        if not 0 < F < 1:
            continue
        f = -math.log(1 - F)
        L = U[a] + E[a]

        def gap(x):
            lam = f + x
            return (1 - math.exp(-lam)) * x / lam * L + math.exp(-lam) * U[a] - U[b]

        lo, hi = 1e-6, 1.0
        for _ in range(100):
            m = (lo + hi) / 2
            if gap(m) < 0:
                lo = m
            else:
                hi = m
        out[a] = (f, (lo + hi) / 2)
    return out


def process_us_labour(manifest, args):
    s = {c: dbnomics_series(c, manifest, args)[0] for c in BLS_SERIES}
    rates = shimer_rates(s["LNS13000000"], s["LNS13008396"], s["LNS12000000"])
    rates_raw = shimer_rates(s["LNS13000000"], s["LNS13008396"], s["LNS12000000"], 1.0)
    years = {}
    for p, (f, x) in rates.items():
        years.setdefault(int(p[:4]), []).append((f, x, rates_raw[p][0]))
    u = annual_mean(s["LNS14000000"], 12)
    edu_u = {k: annual_mean(s[k], 12) for k in
             ["LNS14027659", "LNS14027660", "LNS14027689", "LNS14027662"]}
    edu_l = {k: annual_mean(s[k], 12) for k in
             ["LNS11027659", "LNS11027660", "LNS11027689", "LNS11027662"]}
    rows = []
    for y in sorted(u):
        fx = years.get(y, [])
        f = 12 * mean([a for a, _, _ in fx]) if len(fx) == 12 else None
        x = 12 * mean([b for _, b, _ in fx]) if len(fx) == 12 else None
        fr = 12 * mean([c for _, _, c in fx]) if len(fx) == 12 else None
        row = [y, u[y] / 100, f, x, fr]
        lf = [edu_l[k].get(y) for k in edu_l]
        ur = [edu_u[k].get(y) for k in edu_u]
        if None not in lf and None not in ur:
            nc_lf = lf[0] + lf[1] + lf[2]
            nc_u = (ur[0] * lf[0] + ur[1] * lf[1] + ur[2] * lf[2]) / nc_lf / 100
            row += [ur[3] / 100, nc_u, lf[3] / (nc_lf + lf[3])]
        else:
            row += [None, None, None]
        rows.append(row)
    write_csv(
        "us-labour-market.csv",
        {"title": "US labour market: unemployment, worker flows and unemployment by education",
         "source": "US Bureau of Labor Statistics, Current Population Survey (series "
                   "LNS14000000, LNS13000000, LNS13008396, LNS12000000, LNS14027659/60/89/62, "
                   "LNS11027659/60/89/62), accessed through the DBnomics mirror "
                   "(https://db.nomics.world/BLS/ln)",
         "licence": LICENCES["us"],
         "method": "annual means of monthly values; job-finding and separation hazards by "
                   "the method of Shimer (2012) from unemployment by duration, with short-term "
                   "unemployment after the 1994 CPS redesign scaled by 1.1; hazards are monthly "
                   "rates times 12 (per year), averaged over the 12 months of the year",
         "notes": "non-college = less than high school + high school + some college/associate "
                  "degree (labour-force weighted); education series cover people aged 25+ and "
                  "start in 1992"},
        [("year", "calendar year"),
         ("unemployment_rate", "civilian unemployment rate, 16+ (share)"),
         ("job_finding_hazard", "job-finding hazard per year (Shimer method, redesign-adjusted)"),
         ("separation_hazard", "separation hazard per year (Shimer method)"),
         ("job_finding_hazard_unadjusted", "job-finding hazard without the 1994 adjustment"),
         ("unemployment_rate_college", "unemployment rate, 25+, bachelor's degree and higher"),
         ("unemployment_rate_noncollege", "unemployment rate, 25+, no bachelor's degree"),
         ("labour_force_share_college", "share of the 25+ labour force with a bachelor's degree "
                                        "or higher")],
        rows, manifest, [f"bls-{c}.json" for c in
                         ["LNS14000000", "LNS13000000", "LNS13008396", "LNS12000000"]])
    return s


def process_us_wages(manifest, args, bls):
    path = fetch("census-hst_attain03.xlsx", CENSUS_A3, manifest, *args)
    wb = Workbook(path)
    rows = wb.rows(list(wb.sheets)[0])
    # the first block ("Total, Both Sexes") runs from row 6 to the row before "Total, Male"
    end = next(r for r in sorted(rows) if rows[r].get(0) == "Total, Male")
    block = {r: v for r, v in rows.items() if 6 <= r < end}
    years = by_year(block)
    cpi = annual_mean(bls["CUUR0000SA0"], 12)
    hs = annual_mean(bls["LEU0252917300"], 4)
    ba = annual_mean(bls["LEU0252918500"], 4)
    cpi0 = cpi[2017]
    out = []
    for y in sorted(years):
        v = years[y]
        n = [v.get(c) for c in (4, 7, 10, 13, 16)]
        m = [v.get(c) for c in (5, 8, 11, 14, 17)]
        if any(not isinstance(x, float) for x in n + m):
            continue
        nc_n = n[0] + n[1] + n[2]
        c_n = n[3] + n[4]
        nc_m = (n[0] * m[0] + n[1] * m[1] + n[2] * m[2]) / nc_n
        c_m = (n[3] * m[3] + n[4] * m[4]) / c_n
        defl = cpi[y] / cpi0
        out.append([y, c_n / (nc_n + c_n), nc_m / defl, c_m / defl, c_m / nc_m,
                    (ba[y] / hs[y]) if y in ba and y in hs else None])
    write_csv(
        "us-earnings-by-education.csv",
        {"title": "US mean annual earnings by education, 1975 onwards",
         "source": "US Census Bureau, CPS Historical Time Series, Table A-3: Mean Earnings of "
                   "Workers 18 Years and Over, by Educational Attainment (Total, Both Sexes); "
                   f"{CENSUS_A3}\nBLS CPI-U (CUUR0000SA0) as deflator; BLS weekly earnings "
                   "LEU0252917300 and LEU0252918500 (via DBnomics) for the median ratio",
         "licence": LICENCES["us"],
         "notes": "college = bachelor's degree + advanced degree; non-college = no high school "
                  "diploma + high school graduate + some college/associate degree; means are "
                  "earners-weighted; earnings include differences in hours and weeks worked; "
                  "the CPS income questions were redesigned in 2013 and the population controls "
                  "changed in 2000, 2011 and 2021"},
        [("year", "calendar year of earnings"),
         ("college_share_of_earners", "share of workers with earnings who hold a bachelor's "
                                      "degree or higher"),
         ("mean_earnings_noncollege", "mean annual earnings, non-college, 2017 dollars (CPI-U)"),
         ("mean_earnings_college", "mean annual earnings, college, 2017 dollars (CPI-U)"),
         ("college_premium_mean", "ratio of college to non-college mean earnings"),
         ("college_premium_median_weekly", "ratio of median usual weekly earnings, bachelor's "
                                           "and higher vs. high school graduates (full-time, 25+)")],
        out, manifest, ["census-hst_attain03.xlsx", "bls-CUUR0000SA0.json",
                        "bls-LEU0252917300.json", "bls-LEU0252918500.json"])


def read_bea(path, codes):
    out = {c: {} for c in codes}
    with open(path, newline="") as f:
        r = csv.reader(f)
        next(r)
        for code, period, value in r:
            if code in out and period.isdigit():
                v = value.replace(",", "")
                if v not in ("", "---", "(NA)"):
                    out[code][int(period)] = float(v)
    return out


def process_us_accounts(manifest, args, bls):
    nipa = fetch("bea-NipaDataA.txt", BEA_NIPA, manifest, *args)
    fetch("bea-nipa-SeriesRegister.txt", BEA_NIPA_REGISTER, manifest, *args)
    fa = fetch("bea-FixedAssets.txt", BEA_FA, manifest, *args)
    fetch("bea-fa-SeriesRegister.txt", BEA_FA_REGISTER, manifest, *args)
    n = read_bea(nipa, ["A191RC", "A191RX", "A191RD", "B230RC", "A939RX", "A033RC", "W170RC",
                        "A262RC"])
    k = read_bea(fa, ["k1ntotl1ep00", "k1ntotl1ens0", "k1ptotl1es00", "m1ntotl1ep00",
                      "m1ntotl1ens0", "m1ptotl1es00", "kcntotl1ep00", "kcntotl1ens0",
                      "kcptotl1es00"])
    ls = annual_mean(bls["PRS85006173"], 4)
    lp = annual_mean(bls["PRS85006093"], 4)
    rows = []
    for y in sorted(n["A191RC"]):
        gdp = n["A191RC"][y]
        row = [y, gdp, n["A191RX"].get(y), n["A191RD"].get(y), n["B230RC"].get(y),
               n["A939RX"].get(y), n["A033RC"].get(y, math.nan) / gdp,
               n["W170RC"].get(y, math.nan) / gdp, n["A262RC"].get(y, math.nan) / gdp,
               ls.get(y), lp.get(y)]
        rows.append(row)
    write_csv(
        "us-national-accounts.csv",
        {"title": "US national accounts aggregates",
         "source": "US Bureau of Economic Analysis, NIPA tables (flat file "
                   f"{BEA_NIPA}; series A191RC, A191RX, A191RD, B230RC, A939RX, A033RC, W170RC, "
                   "A262RC)\nBLS Productivity and Costs, nonfarm business: labour share "
                   "PRS85006173 and labour productivity PRS85006093 (via DBnomics)",
         "licence": LICENCES["us"]},
        [("year", "calendar year"),
         ("gdp_nominal", "GDP, millions of current dollars (A191RC, T1.1.5 line 1)"),
         ("gdp_real", "real GDP, millions of chained 2017 dollars (A191RX)"),
         ("gdp_deflator", "GDP implicit price deflator, 2017 = 100 (A191RD)"),
         ("population", "population, thousands, mid-period (B230RC)"),
         ("gdp_real_per_capita", "real GDP per capita, chained 2017 dollars (A939RX)"),
         ("compensation_share", "compensation of employees / GDP (A033RC / A191RC); excludes "
                                "the labour part of proprietors' income"),
         ("investment_share", "gross domestic investment / GDP (W170RC / A191RC), private and "
                              "government"),
         ("depreciation_share", "consumption of fixed capital / GDP (A262RC / A191RC)"),
         ("labour_share_nfb_index", "labour share, nonfarm business, 2017 = 100 (annual mean of "
                                    "PRS85006173)"),
         ("labour_productivity_nfb_index", "output per hour, nonfarm business, 2017 = 100 "
                                           "(PRS85006093)")],
        rows, manifest, ["bea-NipaDataA.txt"])
    # ICT capital (information processing equipment + software), current cost, from the
    # fixed-asset accounts; implied prices = current cost / Fisher quantity index
    rows = []
    for y in sorted(k["k1ptotl1es00"]):
        if y not in n["A191RC"] or y not in k["k1ntotl1ep00"]:
            continue
        if not (k["kcntotl1ep00"].get(y, 0) > 0 and k["kcntotl1ens0"].get(y, 0) > 0):
            continue  # software enters the accounts in 1959
        ict = k["k1ntotl1ep00"][y] + k["k1ntotl1ens0"][y]
        allk = k["k1ptotl1es00"][y]
        rows.append([y, ict, ict / allk, ict / n["A191RC"][y], allk / n["A191RC"][y],
                     k["m1ptotl1es00"][y] / allk, None, None, None,
                     k["kcntotl1ep00"].get(y), k["kcntotl1ens0"].get(y),
                     k["kcptotl1es00"].get(y), k["k1ntotl1ep00"][y], k["k1ntotl1ens0"][y]])
    # depreciation rate of year y = current-cost depreciation in y / average stock in y−1, y
    prev = None
    for row in rows:
        y = row[0]
        if prev is not None:
            dep = k["m1ntotl1ep00"][y] + k["m1ntotl1ens0"][y]
            row[6] = dep / ((row[1] + prev[1]) / 2)
            # chained Törnqvist quantity index of the ICT aggregate
            we = (row[12] / row[1] + prev[12] / prev[1]) / 2
            dq = we * math.log(row[9] / prev[9]) + (1 - we) * math.log(row[10] / prev[10])
            row[7] = prev[7] * math.exp(dq)
        else:
            row[7] = 1.0
        prev = row
    # implied ICT price relative to the GDP deflator, normalised to 1 in 2017
    for row in rows:
        row[8] = row[1] / row[7]
    base = next(r for r in rows if r[0] == 2017)
    base_q, base_p = base[7], base[8] / n["A191RD"][2017]
    for row in rows:
        row[8] = row[8] / n["A191RD"][row[0]] / base_p
        row[7] = row[7] / base_q
    write_csv(
        "us-ict-capital.csv",
        {"title": "US ICT capital: information processing equipment and software",
         "source": "US Bureau of Economic Analysis, Fixed Assets Accounts, Tables 2.1 (current-"
                   "cost net stock), 2.2 (quantity indexes) and 2.4 (current-cost depreciation), "
                   f"private fixed assets; flat file {BEA_FA}; series k1ntotl1ep00, k1ntotl1ens0, "
                   "k1ptotl1es00, m1ntotl1ep00, m1ntotl1ens0, m1ptotl1es00, kcntotl1ep00, "
                   "kcntotl1ens0, kcptotl1es00; GDP and its deflator from the NIPA (A191RC, "
                   "A191RD)",
         "licence": LICENCES["us"],
         "method": "ICT = information processing equipment (FA Table 2.1 line 4) + software "
                   "(line 78); its real stock is a chained Törnqvist aggregate of the two BEA "
                   "quantity indexes; the relative price is current cost / real stock divided by "
                   "the GDP deflator, 2017 = 1"},
        [("year", "calendar year (stocks at year end)"),
         ("ict_stock_nominal", "ICT net stock, millions of current dollars"),
         ("ict_share_of_private_assets", "ICT net stock / private fixed assets (current cost)"),
         ("ict_stock_to_gdp", "ICT net stock / GDP"),
         ("private_assets_to_gdp", "private fixed assets / GDP (current cost)"),
         ("private_assets_depreciation_rate", "current-cost depreciation / net stock, all "
                                              "private fixed assets"),
         ("ict_depreciation_rate", "ICT current-cost depreciation / average net stock"),
         ("ict_real_stock_index", "real ICT stock, 2017 = 1"),
         ("ict_relative_price", "price of ICT capital relative to the GDP deflator, 2017 = 1"),
         ("quantity_index_ipe", "BEA quantity index, information processing equipment, "
                                "2017 = 100"),
         ("quantity_index_software", "BEA quantity index, software, 2017 = 100"),
         ("quantity_index_private_assets", "BEA quantity index, private fixed assets, 2017 = 100"),
         ("stock_ipe_nominal", "net stock, information processing equipment, millions"),
         ("stock_software_nominal", "net stock, software, millions")],
        rows, manifest, ["bea-FixedAssets.txt", "bea-NipaDataA.txt"])


def process_pwt(manifest, args):
    path = fetch("pwt110.xlsx", PWT, manifest, *args)
    wb = Workbook(path)
    rows = wb.rows("Data")
    head = rows[0]
    col = {v: c for c, v in head.items()}
    want = ["labsh", "delta", "rnna", "rgdpna", "cn", "cgdpo", "csh_i", "pop", "emp", "avh",
            "hc", "irr"]
    out = []
    for r in sorted(rows):
        v = rows[r]
        if r == 0 or v.get(col["countrycode"]) not in COUNTRIES:
            continue
        get = {w: v.get(col[w]) if isinstance(v.get(col[w]), float) else None for w in want}
        if get["labsh"] is None and get["rgdpna"] is None:
            continue
        ky = get["rnna"] / get["rgdpna"] if get["rnna"] and get["rgdpna"] else None
        kyc = get["cn"] / get["cgdpo"] if get["cn"] and get["cgdpo"] else None
        gpc = get["rgdpna"] / get["pop"] if get["rgdpna"] and get["pop"] else None
        gpw = get["rgdpna"] / get["emp"] if get["rgdpna"] and get["emp"] else None
        out.append([v[col["countrycode"]], int(v[col["year"]]), get["labsh"], get["delta"], ky,
                    kyc, get["csh_i"], gpc, gpw, get["pop"], get["emp"], get["avh"], get["hc"],
                    get["irr"]])
    write_csv(
        "pwt-11.csv",
        {"title": "Penn World Table 11.0, selected variables for five economies",
         "source": "Feenstra, Inklaar & Timmer (2015), Penn World Table version 11.0, "
                   "Groningen Growth and Development Centre, doi:10.34894/FABVLR "
                   "(file pwt110.xlsx)",
         "licence": LICENCES["pwt"]},
        [("country", "ISO 3166 alpha-3"), ("year", "calendar year"),
         ("labsh", "share of labour compensation in GDP at current national prices"),
         ("delta", "average depreciation rate of the capital stock"),
         ("capital_output_real", "rnna / rgdpna: capital stock / GDP at constant 2021 national "
                                 "prices"),
         ("capital_output_current", "cn / cgdpo: capital stock / output at current PPPs"),
         ("investment_share", "csh_i: share of gross capital formation at current PPPs"),
         ("gdp_per_capita_real", "rgdpna / pop: real GDP per person, constant national prices "
                                 "(millions of 2021 USD per million people)"),
         ("gdp_per_worker_real", "rgdpna / emp: real GDP per person engaged, constant national "
                                 "prices"),
         ("pop", "population, millions"), ("emp", "persons engaged, millions"),
         ("avh", "average annual hours worked by persons engaged"),
         ("hc", "human capital index"),
         ("irr", "real internal rate of return on capital")],
        out, manifest, ["pwt110.xlsx"])


def process_ilo(manifest, args):
    out = []
    for c in COUNTRIES:
        path = fetch(f"ilo-LAP_2GDP_NOC_RT_A-{c}.csv", ILO.format(c), manifest, *args, pause=0.5)
        with open(path, newline="") as f:
            for r in csv.DictReader(f):
                out.append([c, int(r["time"]), float(r["obs_value"]) / 100, r["obs_status"]])
    out.sort()
    write_csv(
        "ilo-labour-income-share.csv",
        {"title": "Labour income share as a percent of GDP (SDG indicator 10.4.1)",
         "source": "International Labour Organization, ILOSTAT, indicator LAP_2GDP_NOC_RT_A "
                   "(ILO modelled estimates), via the ILOSTAT API "
                   "https://rplumber.ilo.org/data/indicator/",
         "licence": LICENCES["ilo"],
         "notes": "includes an imputed labour income of the self-employed; observations with "
                  "status I are imputed or projected by the ILO model"},
        [("country", "ISO 3166 alpha-3"), ("year", "calendar year"),
         ("labour_income_share", "labour income share of GDP (share)"),
         ("status", "ILOSTAT observation status")],
        out, manifest, [f"ilo-LAP_2GDP_NOC_RT_A-{c}.csv" for c in COUNTRIES])


def process_eurostat(manifest, args):
    path = fetch("eurostat-une_rt_a.csv", EUROSTAT, manifest, *args)
    out = []
    with open(path, newline="") as f:
        for r in csv.DictReader(f):
            if r["OBS_VALUE"]:
                out.append([r["geo"], int(r["TIME_PERIOD"]), float(r["OBS_VALUE"]) / 100,
                            r["OBS_FLAG"]])
    out.sort()
    write_csv(
        "eurostat-unemployment.csv",
        {"title": "Unemployment rate, 15–74, annual (EU Labour Force Survey)",
         "source": "Eurostat, dataset une_rt_a (unit PC_ACT, age Y15-74, sex T), SDMX API "
                   f"{EUROSTAT}",
         "licence": LICENCES["eurostat"]},
        [("geo", "Eurostat geo code"), ("year", "calendar year"),
         ("unemployment_rate", "unemployed / labour force"), ("flag", "Eurostat flag")],
        out, manifest, ["eurostat-une_rt_a.csv"])


def process_oecd(manifest, args):
    path = fetch("oecd-ialfs-une.csv", OECD, manifest, *args)
    out = []
    with open(path, newline="") as f:
        for r in csv.DictReader(f):
            if r["OBS_VALUE"]:
                out.append([r["REF_AREA"], int(r["TIME_PERIOD"]), float(r["OBS_VALUE"]) / 100])
    out.sort()
    write_csv(
        "oecd-unemployment.csv",
        {"title": "Harmonised unemployment rate, 15+, annual",
         "source": "OECD Data Explorer, Infra-annual labour statistics, dataflow "
                   "OECD.SDD.TPS:DSD_LFS@DF_IALFS_UNE_M (annual frequency), SDMX API "
                   "https://sdmx.oecd.org/public/rest/",
         "licence": LICENCES["oecd"]},
        [("country", "ISO 3166 alpha-3"), ("year", "calendar year"),
         ("unemployment_rate", "unemployed / labour force, calendar and seasonally adjusted")],
        out, manifest, ["oecd-ialfs-une.csv"])


def process_uk(manifest, args):
    path = fetch("boe-millennium-v3.1.xlsx", BOE, manifest, *args)
    wb = Workbook(path)
    a1 = by_year(wb.rows("A1. Headline series"), first_row=7)
    a48 = by_year(wb.rows("A48. Real Earnings "), first_row=5)
    nni = fetch("clark-england-nni-2015.xlsx", CLARK_NNI, manifest, *args)
    cl = by_year(Workbook(nni).rows("Annual"), first_row=2)

    def num(row, c):
        v = row.get(c) if row else None
        return v if isinstance(v, float) else None

    out = []
    for y in range(1700, 1914):
        r, w, c = a1.get(y), a48.get(y), cl.get(y)
        gdp, emp = num(r, 1), num(r, 26)
        wage_inc, cap_inc, nni_v = num(c, 8), num(c, 12), num(c, 14)
        out.append([
            y, gdp, num(r, 24), emp, (gdp / emp) if gdp and emp else None, num(r, 27),
            num(r, 29), num(r, 33), num(r, 42), num(w, 21), num(w, 22), num(w, 23),
            (wage_inc / (wage_inc + cap_inc)) if wage_inc and cap_inc else None,
            (wage_inc / nni_v) if wage_inc and nni_v else None])
    write_csv(
        "uk-industrial-revolution.csv",
        {"title": "Britain 1700–1913: output, employment, capital, real wages, labour share",
         "source": "Bank of England, A millennium of macroeconomic data, version 3.1 (Thomas & "
                   f"Dimsdale 2017), {BOE}: sheets A1 (headline series) and A48 (real earnings)\n"
                   "Clark, G. (2010), The macroeconomic aggregates for England, 1209–2008, "
                   "Research in Economic History 27: 51–140; data file 'England NNI - Clark - "
                   f"2015.xlsx', {CLARK_NNI}",
         "licence": LICENCES["boe"] + "\n" + LICENCES["clark"],
         "notes": "BoE series are for GB (England before 1700 splices); Clark's aggregates are "
                  "for England; Clark's 'All Capital Income' includes land rents, house rents and "
                  "other capital income"},
        [("year", "calendar year"),
         ("gdp_real", "real UK GDP at market prices, £mn 2013 prices (A1 col. B)"),
         ("population", "population GB+NI, thousands (A1)"),
         ("employment", "employment, thousands (A1)"),
         ("output_per_worker", "gdp_real / employment"),
         ("unemployment_rate", "unemployment rate, percent (A1; estimates before 1855 are "
                               "rough)"),
         ("capital_services", "capital services, whole economy, £mn 2013 prices (A1)"),
         ("labour_share_boe", "labour share of GDP excluding rents (A1, from 1855)"),
         ("real_wage_boe", "real consumption earnings, BoE preferred series, 1900 = 100 (A1/A48)"),
         ("real_wage_clark", "real consumption earnings, Clark (2009, 2014), England (A48)"),
         ("real_wage_feinstein", "real earnings, Feinstein (1998), GB, 1835 = 100 (A48)"),
         ("real_wage_feinstein_allen", "Feinstein (1998) wages deflated with Allen (2007) "
                                       "prices, GB, 1835 = 100 (A48)"),
         ("wage_share_clark", "Clark: wage income / (wage income + all capital income), "
                              "England"),
         ("wage_share_nni_clark", "Clark: wage income / net national income (incl. indirect "
                                  "taxes), England")],
        out, manifest, ["boe-millennium-v3.1.xlsx", "clark-england-nni-2015.xlsx"])


def process_diffusion(manifest, args):
    path = fetch("owid-technology-adoption-us.csv", OWID_DIFFUSION, manifest, *args)
    out = []
    with open(path, newline="") as f:
        r = csv.reader(f)
        next(r)
        for ent, year, val in r:
            if val:
                out.append([ent, int(year), float(val) / 100])
    out.sort()
    write_csv(
        "technology-diffusion-us.csv",
        {"title": "Technology adoption by US households (share of households or of the relevant "
                  "base)",
         "source": "Our World in Data, 'Technology adoption by households in the United States' "
                   f"({OWID_DIFFUSION}), based on Comin & Hobijn (2004), 'Cross-country "
                   "technology adoption: making the theories face the facts', Journal of Monetary "
                   "Economics 51(1): 39–83, and other sources listed by Our World in Data",
         "licence": LICENCES["owid"]},
        [("technology", "technology"), ("year", "calendar year"),
         ("adoption_share", "adoption share (0–1)")],
        out, manifest, ["owid-technology-adoption-us.csv"])


def main(argv):
    refresh = "--refresh" in argv
    offline = "--offline" in argv
    args = (refresh, offline)
    RAW.mkdir(parents=True, exist_ok=True)
    manifest = load_manifest()
    bls = process_us_labour(manifest, args)
    process_us_wages(manifest, args, bls)
    process_us_accounts(manifest, args, bls)
    process_pwt(manifest, args)
    process_ilo(manifest, args)
    process_eurostat(manifest, args)
    process_oecd(manifest, args)
    process_uk(manifest, args)
    process_diffusion(manifest, args)


if __name__ == "__main__":
    main(sys.argv[1:])
