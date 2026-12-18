# Session: 2026-12-17 — national MR vs MCL enforcement table

## Objective
Slide 14 says MR violations are punished less severely than MCL; the appendix
enforcement slide (downstream sample, 49 MCL utility-years) suggested the opposite.
Build a national, well-powered table (all CWS, 1985-2005).

## Changes Made
- code/coal_mining_water_quality/enforcement_mr_mcl_national.r: new script (all contaminants, enforcement linked to the violation, explicit action-code crosswalk)
- clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet: new cache (utility-year x category flags); overwritten once by my own rerun after an NA bug
- output/sum/enforcement_mr_mcl_national{,_present}.tex: new tables
- writeup/.../brattle_job_talk.tex: new appendix frame after "enforcement and visits in the panel"; slide 14 bullet NOT edited

## Design Decisions
| Decision | Rationale |
|----------|-----------|
| Link enforcement to the violation, not same-year co-occurrence | avoids crediting an MCL action to an MR violation |
| Informal/Any follow SDWIS categories; extra "Any, excluding no-action codes" row | SDWIS files no-action codes under Informal |
| CWS filter uses current PWS_TYPE_CODE | SDWIS has no historical type |

## Results
MR years 176,597; MCL years 60,126. Formal 10.91 vs 18.16; Any 70.55 vs 81.96.
Penalties (3.31 vs 2.97) and court action (1.42 vs 0.49) are higher after MR.

## Verification
- [x] Script exits 0, sanity checks pass, 0 unmapped codes
- [x] Slide compiles, no undefined refs; table fits
- Bug fixed: `==` on NA category gave NA flags; switched to %in%

## Next Steps
- Decide whether slide 14 bullet stays (nationally supported for formal/any enforcement; penalties/court action are the exception)
- Commit on branch national-mr-mcl-enforcement when ready
