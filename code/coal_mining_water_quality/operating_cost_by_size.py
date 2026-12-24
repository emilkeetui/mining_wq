# ============================================================
# Script: operating_cost_by_size.py
# Purpose: Annual monitoring cost vs annual operating spending per utility,
#          by utility size, in 2025 dollars (Brattle talk appendix table)
# Inputs:  raw_data/sdwa_cws_pop/cwss_1995_database_x/1995CWSS_DB.accdb
#          raw_data/sdwa_cws_pop/cwss_2000_database_x/2000_CWSS_DB.mdb
#          clean_data/cws_data/k2_pop_earliest.parquet
#          clean_data/cpi_u_annual.csv
#          Z:/ek559/sdwa_violations SDWA_PUB_WATER_SYSTEMS.csv (source type)
# Outputs: output/sum/operating_cost_by_size_present.tex
# Author: EK  Date: 2026-12-23
# ------------------------------------------------------------
# Monitoring cost: same method and sample as self_reporting_cost_by_size.py
#   (CBO 1995, Table 2; assumes full compliance).
# Operating spending: survey-weighted median within size class, national sample.
#   1995 = total expenses x operating share (matches the survey's total
#   operating line, Q33A19). 2000 = employee + contractor + routine operating.
#   Debt service and capital are excluded in both. Utilities with zero or
#   missing operating spending are dropped.
# Deflator: CPI-U, 1995 for the 1995 survey, fiscal year-end year for 2000.
# ============================================================
from pathlib import Path
import numpy as np
import pandas as pd
import pyodbc

ROOT = Path(__file__).resolve().parents[2]
SURVEYS = ROOT / "raw_data/sdwa_cws_pop"
DB_1995 = SURVEYS / "cwss_1995_database_x/1995CWSS_DB.accdb"
DB_2000 = SURVEYS / "cwss_2000_database_x/2000_CWSS_DB.mdb"
SDWIS = ROOT.parent / "sdwa_violations/SDWA_latest_downloads/SDWA_PUB_WATER_SYSTEMS.csv"
OUT = ROOT / "output/sum/operating_cost_by_size_present.tex"

CPI_2025 = 321.943  # BLS CUUR0000SA0, 2025 annual average (October not published)
PEOPLE_PER_HOUSEHOLD = 2.6
# CBO size classes and monitoring cost per household (1992 $)
CBO_EDGES = [0, 100, 500, 1000, 3300, 10000, 25000, 50000, 100000, np.inf]
CBO_COST = [171, 45, 18, 8, 4, 2, 1, 1, 0.5]
# Coarser classes that both surveys and the CBO table can be mapped to
EDGES = [0, 100, 500, 3300, 10000, 50000, np.inf]
LABELS = ["100 or fewer", "101--500", "501--3,300", "3,301--10,000", "10,001--50,000", "Over 50,000"]
CLASS_1995 = {1: 0, 2: 1, 3: 2, 4: 2, 5: 3, 6: 4, 7: 5, 8: 5}
CLASS_2000 = {1: 0, 2: 1, 3: 2, 4: 3, 5: 4, 6: 5, 7: 5, 8: 5}

cpi = pd.read_csv(ROOT / "clean_data/cpi_u_annual.csv").set_index("year")["cpi_u"]


def query(db, sql):
    con = pyodbc.connect(f"DRIVER={{Microsoft Access Driver (*.mdb, *.accdb)}};DBQ={db};ReadOnly=1", readonly=True)
    rows = con.execute(sql)
    out = pd.DataFrame.from_records(rows.fetchall(), columns=[c[0] for c in rows.description])
    con.close()
    return out


def weighted_median(values, weights):
    order = np.argsort(values.to_numpy())
    v, w = values.to_numpy()[order], weights.to_numpy()[order]
    return np.interp(0.5, (np.cumsum(w) - w / 2) / w.sum(), v)


def class_medians(df):
    df = df[df["operating"] > 0]
    print("Utilities reporting operating spending, by class:", df.groupby("size_class").size().to_dict())
    return df.groupby("size_class")[["real", "weight"]].apply(lambda g: weighted_median(g["real"], g["weight"]))


# --- Operating spending, 1995 survey
s95 = query(DB_1995, "SELECT ID, FPOPSERV FROM [Derived Data Table #1]").merge(
    query(DB_1995, "SELECT ID, TOTEXP, OPEXPCT, FINWT FROM [Derived Data Table #2]"), on="ID", validate="1:1")
s95["size_class"] = s95["FPOPSERV"].astype(int).map(CLASS_1995)
s95["operating"] = s95["TOTEXP"].astype(float) * s95["OPEXPCT"].astype(float)
s95["weight"] = s95["FINWT"].astype(float)
s95["real"] = s95["operating"] * CPI_2025 / cpi[1995]

# --- Operating spending, 2000 survey (missing if any component is missing)
s00 = query(DB_2000, "SELECT WaterSystemKey, popserv, Weight, FinancialInformationEndDate FROM tblWaterSystem")
expense = query(DB_2000, "SELECT WaterSystemKey, ExpenseTypeKey, Amount FROM tblWaterSystemExpense WHERE ExpenseTypeKey <= 3")
expense["Amount"] = expense["Amount"].astype(float)
expense = expense.set_index(["WaterSystemKey", "ExpenseTypeKey"])["Amount"].unstack()
s00 = s00.merge(expense.sum(axis=1, skipna=False).rename("operating"),
                left_on="WaterSystemKey", right_index=True, how="left")
s00["size_class"] = s00["popserv"].astype(int).map(CLASS_2000)
s00["weight"] = s00["Weight"].astype(float)
fiscal_year = pd.to_datetime(s00["FinancialInformationEndDate"]).dt.year.fillna(2000).astype(int)
s00["real"] = s00["operating"] * CPI_2025 / fiscal_year.map(cpi)

# --- Monitoring cost, utilities downstream of mines
pop = pd.read_parquet(ROOT / "clean_data/cws_data/k2_pop_earliest.parquet", engine="pyarrow")
pop["PWSID"] = pop["PWSID"].astype(str)
pop = pop[pop["source"].isin(["SYR2", "CWSS2006"])]
src = pd.read_csv(SDWIS, usecols=["PWSID", "PRIMARY_SOURCE_CODE"], dtype=str).drop_duplicates("PWSID")
pop = pop.merge(src, on="PWSID", how="left", validate="1:1")
cbo_class = pd.cut(pop["pop_reported"], CBO_EDGES, labels=False)
hh_cost = cbo_class.map(dict(enumerate(CBO_COST)))
surface = pop["PRIMARY_SOURCE_CODE"].str[:2].isin(["SW", "GU"])
hh_cost[surface & (cbo_class == 3)] = 9  # CBO surface-water value, 1,001-3,300
median_pop = pop["pop_reported"].groupby(cbo_class).transform("median")
pop["monitoring"] = hh_cost * median_pop / PEOPLE_PER_HOUSEHOLD * CPI_2025 / cpi[1992]
pop["size_class"] = pd.cut(pop["pop_reported"], EDGES, labels=False)

tab = pop.groupby("size_class")["monitoring"].agg(["size", "mean"])
tab["op95"], tab["op00"] = class_medians(s95), class_medians(s00)
tab["share"] = 100 * tab["size"] / len(pop)
tab["pct95"], tab["pct00"] = 100 * tab["mean"] / tab["op95"], 100 * tab["mean"] / tab["op00"]
assert len(tab) == 6 and tab.notna().all().all()
print(f"{len(pop)} utilities in the monitoring sample")
print(tab.round(1).to_string())


def pad(x, widest):
    """Pad with invisible leading characters so centred numbers stay digit-aligned."""
    lead = widest[:len(widest) - len(x)]
    return (r"\phantom{" + lead + "}" if lead else "") + x


money = lambda x, widest: pad(f"{round(x, -2):,.0f}", widest)
pct = lambda x: pad(f"{x:.1f}", "000.0")
body = [" & ".join([LABELS[i], pct(r["share"]), money(r["mean"], "00,000"), money(r["op95"], "00,000,000"),
                    money(r["op00"], "00,000,000"), pct(r["pct95"]), pct(r["pct00"])]) + r" \\"
        for i, r in tab.iterrows()]
notes = (r"\textit{Notes:} 2025 dollars. Monitoring cost is the average annual cost of required water quality "
         r"monitoring per utility, 1993--2005, assuming full compliance, for utilities downstream of coal mines; "
         r"it can exceed what the smallest utilities actually spend. Operating spending is the national median "
         r"among utilities of each size that report operating spending, and excludes debt service and capital; the 1995 figures include depreciation. "
         r"Author's calculation from Congressional Budget Office (1995) and the EPA Community Water System "
         r"Surveys of 1995 and 2000. Monitoring costs for utilities serving over 25,000 people are imprecise.")
lines = [
    "% Generated by code/coal_mining_water_quality/operating_cost_by_size.py",
    r"\begin{table}[htbp]", r"\centering",
    r"\caption{\label{tab:operating_cost_by_size} Annual monitoring cost and operating spending by utility size}",
    r"\small",
    r"\begin{tabular}{l*{6}{c}}", r"\toprule",
    r" & \textbf{Share of} & \textbf{Monitoring} & \multicolumn{2}{c}{\textbf{Median operating}} & \multicolumn{2}{c}{\textbf{Monitoring as \%}} \\",
    r" & \textbf{utilities} & \textbf{cost per} & \multicolumn{2}{c}{\textbf{spending per year (\$)}} & \multicolumn{2}{c}{\textbf{of operating}} \\",
    r"\cmidrule(lr){4-5} \cmidrule(lr){6-7}",
    r"\textbf{People served} & \textbf{(\%)} & \textbf{year (\$)} & \textbf{1995} & \textbf{2000} & \textbf{1995} & \textbf{2000} \\",
    r"\midrule", *body, r"\bottomrule", r"\end{tabular}", r"\par\smallskip",
    r"\begin{minipage}{14cm}\scriptsize\raggedright " + notes + r"\end{minipage}",
    r"\end{table}"]
if OUT.exists():
    print(f"WARNING: {OUT} already exists -- overwriting")
OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
print("\n".join(lines))
