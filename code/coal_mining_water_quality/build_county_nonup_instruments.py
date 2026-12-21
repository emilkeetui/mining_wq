# ============================================================
# Script: build_county_nonup_instruments.py
# Purpose: PWSID x year x excl exposure to coal mines in the utility's intake
#          COUNTIES that are NOT hydrologically upstream of the intake
#          (exogeneity placebo for the k2 2SLS). C_pt = every HUC12 that
#          intersects an intake county, minus the intake HUC12s, minus the
#          excluded upstream set (excl="k2": ancestors within 2 flow steps;
#          excl="allup": all ancestors at any depth). Downstream and lateral
#          HUC12s stay in C_pt.
# Inputs:
#   raw_data/county_boundaries_1990/data_EPSG_4326/co1990p020.shp (read only)
#   Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/*.shp
#   clean_data/cws_data/step_instruments.parquet   (sample PWSIDs)
#   clean_data/coal_huc_prod.csv, clean_data/huc_coal_charac_geom_match.csv
#   clean_data/huc_sulfur_extended.parquet         (cross-check only)
#   raw_data/coal_qual/CQ*.CSV
#   Z:/ek559/water_instrument/cws_intake_hucs/PWS_Loctations_HUC12_A_I_2022Q2.xlsx
#   Z:/ek559/sdwa_violations/SDWA_latest_downloads/SDWA_FACILITIES.csv
#   Z:/ek559/sdwa_violations/SDWA_latest_downloads/SDWA_PUB_WATER_SYSTEMS.csv
# Outputs (all new; none overwritten):
#   clean_data/county_huc12_overlay.parquet
#   clean_data/huc_sulfur_county.parquet
#   clean_data/cws_data/county_nonup_instruments.parquet
# Author: EK  Date: 2026-12-21
# ============================================================

import pandas as pd
import geopandas as gpd
import shapely
from shapely.geometry import Point
import numpy as np
from pathlib import Path
from collections import deque

ROOT      = Path("Z:/ek559/mining_wq")
HUC_SHP   = Path("Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/WBD_HUC12_CONUS_pulled10262020.shp")
CNTY_SHP  = ROOT / "raw_data/county_boundaries_1990/data_EPSG_4326/co1990p020.shp"
HUC_CSV   = ROOT / "clean_data/huc_coal_charac_geom_match.csv"
PROD_CSV  = ROOT / "clean_data/coal_huc_prod.csv"
STEP_PQ   = ROOT / "clean_data/cws_data/step_instruments.parquet"
SULFUR_EXT_PQ = ROOT / "clean_data/huc_sulfur_extended.parquet"
INTAKE_XL = Path("Z:/ek559/water_instrument/cws_intake_hucs/PWS_Loctations_HUC12_A_I_2022Q2.xlsx")
SDWA_DIR  = Path("Z:/ek559/sdwa_violations/SDWA_latest_downloads")
OVERLAY_PQ   = ROOT / "clean_data/county_huc12_overlay.parquet"
SULFUR_CNTY_PQ = ROOT / "clean_data/huc_sulfur_county.parquet"
OUT_PATH  = ROOT / "clean_data/cws_data/county_nonup_instruments.parquet"
MIN_SHARE = 0.01   # overlap must be >= 1% of the HUC12's area
CRS_AREA  = "EPSG:5070"

for p in (OVERLAY_PQ, SULFUR_CNTY_PQ, OUT_PATH):
    if p.exists():
        print(f"NOTE: {p} already exists")

# ── Network ──────────────────────────────────────────────────────────────
print("Reading HUC network attrs and geometry (once)...")
huc_gdf = gpd.read_file(str(HUC_SHP), columns=["huc12", "tohuc"])
huc_gdf["huc12"] = huc_gdf["huc12"].astype(str).str.strip()
huc_gdf["tohuc"] = huc_gdf["tohuc"].astype(str).str.strip()
all_hucs = set(huc_gdf["huc12"])
tohuc_map = dict(zip(huc_gdf["huc12"], huc_gdf["tohuc"]))
upstream_map = {}
for h, to in tohuc_map.items():
    if to in all_hucs:
        upstream_map.setdefault(to, []).append(h)
print(f"  HUC12 polygons: {len(huc_gdf):,}")

def ancestors(h, max_depth=None):
    seen = {h: 0}
    q = deque([h])
    while q:
        cur = q.popleft()
        d = seen[cur]
        if max_depth is not None and d >= max_depth:
            continue
        for parent in upstream_map.get(cur, []):
            if parent not in seen:
                seen[parent] = d + 1
                q.append(parent)
    return set(seen) - {h}

huc_csv = pd.read_csv(HUC_CSV, dtype={"huc12": str, "fromhuc": str, "tohuc": str})
mine_hucs = set(huc_csv.loc[huc_csv["minehuc"] == "mine", "huc12"].unique()) & all_hucs

coal_prod = pd.read_csv(PROD_CSV, dtype={"huc12": str})
coal_prod["year"] = coal_prod["year"].astype("int64")

# ── Sample PWSIDs: main arm, k=2, >=1 mine HUC linked ───────────────────
step = pd.read_parquet(STEP_PQ, engine="pyarrow")
sample_pwsids = set(step.loc[(step["arm"] == "main") & (step["k"] == 2)
                             & (step["n_mine_hucs_linked"] >= 1), "PWSID"].unique())
print(f"Sample PWSIDs (main, k=2, n_mine_hucs_linked>=1): {len(sample_pwsids):,}")

# ── Intake linkage (rule of build_step_instruments.py:155-189, no candidate filter)
print("\nBuilding PWSID x huc12 x year intake linkage...")
pws_type = pd.read_csv(SDWA_DIR / "SDWA_PUB_WATER_SYSTEMS.csv", low_memory=False,
                       usecols=["PWSID", "PWS_TYPE_CODE"])
cws_pwsids = set(pws_type.loc[pws_type["PWS_TYPE_CODE"] == "CWS", "PWSID"].unique())
intake = pd.read_excel(INTAKE_XL, dtype={"HUC_12": str, "FACILITY_ID": str})[
    ["HUC_12", "PWSID", "FACILITY_ID"]].rename(columns={"HUC_12": "huc12"}).drop_duplicates()
intake["huc12"] = intake["huc12"].astype(str).str.strip()
intake = intake[intake["PWSID"].isin(cws_pwsids)]
facility = pd.read_csv(SDWA_DIR / "SDWA_FACILITIES.csv", low_memory=False,
                       usecols=["PWSID", "FACILITY_ID", "FACILITY_DEACTIVATION_DATE"])
facility = facility.merge(intake, on=["PWSID", "FACILITY_ID"], how="inner")
facility["FACILITY_DEACTIVATION_DATE"] = pd.to_datetime(facility["FACILITY_DEACTIVATION_DATE"], errors="coerce")
facility = facility[(facility["FACILITY_DEACTIVATION_DATE"] >= "1983-01-01")
                    | facility["FACILITY_DEACTIVATION_DATE"].isna()].drop_duplicates()
facility["year_deactivated"] = facility["FACILITY_DEACTIVATION_DATE"].dt.year
facility_yr = facility.merge(pd.DataFrame({"year": list(range(1983, 2025))}), how="cross")
facility_yr = facility_yr[~(facility_yr["year_deactivated"] < facility_yr["year"])]
intake_link = facility_yr[["PWSID", "huc12", "year"]].drop_duplicates()
pwsids_in_mine = set(intake_link.loc[intake_link["huc12"].isin(mine_hucs), "PWSID"].unique())
intake_link = intake_link[~intake_link["PWSID"].isin(pwsids_in_mine)]
intake_link = intake_link[(intake_link["year"] >= 1985) & (intake_link["year"] <= 2005)]
intake_link = intake_link[intake_link["PWSID"] != "WV3303401"]
intake_link = intake_link[intake_link["PWSID"].isin(sample_pwsids)]
intake_link = intake_link[intake_link["huc12"].isin(all_hucs)]
print(f"  Intake link rows: {len(intake_link):,}; PWSIDs: {intake_link['PWSID'].nunique():,}; "
      f"distinct intake HUCs: {intake_link['huc12'].nunique():,}")
if intake_link["PWSID"].nunique() == 0:
    raise RuntimeError("No sample PWSIDs in intake linkage — stop and report.")
intake_hucs_all = set(intake_link["huc12"])

# ── County <-> HUC12 overlay (cached) ───────────────────────────────────
def safe_geom(gs):
    return gpd.GeoSeries(shapely.make_valid(gs.values), index=gs.index, crs=gs.crs)

def share_filter(left_geom, right_geom, li, ri):
    """Share of each HUC12's area covered by the paired county."""
    hg = left_geom.iloc[li].reset_index(drop=True)
    cg = right_geom.iloc[ri].reset_index(drop=True)
    inter = hg.intersection(cg, align=False).area
    return (inter / hg.area).values

if OVERLAY_PQ.exists():
    print(f"\nLoading cached overlay: {OVERLAY_PQ}")
    overlay = pd.read_parquet(OVERLAY_PQ, engine="pyarrow")
else:
    print("\nBuilding county <-> HUC12 overlay...")
    counties = gpd.read_file(str(CNTY_SHP))
    counties["FIPS"] = counties["FIPS"].astype(str).str.strip().str.zfill(5)
    print(f"  County polygon rows: {len(counties):,}; distinct FIPS: {counties['FIPS'].nunique():,}")
    counties = counties[["FIPS", "geometry"]].dissolve(by="FIPS", as_index=False)
    print(f"  Counties after dissolve: {len(counties):,}")

    print(f"  CRS before reprojection — HUC: {huc_gdf.crs}  County: {counties.crs}")
    huc_geom = huc_gdf[["huc12", "geometry"]].to_crs(CRS_AREA)
    counties = counties.to_crs(CRS_AREA)
    print(f"  CRS after — HUC: {huc_geom.crs}  County: {counties.crs}")
    assert huc_geom.crs == counties.crs, "CRS mismatch — reproject before joining"
    huc_geom["geometry"] = safe_geom(huc_geom.geometry)
    counties["geometry"] = safe_geom(counties.geometry)

    # Stage A: intake HUC -> county
    ih = huc_geom[huc_geom["huc12"].isin(intake_hucs_all)].reset_index(drop=True)
    pairs_a = gpd.sjoin(ih, counties, how="inner", predicate="intersects")
    li = pairs_a.index.values
    ri = pairs_a["index_right"].values
    sh_a = share_filter(ih.geometry, counties.geometry, li, ri)
    stage_a = pd.DataFrame({"huc12": ih["huc12"].values[li], "FIPS": counties["FIPS"].values[ri],
                            "overlap_share": sh_a, "stage": "A"})
    for t in (0.0, 0.01, 0.05):
        print(f"  Stage A pairs at share>{t:.2f}: {(stage_a['overlap_share'] > t).sum():,}")
    stage_a = stage_a[stage_a["overlap_share"] >= MIN_SHARE]

    # Stage B: county -> all HUCs
    cs = counties[counties["FIPS"].isin(set(stage_a["FIPS"]))].reset_index(drop=True)
    print(f"  Intake counties: {len(cs):,}")
    pairs_b = gpd.sjoin(huc_geom.reset_index(drop=True), cs, how="inner", predicate="intersects")
    hg_all = huc_geom.reset_index(drop=True)
    li = pairs_b.index.values
    ri = pairs_b["index_right"].values
    sh_b = share_filter(hg_all.geometry, cs.geometry, li, ri)
    stage_b = pd.DataFrame({"huc12": hg_all["huc12"].values[li], "FIPS": cs["FIPS"].values[ri],
                            "overlap_share": sh_b, "stage": "B"})
    for t in (0.0, 0.01, 0.05):
        print(f"  Stage B pairs at share>{t:.2f}: {(stage_b['overlap_share'] > t).sum():,}")
    stage_b = stage_b[stage_b["overlap_share"] >= MIN_SHARE]

    overlay = pd.concat([stage_a, stage_b], ignore_index=True)
    overlay["huc12"] = overlay["huc12"].astype(str)
    overlay["FIPS"] = overlay["FIPS"].astype(str)
    print(overlay.dtypes)
    overlay.to_parquet(str(OVERLAY_PQ), index=False, engine="pyarrow")
    print(f"  Wrote {len(overlay):,} rows -> {OVERLAY_PQ}")
    del huc_geom

stage_a = overlay[overlay["stage"] == "A"]
stage_b = overlay[overlay["stage"] == "B"]
huc_to_fips = stage_a.groupby("huc12")["FIPS"].apply(set).to_dict()
fips_to_hucs = stage_b.groupby("FIPS")["huc12"].apply(set).to_dict()
stage_b_hucs = set(stage_b["huc12"])
print(f"  Stage-B HUCs (candidates for C): {len(stage_b_hucs):,}")

# ── Sulfur for stage-B HUCs (same recipe as build_step_instruments.py) ──
if SULFUR_CNTY_PQ.exists():
    print(f"\nLoading cached county sulfur: {SULFUR_CNTY_PQ}")
    huc_sulfur = pd.read_parquet(SULFUR_CNTY_PQ, engine="pyarrow")
else:
    print(f"\nComputing 20 km borehole sulfur match for {len(stage_b_hucs):,} HUCs...")
    sample = pd.read_csv(ROOT / "raw_data/coal_qual/CQ2025101314323_sampledetails.CSV", nrows=7450)
    sample.columns = sample.columns.str.replace(" ", "").str.lower()
    ult = pd.read_csv(ROOT / "raw_data/coal_qual/CQ20251013152532_proximateultimate.CSV", nrows=7430)
    ult.columns = ult.columns.str.replace(" ", "").str.lower()
    sl = pd.merge(ult, sample, on="sampleid")
    sl = sl[sl["sulfur"].notna()]
    geometry = [Point(xy) for xy in zip(sl["longitude"], sl["latitude"])]
    sample_gdf = gpd.GeoDataFrame(sl, geometry=geometry, crs="EPSG:4326").to_crs(CRS_AREA)
    sample_gdf = sample_gdf[["geometry", "sulfur", "btu"]]
    sample_gdf["geometry"] = sample_gdf.buffer(20000)
    hg = huc_gdf[huc_gdf["huc12"].isin(stage_b_hucs | intake_hucs_all)][["huc12", "geometry"]].to_crs(CRS_AREA)
    print(f"  Left CRS: {hg.crs}  Right CRS: {sample_gdf.crs}")
    assert hg.crs == sample_gdf.crs, "CRS mismatch — reproject before joining"
    joined = pd.DataFrame(hg.sjoin(sample_gdf, how="left", predicate="intersects"))[["huc12", "sulfur", "btu"]]
    joined["sulfur"] = joined["sulfur"].astype(float)
    joined["btu"] = joined["btu"].astype(float)
    huc_sulfur = joined.groupby("huc12", as_index=False).agg(
        sulfur_colocated=("sulfur", "mean"), btu_colocated=("btu", "mean"))
    huc_sulfur[["sulfur_colocated", "btu_colocated"]] = huc_sulfur[["sulfur_colocated", "btu_colocated"]].fillna(0)
    huc_sulfur.to_parquet(str(SULFUR_CNTY_PQ), index=False, engine="pyarrow")
    print(f"  Wrote {len(huc_sulfur):,} rows -> {SULFUR_CNTY_PQ}")

# Cross-check against the existing widened cache (read only)
ext = pd.read_parquet(SULFUR_EXT_PQ, engine="pyarrow")
chk = ext[["huc12", "sulfur_colocated"]].merge(huc_sulfur[["huc12", "sulfur_colocated"]],
                                                on="huc12", suffixes=("_ext", "_new"))
max_diff = (chk["sulfur_colocated_ext"] - chk["sulfur_colocated_new"]).abs().max() if len(chk) else 0.0
print(f"Sulfur cross-check vs huc_sulfur_extended: {len(chk):,} overlapping HUCs, max abs diff = {max_diff:.8f}")
assert max_diff < 1e-9, "County sulfur does not reproduce the cached extended sulfur"
sulfur_map = dict(zip(huc_sulfur["huc12"], huc_sulfur["sulfur_colocated"]))

# ── Per-year mine lookups ────────────────────────────────────────────────
mines_by_year = {}
prod_by_year = {}
for yr, g in coal_prod.groupby("year"):
    mines_by_year[yr] = dict(zip(g["huc12"], g["num_coal_mines"].fillna(0)))
    prod_by_year[yr] = dict(zip(g["huc12"], g["production_short_tons_coal"].fillna(0)))

# ── Exclusion sets per intake HUC ────────────────────────────────────────
print("\nPrecomputing upstream exclusion sets...")
anc2 = {h: ancestors(h, 2) for h in intake_hucs_all}
ancall = {h: ancestors(h, None) for h in intake_hucs_all}
for h in intake_hucs_all:
    assert anc2[h] <= ancall[h]

# ── Aggregate to PWSID x year x excl ─────────────────────────────────────
print("Aggregating to PWSID x year x excl...")
rows = []
for (pwsid, yr), g in intake_link.groupby(["PWSID", "year"]):
    intakes = set(g["huc12"])
    fips = set().union(*[huc_to_fips.get(h, set()) for h in intakes])
    cand = set().union(*[fips_to_hucs.get(f, set()) for f in fips]) if fips else set()
    sets = {}
    for excl, amap in (("k2", anc2), ("allup", ancall)):
        excluded = intakes | set().union(*[amap[h] for h in intakes])
        C = cand - excluded
        assert not (C & intakes) and not (C & excluded), "C overlaps intake/excluded HUCs"
        sets[excl] = C
    assert sets["allup"] <= sets["k2"], "allup set must be a subset of the k2 set"
    my, py = mines_by_year.get(yr, {}), prod_by_year.get(yr, {})
    for excl, C in sets.items():
        sulf = np.array([sulfur_map.get(h, 0.0) for h in C], dtype=float)
        cov = sulf != 0
        n = len(C)
        rows.append({
            "PWSID": pwsid, "year": yr, "excl": excl,
            "n_counties": len(fips), "n_hucs_cnty_nonup": n,
            "n_hucs_cnty_nonup_covered": int(cov.sum()),
            "num_coal_mines_cnty_nonup_sum": float(sum(my.get(h, 0.0) for h in C)),
            "production_cnty_nonup_sum": float(sum(py.get(h, 0.0) for h in C)),
            "sulfur_cnty_nonup_mean0": float(sulf.mean()) if n else 0.0,
            "sulfur_cnty_nonup_meancov": float(sulf[cov].mean()) if cov.any() else np.nan,
        })

out = pd.DataFrame(rows)
out["PWSID"] = out["PWSID"].astype(str)
out["year"] = out["year"].astype("int64")
for c in ("n_counties", "n_hucs_cnty_nonup", "n_hucs_cnty_nonup_covered"):
    out[c] = out[c].astype("int64")

assert not out.duplicated(["PWSID", "year", "excl"]).any()
print("\nDtypes before write:")
print(out.dtypes)
for excl, g in out.groupby("excl"):
    print(f"  excl={excl}: {len(g):,} rows, {g['PWSID'].nunique()} PWSIDs, "
          f"share with county mines>0 = {(g['num_coal_mines_cnty_nonup_sum'] > 0).mean():.3f}, "
          f"share with empty C = {(g['n_hucs_cnty_nonup'] == 0).mean():.3f}, "
          f"mean n HUCs = {g['n_hucs_cnty_nonup'].mean():.1f}")

if OUT_PATH.exists():
    print(f"WARNING: {OUT_PATH} already exists — overwriting")
OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
out.to_parquet(str(OUT_PATH), index=False, engine="pyarrow")
res = pd.read_parquet(str(OUT_PATH), engine="pyarrow")
print(f"\nWritten {len(res):,} rows x {res.shape[1]} columns to {OUT_PATH}")
