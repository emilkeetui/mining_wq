# Session: 2026-12-23 — Mean rows in the annual production SYR2 table

## Changes Made
- `run_k2_6yr_annprod_ab.r`: mean annual coal production and mean concentration now sit in their own block below Panel B, in both the paper and slide versions. Removed the slide version's per-panel mean concentration rows.
- Slide 19 of `brattle_job_talk.tex` inputs the regenerated `_present.tex`; no edit to the deck source needed.

## Design Decisions
- Both means use each column's Panel A estimation sample (feols-dropped rows excluded), so they differ by chemical.

## Results
- Production (1M ST): arsenic 0.092, nitrate 0.25, barium 0.095, selenium 0.096. Coefficients and N unchanged.
