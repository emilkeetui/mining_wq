# ============================================================
# Script: map_east_prod_sulfur_inset.py
# Purpose: Slide-ready maps of (A) mean coal sulfur content and (B) change
#          in coal production 1985-2005, cropped to the eastern coal fields
#          with an inset for Utah/Colorado; identical crop and base map.
# Inputs:  clean_data/coal_huc_prod.csv
#          clean_data/huc_coal_charac_geom_match.parquet
#          Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/...shp
#          Z:/ek559/nys_algal_bloom/.../contiguous_states.shp
# Outputs: output/fig/map_east_prod_change_inset.png
#          output/fig/map_east_sulfur_inset.png
#          output/fig/map_east_prod_sulfur_inset.png (side by side)
# Author: EK  Date: 2026-12-17
# ============================================================

import numpy as np
import pandas as pd
import geopandas as gpd
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.colors import LinearSegmentedColormap, Normalize
from matplotlib.cm import ScalarMappable
from matplotlib.lines import Line2D
from matplotlib.ticker import FormatStrFormatter
from pathlib import Path
from shapely.geometry import Point, box
import matplotlib.patheffects as pe

PROJECT_ROOT = Path("Z:/ek559/mining_wq")
HUC_SHP      = Path("Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/WBD_HUC12_CONUS_pulled10262020.shp")
STATES_SHP   = Path("Z:/ek559/nys_algal_bloom/NYS algal bloom/census_data/contiguous_states.shp")
FIG_DIR      = PROJECT_ROOT / "output/fig"
OUT_A        = FIG_DIR / "map_east_prod_change_inset.png"
OUT_B        = FIG_DIR / "map_east_sulfur_inset.png"
OUT_AB       = FIG_DIR / "map_east_prod_sulfur_inset.png"
for p in (OUT_A, OUT_B, OUT_AB):
    if p.exists():
        print(f"WARNING: {p} already exists — overwriting")

CRS = "EPSG:5070"

# ── 1. Data ──────────────────────────────────────────────────────────────────
# Production change, all HUC12s with positive production in 1985-2005
coal = pd.read_csv(PROJECT_ROOT / "clean_data/coal_huc_prod.csv", dtype={"huc12": str})
coal["huc12"] = coal["huc12"].str.strip()
active = (coal[coal["year"].between(1985, 2005)]
          .groupby("huc12")["production_short_tons_coal"].max()
          .pipe(lambda s: s[s > 0].index))
coal = coal[coal["huc12"].isin(active)]
p85 = coal[coal["year"] == 1985].groupby("huc12")["production_short_tons_coal"].max().rename("prod1985")
p05 = coal[coal["year"] == 2005].groupby("huc12")["production_short_tons_coal"].max().rename("prod2005")
chg = pd.concat([p85, p05], axis=1).reset_index().fillna(0)
chg["change"] = chg["prod2005"] - chg["prod1985"]
chg["mag"] = chg["change"].abs()

# Sulfur by mine HUC12
hp = pd.read_parquet(PROJECT_ROOT / "clean_data/huc_coal_charac_geom_match.parquet", engine="pyarrow")
mh = hp.loc[hp["minehuc"] == "mine", ["huc12", "sulfur_colocated"]].copy()
mh["huc12"] = mh["huc12"].astype(str).str.strip()
sulfur = (mh.groupby("huc12", as_index=False)["sulfur_colocated"].mean()
          .rename(columns={"sulfur_colocated": "mean_sulfur"}))

# ── 2. Geometries ────────────────────────────────────────────────────────────
print("Loading HUC12 geometries...")
huc = gpd.read_file(str(HUC_SHP), bbox=(-114, 28, -72, 43), columns=["huc12"])
huc["huc12"] = huc["huc12"].astype(str).str.strip()
print(f"HUC CRS: {huc.crs}")
huc = huc.to_crs(CRS)
states = gpd.read_file(str(STATES_SHP)).to_crs(CRS)
assert huc.crs == states.crs, "CRS mismatch"

sulf_geom = huc.merge(sulfur, on="huc12", how="inner")
pts = huc[huc["huc12"].isin(chg["huc12"])].copy()
pts["geometry"] = pts.geometry.centroid
pts = gpd.GeoDataFrame(pts.merge(chg, on="huc12"), geometry="geometry", crs=CRS)
print(f"Sulfur HUC12s: {len(sulf_geom):,}   production HUC12 centroids: {len(pts):,}")

# Marker sizes: same linear scaling as the national map, across all mines
S_MIN, S_MAX = 15, 500
nz = pts.loc[pts["mag"] > 0, "mag"]
vmin_m, vmax_m = float(nz.min()), float(nz.max())
def size_of(mag):
    return np.where(mag <= 0, 0.0, S_MIN + (mag - vmin_m) * (S_MAX - S_MIN) / (vmax_m - vmin_m + 1e-12))
pts["s"] = size_of(pts["mag"].to_numpy())

# Sulfur color scale: cap at 95th percentile of the national mine-HUC12 set
VMAX = round(sulf_geom["mean_sulfur"].quantile(0.95), 1)
norm = Normalize(vmin=0.0, vmax=VMAX)
base = matplotlib.colormaps["YlOrRd"]
cmap = LinearSegmentedColormap.from_list("ylord_trunc", base(np.linspace(0.12, 1.0, 256)))

# ── 3. Extents (lon/lat boxes -> Albers) ─────────────────────────────────────
def albers_extent(lon0, lon1, lat0, lat1):
    lons = np.r_[np.linspace(lon0, lon1, 50), np.linspace(lon0, lon1, 50),
                 np.full(50, lon0), np.full(50, lon1)]
    lats = np.r_[np.full(50, lat0), np.full(50, lat1),
                 np.linspace(lat0, lat1, 50), np.linspace(lat0, lat1, 50)]
    g = gpd.GeoSeries([Point(x, y) for x, y in zip(lons, lats)], crs="EPSG:4326").to_crs(CRS)
    b = g.total_bounds
    return (b[0], b[2]), (b[1], b[3])

MAIN_X, MAIN_Y = albers_extent(-91.5, -74.5, 29, 42)
INS_X,  INS_Y  = albers_extent(-113, -103.5, 35.5, 41.5)

# Colors / style shared by both panels
LAND, BORDER = "#e9e9e9", "white"
INC_COL, DEC_COL = "tomato", "steelblue"
FS = 13

SMALL_ABBR = {"Maryland": "MD", "Delaware": "DE", "New Jersey": "NJ", "Connecticut": "CT",
              "Rhode Island": "RI", "Massachusetts": "MA", "Vermont": "VT",
              "New Hampshire": "NH", "District of Columbia": "DC"}

INSET_LABEL_POS = {"Utah": (-111.8, 37.4), "Colorado": (-104.9, 38.9)}  # keep names clear of the circles
EDGE_SLIVERS = {"Louisiana", "Arkansas", "Missouri"}  # only clipped slivers inside the main crop

def label_states(ax, xlim, ylim, fontsize, override=None):
    """Write state names at a point inside each state's visible part of the frame."""
    frame = box(xlim[0], ylim[0], xlim[1], ylim[1])
    for _, row in states.iterrows():
        vis = row.geometry.intersection(frame)
        if vis.is_empty or vis.area < 0.012 * frame.area:
            continue
        if not override and row["NAME"] in EDGE_SLIVERS:
            continue
        x, y = vis.representative_point().coords[0]
        if override and row["NAME"] in override:
            x, y = gpd.GeoSeries([Point(*override[row["NAME"]])], crs="EPSG:4326").to_crs(CRS).iloc[0].coords[0]
        ax.text(x, y, SMALL_ABBR.get(row["NAME"], row["NAME"]), ha="center", va="center",
                fontsize=fontsize, color="#555555", zorder=6,
                path_effects=[pe.withStroke(linewidth=2, foreground=LAND)])

def draw_base(ax, xlim, ylim, lw, framed=False):
    states.plot(ax=ax, facecolor=LAND, edgecolor=BORDER, linewidth=lw, zorder=1)
    label_states(ax, xlim, ylim, 9 if framed else 8, INSET_LABEL_POS if framed else None)
    ax.set_xlim(*xlim); ax.set_ylim(*ylim); ax.set_aspect("equal")
    if framed:
        ax.set_xticks([]); ax.set_yticks([]); ax.set_facecolor("white")
    else:
        ax.axis("off")

def draw_data(ax, kind, lw_ec=0.0):
    if kind == "prod":
        dec = pts[pts["change"] < 0]; inc = pts[pts["change"] > 0]
        dec.plot(ax=ax, markersize=dec["s"], color=DEC_COL, alpha=0.75, linewidth=0, zorder=3)
        inc.plot(ax=ax, markersize=inc["s"], color=INC_COL, alpha=0.75, linewidth=0, zorder=4)
    else:
        sulf_geom.plot(ax=ax, column="mean_sulfur", cmap=cmap, vmin=0.0, vmax=VMAX,
                       edgecolor="#555555", linewidth=0.1, zorder=3)

def draw_panel(ax, kind, title=None):
    draw_base(ax, MAIN_X, MAIN_Y, 0.8)
    draw_data(ax, kind)
    if title:
        ax.set_title(title, fontsize=FS + 1, loc="left")

    # Inset: Utah / Colorado, same base map and same marker/colour scale
    w = 0.30
    ratio_main = (MAIN_X[1] - MAIN_X[0]) / (MAIN_Y[1] - MAIN_Y[0])
    ratio_ins  = (INS_X[1] - INS_X[0]) / (INS_Y[1] - INS_Y[0])
    h = w * ratio_main / ratio_ins
    axi = ax.inset_axes([1.0 - w, 0.0, w, h])
    draw_base(axi, INS_X, INS_Y, 0.6, framed=True)
    draw_data(axi, kind)
    for sp in axi.spines.values():
        sp.set_visible(True); sp.set_edgecolor("#444444"); sp.set_linewidth(0.8)

    # Key (lower right, over the Atlantic)
    if kind == "prod":
        refs = np.array([2.5e6, 5e6, 10e6])
        handles = [Line2D([0], [0], marker="o", color="none", markerfacecolor=INC_COL,
                          markersize=9, label="Increase"),
                   Line2D([0], [0], marker="o", color="none", markerfacecolor=DEC_COL,
                          markersize=9, label="Decrease")]
        handles += [Line2D([0], [0], marker="o", color="none", markerfacecolor="#b0b0b0",
                           markeredgecolor="#444444", markersize=np.sqrt(float(size_of(np.array([r]))[0])),
                           label=f"{r/1e6:.1f}M tons") for r in refs]
        ax.legend(handles=handles, title="Change in production,\n1985–2005", loc="lower left",
                  fontsize=FS - 3, title_fontsize=FS - 3, frameon=True, framealpha=0.95,
                  edgecolor="#cccccc", labelspacing=0.7, borderpad=0.7,
                  ncol=2, columnspacing=1.2, bbox_to_anchor=(0.0, 0.0)).set_zorder(10)
    else:
        cax = ax.inset_axes([0.03, 0.12, 0.38, 0.035])
        cb = plt.colorbar(ScalarMappable(norm=norm, cmap=cmap), cax=cax,
                          orientation="horizontal", extend="max",
                          format=FormatStrFormatter("%.1f"))
        cb.set_label("Mean sulfur (% of coal weight)", fontsize=FS - 2, labelpad=6)
        cb.ax.tick_params(labelsize=FS - 3)
        cb.outline.set_linewidth(0.5)

# ── 4. Figures ───────────────────────────────────────────────────────────────
asp = (MAIN_X[1] - MAIN_X[0]) / (MAIN_Y[1] - MAIN_Y[0])
H = 5.6
for kind, out in (("prod", OUT_A), ("sulfur", OUT_B)):
    fig, ax = plt.subplots(figsize=(H * asp, H))
    draw_panel(ax, kind)
    fig.savefig(str(out), dpi=200, bbox_inches="tight", facecolor="white")
    plt.close(fig)
    print(f"Saved: {out}")

fig, axes = plt.subplots(1, 2, figsize=(2 * H * asp, H + 0.4))
draw_panel(axes[0], "sulfur", "A. Mean coal sulfur content")
draw_panel(axes[1], "prod",   "B. Change in coal production")
fig.tight_layout(w_pad=1.0)
fig.savefig(str(OUT_AB), dpi=200, bbox_inches="tight", facecolor="white")
plt.close(fig)
print(f"Saved: {OUT_AB}")
