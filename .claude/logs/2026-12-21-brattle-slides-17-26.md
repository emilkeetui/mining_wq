# Session: 2026-12-21 — Brattle talk slides 17-26

## Objective
Implement `~/.claude/plans/brattle-talk-slides-17-26-edits.md`.

## Changes Made
- `k2_common.r`: added `render_slide_table_k2()`; removed `present_2sls_only`.
- `run_k2_main_tables.r`: slide tables for slides 20, 22, 25, 26.
- `run_mr_concentration_lag_ols_k2.r`: slide table for slide 23.
- `run_k2_6yr_annprod_ab.r`: slide 17 table is arsenic and nitrate only, with mean concentrations.
- `map_east_prod_sulfur_inset.py`: sulfur map left (A), production map right (B).
- `brattle_job_talk.tex`: back links, new `mrfull` appendix slide, slide edits.

## Design Decisions
| Decision | Rationale |
|----------|-----------|
| `ringvisit` figure 0.68 -> 0.62 textheight (not in plan) | "(back ...)" link overlapped the caption |

## Verification Results
- [x] Four scripts exit 0; existing gates PASSED; table numbers match the plan
- [x] Changed files in `output/` match the plan's list
- [x] Talk compiles with 0 errors; one old overfull vbox left (2.3pt)
- [x] 14 link pairs resolve both ways; slides checked by eye

## Open Questions / Blockers
- Another session committed `fefe155` (county placebo) while this branch was checked out, so it sits on
  `brattle-slides-17-26`, not on `k2-county-nonup-placebo`.

## Next Steps
- Nothing from this task is committed or pushed. Commit on request.
