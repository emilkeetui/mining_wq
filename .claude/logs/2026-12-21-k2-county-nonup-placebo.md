# Session: 2026-12-21 — k2 county non-upstream mines exogeneity placebo

## Objective
Test whether Post-1995 x upstream sulfur affects outcomes only via upstream mines, by adding coal mines in intake counties that are not upstream (shared local-economy channel, no water channel).

## Changes Made
- build_county_nonup_instruments.py (new): county<->HUC12 overlay (>=1% area), county sulfur, per PWSID-year C set for excl = k2 / allup. Outputs: clean_data/county_huc12_overlay.parquet, huc_sulfur_county.parquet, cws_data/county_nonup_instruments.parquet (24,998 rows; 666 PWSIDs). Sulfur cross-check vs huc_sulfur_extended: max diff 0.
- k2_common.r: f_clustered() got `instr` argument (default unchanged); render_panel_k2 passes instr_str. Main F still 49.20.
- run_k2_county_tables.r (new): 36 .tex (18 + _present) in output/reg/*_k2cnty2 / *_k2cntyall.

## Design Decisions / Corrections
- First python edit of f_clustered missed the hard-coded coef lookups (CRLF); alone-spec F was NA. Fixed, reran.

## Results
- Anchor gate passed (565 / 10,641). Alone first stage F 26.0 (k2) / 27.6 (allup), sign negative as expected.
- Alone 2SLS county coef: positive and significant in MR columns (e.g. inorg. MR 1.16 (0.39) util+yr; 0.84 (0.48) st x yr), 11/23 columns p<0.10 (k2), 9/23 (allup). Not null.
- Joint: corr(z_up, z_cnty)=0.95 (partial 0.88 after FE), SW F ~0.1 -> weak; joint coefs have SEs 10-100x larger, none significant. Joint is uninformative.
- Interpretation: county sulfur is ~0.92 correlated with upstream sulfur, so the alone spec likely proxies the upstream effect rather than testing exclusion. Needs user decision.

## Open Questions
- Alternative: partial out upstream sulfur / use county-only (non-overlapping) sulfur variation, or a pre-1995 timing placebo.

## Follow-up verification (independent rebuild, scratchpad verify_cnty.py)
- Rebuilt main 2-step upstream set reproduces step_instruments upstream mines exactly (diff 0). County sets (both variants) share 0 HUCs with it and 0 with intakes; parquet mines/sulfur reproduced (diff 0).
- k2 variant still contains upstream HUCs 3+ steps up (71% of PWSID-years; 8.0% of county mine-years). allup variant: 0.
- Shared boreholes: 20 km buffer means 83% (median 100%) of the boreholes behind upstream sulfur also enter county sulfur (allup). Explains corr 0.92: overlap is in the data, not in the HUC sets.

---
**[COMPACTION NOTE � 2026-12-22T01:18:02Z]**  
Auto-compact triggered. Active plan: `none`.  
Resume by reading CLAUDE.md + most recent plan + `git log --oneline -5`.
---

## Borehole-disjoint county sulfur (user request: "do the cleaner fix")
- build_county_bhx_sulfur.py (new): coal sample counts for county sulfur only if not within 20 km of any intake or excluded upstream HUC. Outputs clean_data/huc_borehole_county.parquet, cws_data/county_nonup_bhx_sulfur.parquet (24,998 rows). Cross-checks: no-drop per-HUC sulfur and county instrument reproduce exactly (diff 0). Samples kept: 58% (allup), 65% (k2).
- run_k2_county_tables.r: WQ_CNTY_SULF=bhx mode, suffix *bhx; 36 new .tex.
- allup: corr(up, county sulfur) 0.91 -> 0.81, partial 0.86 -> 0.72; SW F 0.01 -> 7.97 (up) / 5.90 (county), still < 10.
- Joint allup: county 2SLS ~0 in 22/23 columns (inorg MR -0.38 (1.02) util+yr, -0.27 (0.81) st x yr); upstream coef 6.19 (4.78) / 4.01 (3.50) vs main 4.66 / 3.06 — same size, ~3x SE.
- Alone still positive (inorg MR 0.84 (0.30)): omits upstream mines, county sulfur still 0.81 correlated with upstream -> proxy, not an exclusion test.
