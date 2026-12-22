# County non-upstream mines exogeneity test (k2 2SLS)

Dec 22, 2026 · EK · Live version: https://claude.ai/artifact/FZbgnMJZmqgJ9HbYhMieBg

## Question and bottom line

Once county sulfur is built from coal samples the upstream instrument does not use, county coal mines outside upstream watersheds have a 2SLS effect of about zero in 22 of 23 columns. The upstream-mine effect keeps the size it has in the main k2 specification. This supports the exclusion restriction, but the joint first stage is still below the weak-instrument threshold (Sanderson-Windmeijer F 7.97 upstream, 5.90 county).

The threat being tested: the Acid Rain Program may have hit the local coal economy (employment, tax base, regulator attention), not just the water. Mines in the utility's intake counties that are not hydrologically upstream share that local-economy channel but not the water channel. If Post-1995 × upstream sulfur works only through upstream mines, the county mines should have no effect once both are in the model.

- **Joint specification (the actual test):** county 2SLS effect about zero; upstream effect 6.19 (4.78) and 4.01 (3.50) for inorganic chemicals MR, against 4.66 and 3.06 in the main specification. Same size, about three times the standard error.
- **Alone specification:** county mines come out positive (inorganic chemicals MR 0.84 (0.30)). This leaves out upstream mines while county sulfur is still 0.81 correlated with upstream sulfur, so it picks up the upstream effect. It is not an exclusion test.
- **Variant to report:** the all-upstream exclusion (`_k2cntyallbhx`). The 2-step variant keeps watersheds 3 or more steps upstream inside the county set.

## Specification

The sample is the k2 main sample: 565 utilities and 10,641 utility-years, 1985–2005, after the lone-state screen. Outcomes and fixed effects follow `run_k2_main_tables.r`: MR and MCL violations for nitrates, arsenic and inorganic chemicals, visit types, and enforcement types.

**County set C for each utility-year:**

1. Intake counties: every 1990 county polygon that intersects one of the utility's intake HUC12s that year, counting an overlap of at least 1% of the HUC12's area.
2. Candidate watersheds: every HUC12 that intersects those counties, same 1% rule.
3. Remove the intake HUC12s and the excluded upstream watersheds. Downstream and lateral watersheds stay in.

**Two exclusion variants:**

| Variant | Upstream watersheds removed | Table suffix |
| --- | --- | --- |
| 2-step | within 2 flow steps upstream of an intake | `_k2cnty2`, `_k2cnty2bhx` |
| All-upstream | every upstream ancestor, any depth | `_k2cntyall`, `_k2cntyallbhx` |

**Variables:**

- Endogenous: upstream coal mines (`num_coal_mines_linked_sum`, within 2 flow steps upstream) and county coal mines (`num_coal_mines_cnty_nonup_sum`, the sum of active mines over C).
- Instruments: Post-1995 × upstream sulfur (`sulfur_mean0`) and Post-1995 × county sulfur (mean over C, with watersheds that have no coal sample counted as 0, the same rule as `sulfur_mean0`).

**Two estimations:**

- **Alone:** county mines instrumented by Post-1995 × county sulfur.
- **Joint:** both endogenous variables, both instruments, built like `run_k2_updn_tables.r` with the downstream variables swapped for county ones.

## Verification that upstream was excluded

The county sets share no watershed with the upstream set behind the main instrument, in either variant. This was checked with a separate rebuild, because the build script's own assertions only restate how the set was constructed.

| Check (12,499 utility-years, 666 utilities) | 2-step | All-upstream |
| --- | --- | --- |
| Rebuilt upstream set reproduces upstream mines and watershed counts in `step_instruments.parquet` | diff 0 | diff 0 |
| County watersheds that are in the main 2-step upstream set | 0 | 0 |
| County watersheds that are intake watersheds | 0 | 0 |
| Utility-years with a county watershed 3+ steps upstream | 70.8% | 0% |
| County mine-years located 3+ steps upstream | 8.0% (5,699 of 70,855) | 0% |
| Stored county mines and county sulfur reproduced | diff 0 | diff 0 |

The 2-step variant removes only watersheds within 2 flow steps, by design. Watersheds farther upstream stay in the county set, and their mines share the water channel. That makes the all-upstream variant the clean one.

## Why the first attempt was uninformative: shared coal samples

In the first version, county sulfur and upstream sulfur were built mostly from the same coal samples, so the joint first stage could not separate them (Sanderson-Windmeijer F 0.01). The watershed sets were disjoint, but the sulfur data behind them was not.

A watershed's sulfur value is the mean of all USGS coal samples within 20 km of it. A sample near the edge of an upstream watershed is usually also within 20 km of a neighbouring county watershed. In the all-upstream variant:

- On average 83% of the samples behind a utility's upstream sulfur also enter its county sulfur (median 100%).
- In 58% of utility-years, every upstream sample is shared.

That is why the two instruments were 0.91 correlated (0.86 after fixed effects). In the alone specification, county sulfur stood in for upstream sulfur. In the joint specification, coefficients had standard errors 10 to 100 times larger and nothing could be learned.

**First-attempt results, for the record (all-upstream variant):** alone first-stage F 27.57; joint first-stage F 26.26 upstream and 14.46 county; county 2SLS not significant in any joint column; alone county 2SLS significant at 10% in 9 of 23 columns.

## Borehole-disjoint fix and results

With county sulfur rebuilt from coal samples the upstream instrument does not use, the joint first stage improves enough to give informative estimates. County mines then show no effect.

**Rule:** a coal sample counts toward a county watershed's sulfur only if it is more than 20 km from every intake watershed and every excluded upstream watershed in that utility-year. That excluded set contains every watershed behind the upstream instrument, so the two sulfur measures share no sample by construction. Watersheds left with no sample count as 0. With no samples dropped, the code reproduces the earlier county sulfur exactly (diff 0). 58% of county samples remain in the all-upstream variant and 65% in the 2-step variant.

**Instrument diagnostics (state × year fixed effects):**

| Variant | Corr. upstream vs county sulfur | Partial corr. after FE | Alone F | Joint F up / county | SW F up / county |
| --- | --- | --- | --- | --- | --- |
| All-upstream, shared samples | 0.91 | 0.86 | 27.57 | 26.26 / 14.46 | 0.01 / 0.01 |
| All-upstream, disjoint samples | 0.81 | 0.72 | 36.36 | 25.48 / 18.78 | 7.97 / 5.90 |
| 2-step, shared samples | 0.92 | 0.88 | 26.00 | 25.84 / 13.71 | 0.10 / 0.11 |
| 2-step, disjoint samples | 0.85 | 0.78 | 32.94 | 26.28 / 17.02 | 3.20 / 2.66 |

**Joint 2SLS, all-upstream, disjoint samples, MR violations** (percentage points per mine; standard errors in parentheses, clustered by utility):

| Outcome | Fixed effects | County mines | Upstream mines | Upstream, main k2 spec |
| --- | --- | --- | --- | --- |
| Nitrates | Utility + year | −0.07 (0.93) | 5.40 (4.43) | 5.12 |
| Nitrates | Utility + state × year | 0.14 (0.75) | 3.43 (3.30) | 3.94 |
| Arsenic | Utility + year | −0.26 (0.96) | 5.89 (4.50) | 4.85 |
| Arsenic | Utility + state × year | −0.14 (0.77) | 4.28 (3.22) | 3.78 |
| Inorganic chemicals | Utility + year | −0.38 (1.02) | 6.19 (4.78) | 4.66 |
| Inorganic chemicals | Utility + state × year | −0.27 (0.81) | 4.01 (3.50) | 3.06 |

- County coefficient significant at 10% in 1 of 23 joint columns (nitrates MCL, state × year, −0.09, p = 0.096). MCL, visit and enforcement families are all close to zero.
- For inorganic chemicals MR the county 95% interval tops out near 1.6, below the upstream effect per mine of 4.66. County mines' effect per mine is ruled out at the size of the upstream effect.
- Upstream point estimates match the main spec, but none are significant (p about 0.2) because both endogenous variables share the same instrument variation.
- Alone (disjoint samples) is still positive: inorganic chemicals MR 0.84 (0.30) and 0.51 (0.35); 10 of 23 columns significant at 10%.

## Caveats and open issues

The main caveat is instrument strength: both Sanderson-Windmeijer F-statistics are still below 10, so conventional 2SLS inference in the joint model is not fully reliable.

- **Weak joint first stage.** SW F 7.97 (upstream) and 5.90 (county) in the all-upstream disjoint version. Weak-IV-robust inference (Anderson-Rubin or conditional likelihood ratio sets) would tell whether the zero county effect survives.
- **A null with larger standard errors.** The upstream effect is the same size as in the main spec but no longer significant. The joint model shows the county channel is about zero; it does not on its own re-establish the upstream effect.
- **Spatial geology is still correlated.** Disjoint samples remove the mechanical overlap, but county and upstream sulfur remain 0.81 correlated because coal seams are regional. The remaining variation comes from samples near county watersheds and more than 20 km from upstream ones.
- **Coverage loss.** Dropping shared samples leaves 31% of all-upstream utility-years with zero county sulfur (69% positive). The zero-imputation rule treats those as low-sulfur.
- **Alone tables should not be reported** as an exclusion test. They omit upstream mines while the instrument is correlated with upstream sulfur.
- **Not yet done:** none of the 72 `.tex` files have been compiled in LaTeX. Notes avoid the word "placebo" per the table-notes rules.

## Next steps after the Brattle talk

The first decision is whether the joint all-upstream disjoint-sample result goes in the paper, and in what form.

- [ ] Decide which tables to keep: the joint `_k2cntyallbhx` tables plus the matching first stage; drop the alone tables and the shared-sample versions.
- [ ] Add weak-IV-robust confidence sets (Anderson-Rubin) for the county coefficient in the joint model.
- [ ] Compile the chosen `.tex` tables in a scratch document and check widths, alignment and notes.
- [ ] Write the paper paragraph: the local-economy threat, the county set, the disjoint-sample instrument, and the result.
- [ ] Merge branch `k2-county-nonup-placebo` into master once satisfied.

## Files, commits and reproduction

All work is on branch `k2-county-nonup-placebo` (commits 346c229 and fefe155), not merged to master. Paths are relative to `Z:/ek559/mining_wq/`.

| File | Role |
| --- | --- |
| `code/coal_mining_water_quality/build_county_nonup_instruments.py` | County ↔ HUC12 overlay, county sets, county mines and shared-sample sulfur |
| `code/coal_mining_water_quality/build_county_bhx_sulfur.py` | Disjoint-sample county sulfur |
| `code/coal_mining_water_quality/run_k2_county_tables.r` | All tables; `WQ_CNTY_SULF=bhx` switches to disjoint-sample sulfur |
| `code/coal_mining_water_quality/k2_common.r` | `f_clustered()` gained an `instr` argument; default unchanged (main F still 49.20) |
| `clean_data/county_huc12_overlay.parquet` | Cached county ↔ HUC12 pairs, overlap ≥ 1% |
| `clean_data/huc_sulfur_county.parquet` | 20 km sulfur for county watersheds |
| `clean_data/huc_borehole_county.parquet` | HUC12 × coal sample within 20 km |
| `clean_data/cws_data/county_nonup_instruments.parquet` | Utility × year × variant: county mines, shared-sample sulfur |
| `clean_data/cws_data/county_nonup_bhx_sulfur.parquet` | Utility × year × variant: disjoint-sample sulfur |
| `output/reg/*_k2cnty2*`, `*_k2cntyall*` | 72 `.tex` tables (first stage, alone, joint; with `_present` copies) |

Session log: `.claude/logs/2026-12-21-k2-county-nonup-placebo.md`. Plan: `Z:/ek559/.claude/plans/k2-county-nonupstream-mines-exogeneity-placebo.md`.

**To reproduce** (Python from the project venv, R 4.6.1):

1. `python build_county_nonup_instruments.py` (about 5 minutes; reuses the cached overlay if present)
2. `python build_county_bhx_sulfur.py`
3. `Rscript --vanilla run_k2_county_tables.r` for shared-sample tables
4. `WQ_CNTY_SULF=bhx Rscript --vanilla run_k2_county_tables.r` for disjoint-sample tables
