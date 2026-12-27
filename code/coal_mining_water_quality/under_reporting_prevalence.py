# ============================================================
# Script: under_reporting_prevalence.py
# Purpose: How common is failure to self-report among community water systems
#          (CWS)? Numbers quoted on the Brattle talk slide "How common is
#          under-reporting?" -- shares of CWS and households they serve
# Inputs:  clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet
#            (CWS x year x MR/MCL cells, enforcement_mr_mcl_national.r)
#          Z:/ek559/sdwa_violations SDWA_PUB_WATER_SYSTEMS.csv (years active,
#            population served)
#          Z:/ek559/sdwa_violations SDWA_VIOLATIONS_ENFORCEMENT.parquet (2023)
# Outputs: none (prints the shares)
# Author: EK  Date: 2026-12-22
# ------------------------------------------------------------
# A CWS is active in year y if first reported to SDWIS by y and not
# deactivated before y. A CWS under-reports in y if SDWIS holds a monitoring
# and reporting (MR) violation, for any contaminant, starting in y.
# Households: SDWIS keeps only each system's latest population, so historical
# totals are too high (331M people in 1985). The population SHARE served by
# under-reporting CWS is therefore applied to Census households x the 85% of
# households served by a CWS. 2023 is the last complete year in the download.
# CWS status is the system's latest classification in SDWIS.
# ============================================================
from pathlib import Path
import pandas as pd

ROOT = Path(__file__).resolve().parents[2]
SDWIS = ROOT.parent / "sdwa_violations/SDWA_latest_downloads/SDWA_PUB_WATER_SYSTEMS.csv"
CELLS = ROOT / "clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet"
VIOLATIONS = SDWIS.parent / "SDWA_VIOLATIONS_ENFORCEMENT.parquet"
START, END, MODERN = 1985, 2005, 2023
CWS_COVERAGE = 0.85  # share of US households served by a CWS (as in the talk)
# US households, thousands: Census CPS via FRED series TTLHH
HOUSEHOLDS = dict(zip(range(1985, 2006), [
    86789, 88458, 89479, 91124, 92830, 93347, 94312, 95669, 96426, 97107, 98990,
    99627, 101018, 102528, 103874, 104705, 108209, 109297, 111278, 112000, 113343]))
HOUSEHOLDS[2023] = 131434

pws = pd.read_csv(SDWIS, dtype=str, usecols=[
    "PWSID", "PWS_TYPE_CODE", "FIRST_REPORTED_DATE", "PWS_DEACTIVATION_DATE",
    "POPULATION_SERVED_COUNT"])
pws = pws[pws["PWS_TYPE_CODE"] == "CWS"]
assert pws["PWSID"].is_unique
pws["first"] = pws["FIRST_REPORTED_DATE"].str[-4:].astype(int)
pws["pop"] = pd.to_numeric(pws["POPULATION_SERVED_COUNT"])
pws["last"] = pd.to_numeric(pws["PWS_DEACTIVATION_DATE"].str[-4:]).fillna(9999).astype(int)

panel = pd.concat([pws.loc[(pws["first"] <= y) & (pws["last"] >= y), ["PWSID"]].assign(year=y)
                   for y in range(START, END + 1)], ignore_index=True)
cells = pd.read_parquet(CELLS, engine="pyarrow", columns=["PWSID", "year", "violation_category"])
for cat in ["MR", "MCL"]:
    hit = cells.loc[cells["violation_category"] == cat, ["PWSID", "year"]].assign(**{cat: 1})
    panel = panel.merge(hit, on=["PWSID", "year"], how="left", validate="1:1")
panel[["MR", "MCL"]] = panel[["MR", "MCL"]].fillna(0)

by_year = panel.groupby("year").agg(cws=("PWSID", "size"), mr=("MR", "mean"), mcl=("MCL", "mean"))
print((by_year.assign(mr=100 * by_year["mr"], mcl=100 * by_year["mcl"])).round(1).to_string())
for a, b in [(START, END), (1991, END), (1993, END)]:
    s = panel[panel["year"].between(a, b)]
    ever = s.groupby("PWSID")["MR"].max()
    print(f"{a}-{b}: {len(s):,} CWS-years, {len(ever):,} CWS | MR {100*s['MR'].mean():.1f}% of CWS-years, "
          f"MCL {100*s['MCL'].mean():.1f}% | ever MR {100*ever.mean():.1f}% of CWS")

# ── Households served by under-reporting CWS ─────────────────────────────────
v = pd.read_parquet(VIOLATIONS, engine="pyarrow", filters=[("VIOLATION_CATEGORY_CODE", "==", "MR")],
                    columns=["PWSID", "NON_COMPL_PER_BEGIN_DATE", "COMPL_PER_BEGIN_DATE"])
begin = v["NON_COMPL_PER_BEGIN_DATE"].replace("", None).fillna(v["COMPL_PER_BEGIN_DATE"])
mr_modern = set(v.loc[begin.str[-4:] == str(MODERN), "PWSID"])
modern = pws[(pws["first"] <= MODERN) & (pws["last"] >= MODERN)].assign(year=MODERN)
modern["MR"] = modern["PWSID"].isin(mr_modern).astype(int)
hh = pd.concat([panel.merge(pws[["PWSID", "pop"]], on="PWSID", validate="m:1"), modern])
hh["mr_pop"] = hh["MR"] * hh["pop"]
g = hh.groupby("year").agg(mr_cws=("MR", "mean"), pop=("pop", "sum"), mr_pop=("mr_pop", "sum"))
g["share"] = g["mr_pop"] / g["pop"]
g["hh_m"] = g["share"] * CWS_COVERAGE * g.index.map(HOUSEHOLDS) / 1000
print(g.assign(mr_cws=100 * g["mr_cws"], share=100 * g["share"])[["mr_cws", "share", "hh_m"]].round(1).to_string())
sample = g.loc[START:END]
total_hh = CWS_COVERAGE * sum(HOUSEHOLDS[y] for y in range(START, END + 1)) / 1000
print(f"{START}-{END} average year: {sample['hh_m'].mean():.1f}M households, "
      f"{100 * sample['hh_m'].sum() / total_hh:.1f}% of households served by a CWS")
late = g.loc[1991:END]
print(f"1991-{END} average year: {late['hh_m'].mean():.1f}M households")
m = g.loc[MODERN]
print(f"{MODERN}: {m['hh_m']:.1f}M households, {100 * m['share']:.1f}%; "
      f"from SDWIS population / 2.51 people per household: {m['mr_pop'] / 2.51e6:.1f}M")
