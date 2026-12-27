# ============================================================
# Script: build_county_bhx_sulfur.py
# Purpose: Borehole-disjoint county sulfur instrument. The county
#          non-upstream sulfur in county_nonup_instruments.parquet shares
#          most of its coal samples with the upstream sulfur instrument
#          (20 km buffers straddle watershed borders). Here a coal sample
#          counts toward a county watershed's sulfur only if it is NOT within
#          20 km of any watershed excluded from that utility-year's county
#          set (intake watersheds + excluded upstream watersheds, which
#          contain every watershed behind the upstream instrument). Watersheds
#          left with no sample enter as 0 (sulfur_mean0 rule).
# Inputs:
#   clean_data/county_huc12_overlay.parquet        (from build_county_nonup_instruments.py)
#   clean_data/huc_sulfur_county.parquet           (cross-check)
#   clean_data/cws_data/county_nonup_instruments.parquet (cross-check)
#   clean_data/cws_data/step_instruments.parquet, huc_step_distance.parquet,
#   clean_data/huc_coal_charac_geom_match.csv, coal_huc_prod.csv
#   raw_data/coal_qual/CQ*.CSV (read only)
#   Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/*.shp
#   Z:/ek559/water_instrument/cws_intake_hucs/PWS_Loctations_HUC12_A_I_2022Q2.xlsx
#   Z:/ek559/sdwa_violations/SDWA_latest_downloads/SDWA_{FACILITIES,PUB_WATER_SYSTEMS}.csv
# Outputs (new):
#   clean_data/huc_borehole_county.parquet         (huc12 x coal sample within 20 km)
#   clean_data/cws_data/county_nonup_bhx_sulfur.parquet
# Author: EK  Date: 2026-12-21
# ============================================================

import pandas as pd
import numpy as np
import geopandas as gpd
import pyogrio
from shapely.geometry import Point
from pathlib import Path
from collections import deque

ROOT = Path("Z:/ek559/mining_wq")
HUC_SHP = "Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/WBD_HUC12_CONUS_pulled10262020.shp"
INTAKE_XL = "Z:/ek559/water_instrument/cws_intake_hucs/PWS_Loctations_HUC12_A_I_2022Q2.xlsx"
SDWA = Path("Z:/ek559/sdwa_violations/SDWA_latest_downloads")
H2B_PQ = ROOT / "clean_data/huc_borehole_county.parquet"
OUT_PATH = ROOT / "clean_data/cws_data/county_nonup_bhx_sulfur.parquet"
CRS_AREA = "EPSG:5070"

for p in (H2B_PQ, OUT_PATH):
    if p.exists():
        print(f"NOTE: {p} already exists")

# ── Network ──────────────────────────────────────────────────────────────
net = pyogrio.read_dataframe(HUC_SHP, columns=["huc12", "tohuc"], read_geometry=False)
net["huc12"] = net["huc12"].astype(str).str.strip()
net["tohuc"] = net["tohuc"].astype(str).str.strip()
all_hucs = set(net["huc12"])
upstream_map = {}
for h, t in zip(net["huc12"], net["tohuc"]):
    if t in all_hucs:
        upstream_map.setdefault(t, []).append(h)

def ancestors(h, max_depth=None):
    seen = {h: 0}
    q = deque([h])
    while q:
        cur = q.popleft()
        if max_depth is not None and seen[cur] >= max_depth:
            continue
        for p in upstream_map.get(cur, []):
            if p not in seen:
                seen[p] = seen[cur] + 1
                q.append(p)
    return set(seen) - {h}

# ── Intake linkage (identical rule to build_county_nonup_instruments.py) ─
huc_csv = pd.read_csv(ROOT / "clean_data/huc_coal_charac_geom_match.csv", dtype={"huc12": str})
mine_hucs = set(huc_csv.loc[huc_csv["minehuc"] == "mine", "huc12"]) & all_hucs
pws = pd.read_csv(SDWA / "SDWA_PUB_WATER_SYSTEMS.csv", usecols=["PWSID", "PWS_TYPE_CODE"], low_memory=False)
cws = set(pws.loc[pws["PWS_TYPE_CODE"] == "CWS", "PWSID"])
it = pd.read_excel(INTAKE_XL, dtype={"HUC_12": str, "FACILITY_ID": str})[
    ["HUC_12", "PWSID", "FACILITY_ID"]].rename(columns={"HUC_12": "huc12"}).drop_duplicates()
it["huc12"] = it["huc12"].astype(str).str.strip()
it = it[it["PWSID"].isin(cws)]
fac = pd.read_csv(SDWA / "SDWA_FACILITIES.csv", low_memory=False,
                  usecols=["PWSID", "FACILITY_ID", "FACILITY_DEACTIVATION_DATE"]).merge(it, on=["PWSID", "FACILITY_ID"])
fac["FACILITY_DEACTIVATION_DATE"] = pd.to_datetime(fac["FACILITY_DEACTIVATION_DATE"], errors="coerce")
fac = fac[(fac["FACILITY_DEACTIVATION_DATE"] >= "1983-01-01") | fac["FACILITY_DEACTIVATION_DATE"].isna()].drop_duplicates()
fac["year_deactivated"] = fac["FACILITY_DEACTIVATION_DATE"].dt.year
fy = fac.merge(pd.DataFrame({"year": list(range(1983, 2025))}), how="cross")
fy = fy[~(fy["year_deactivated"] < fy["year"])]
intake_link = fy[["PWSID", "huc12", "year"]].drop_duplicates()
intake_link = intake_link[~intake_link["PWSID"].isin(set(intake_link.loc[intake_link["huc12"].isin(mine_hucs), "PWSID"]))]
intake_link = intake_link[(intake_link["year"] >= 1985) & (intake_link["year"] <= 2005)]
intake_link = intake_link[intake_link["PWSID"] != "WV3303401"]
step = pd.read_parquet(ROOT / "clean_data/cws_data/step_instruments.parquet", engine="pyarrow")
sample_pwsids = set(step.loc[(step["arm"] == "main") & (step["k"] == 2) & (step["n_mine_hucs_linked"] >= 1), "PWSID"])
intake_link = intake_link[intake_link["PWSID"].isin(sample_pwsids) & intake_link["huc12"].isin(all_hucs)]
intake_hucs_all = set(intake_link["huc12"])
print(f"Intake link: {len(intake_link):,} rows, {intake_link['PWSID'].nunique()} PWSIDs, {len(intake_hucs_all)} intake HUCs")

ov = pd.read_parquet(ROOT / "clean_data/county_huc12_overlay.parquet", engine="pyarrow")
huc_to_fips = ov[ov["stage"] == "A"].groupby("huc12")["FIPS"].apply(set).to_dict()
fips_to_hucs = ov[ov["stage"] == "B"].groupby("FIPS")["huc12"].apply(set).to_dict()
stage_b_hucs = set(ov.loc[ov["stage"] == "B", "huc12"])

anc2 = {h: ancestors(h, 2) for h in intake_hucs_all}
ancall = {h: ancestors(h, None) for h in intake_hucs_all}
need = stage_b_hucs | intake_hucs_all | set().union(*ancall.values())
print(f"HUCs needing a borehole match (county + intake + all upstream): {len(need):,}")

# ── Coal samples (same reads/filters as build_step_instruments.py) ──────
sd = pd.read_csv(ROOT / "raw_data/coal_qual/CQ2025101314323_sampledetails.CSV", nrows=7450)
sd.columns = sd.columns.str.replace(" ", "").str.lower()
ul = pd.read_csv(ROOT / "raw_data/coal_qual/CQ20251013152532_proximateultimate.CSV", nrows=7430)
ul.columns = ul.columns.str.replace(" ", "").str.lower()
sl = pd.merge(ul, sd, on="sampleid")
sl = sl[sl["sulfur"].notna()].reset_index(drop=True)
sl["bid"] = np.arange(len(sl), dtype="int64")
sulfur_of = sl["sulfur"].astype(float).values

# ── HUC x sample (within 20 km) crosswalk, cached ───────────────────────
if H2B_PQ.exists():
    h2b_df = pd.read_parquet(H2B_PQ, engine="pyarrow")
    if not need <= set(h2b_df["huc12"]):
        raise RuntimeError(f"{H2B_PQ} lacks needed HUCs — delete it deliberately and rerun.")
else:
    bh = gpd.GeoDataFrame(sl[["bid"]], geometry=[Point(xy) for xy in zip(sl["longitude"], sl["latitude"])],
                          crs="EPSG:4326").to_crs(CRS_AREA)
    bh["geometry"] = bh.buffer(20000)
    g = pyogrio.read_dataframe(HUC_SHP, columns=["huc12"])
    g["huc12"] = g["huc12"].astype(str).str.strip()
    g = g[g["huc12"].isin(need)].to_crs(CRS_AREA)
    print(f"Left CRS: {g.crs}  Right CRS: {bh.crs}")
    assert g.crs == bh.crs, "CRS mismatch — reproject before joining"
    j = pd.DataFrame(g.sjoin(bh, how="left", predicate="intersects"))[["huc12", "bid"]]
    j["bid"] = j["bid"].astype("Int64")
    h2b_df = j.drop_duplicates().reset_index(drop=True)
    h2b_df["huc12"] = h2b_df["huc12"].astype(str)
    print(h2b_df.dtypes)
    h2b_df.to_parquet(str(H2B_PQ), index=False, engine="pyarrow")
    print(f"Wrote {len(h2b_df):,} rows -> {H2B_PQ}")

h2b = h2b_df.dropna(subset=["bid"]).groupby("huc12")["bid"].apply(lambda s: frozenset(int(x) for x in s)).to_dict()

def huc_sulfur(h, drop):
    b = h2b.get(h, frozenset()) - drop
    return float(sulfur_of[list(b)].mean()) if b else 0.0

# Cross-check: with nothing dropped, reproduce huc_sulfur_county.sulfur_colocated
hs = pd.read_parquet(ROOT / "clean_data/huc_sulfur_county.parquet", engine="pyarrow")
d = max(abs(huc_sulfur(h, frozenset()) - s) for h, s in zip(hs["huc12"], hs["sulfur_colocated"]))
print(f"Cross-check (no samples dropped) vs huc_sulfur_county: max abs diff = {d:.10f}")
assert d < 1e-9

# Sample sets of excluded watersheds, per intake HUC
def bunion(hucs):
    return frozenset().union(*[h2b.get(x, frozenset()) for x in hucs]) if hucs else frozenset()
bx = {"k2": {h: bunion(anc2[h] | {h}) for h in intake_hucs_all},
      "allup": {h: bunion(ancall[h] | {h}) for h in intake_hucs_all}}
amap = {"k2": anc2, "allup": ancall}

# ── Aggregate ────────────────────────────────────────────────────────────
built = pd.read_parquet(ROOT / "clean_data/cws_data/county_nonup_instruments.parquet", engine="pyarrow")
built = built.set_index(["PWSID", "year", "excl"])
rows = []
max_s0_diff = 0.0
for (pwsid, yr), g in intake_link.groupby(["PWSID", "year"]):
    intakes = set(g["huc12"])
    fips = set().union(*[huc_to_fips.get(h, set()) for h in intakes])
    cand = set().union(*[fips_to_hucs.get(f, set()) for f in fips]) if fips else set()
    for excl in ("k2", "allup"):
        C = cand - intakes - set().union(*[amap[excl][h] for h in intakes])
        drop = frozenset().union(*[bx[excl][h] for h in intakes])
        s_all = np.array([huc_sulfur(h, frozenset()) for h in C])
        s_bhx = np.array([huc_sulfur(h, drop) for h in C])
        n_b_all = len(bunion(C)); n_b_bhx = len(bunion(C) - drop)
        # Consistency with the existing county instrument (same C set)
        max_s0_diff = max(max_s0_diff, abs((s_all.mean() if len(C) else 0.0)
                                           - built.loc[(pwsid, yr, excl), "sulfur_cnty_nonup_mean0"]))
        assert not (bunion(C) - drop) & drop
        rows.append({"PWSID": pwsid, "year": yr, "excl": excl,
                     "sulfur_cnty_bhx_mean0": float(s_bhx.mean()) if len(C) else 0.0,
                     "n_hucs_cnty_bhx_covered": int((s_bhx != 0).sum()),
                     "n_samples_cnty_all": n_b_all, "n_samples_cnty_bhx": n_b_bhx})
print(f"Rebuilt C sets reproduce existing county sulfur: max abs diff = {max_s0_diff:.10f}")
assert max_s0_diff < 1e-9

out = pd.DataFrame(rows)
out["PWSID"] = out["PWSID"].astype(str)
out["year"] = out["year"].astype("int64")
for c in ("n_hucs_cnty_bhx_covered", "n_samples_cnty_all", "n_samples_cnty_bhx"):
    out[c] = out[c].astype("int64")
assert not out.duplicated(["PWSID", "year", "excl"]).any()
print(out.dtypes)
for excl, g in out.groupby("excl"):
    print(f"  excl={excl}: {len(g):,} rows; share with bhx county sulfur > 0 = {(g['sulfur_cnty_bhx_mean0'] > 0).mean():.3f}; "
          f"samples kept {g['n_samples_cnty_bhx'].sum() / max(g['n_samples_cnty_all'].sum(), 1):.1%} of county samples")
if OUT_PATH.exists():
    print(f"WARNING: {OUT_PATH} already exists — overwriting")
out.to_parquet(str(OUT_PATH), index=False, engine="pyarrow")
res = pd.read_parquet(str(OUT_PATH), engine="pyarrow")
print(f"Written {len(res):,} rows x {res.shape[1]} columns to {OUT_PATH}")
