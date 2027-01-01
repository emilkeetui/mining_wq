# Session: 2026-12-31 - under-reporting pre-trends and the 1988-1991 rise

## Changes Made
- run_k2_pre1995_window_check.r, run_k2_pretrend_1985_1989.r: new checks, CSVs in output/reg
- run_k2_drop_adjustment_slide.r: slide table, 1985-1989 and 1996-2005
- brattle_job_talk.tex: appendix slide "Robustness check: dropping ARP adjustment years", linked from the main under-reporting slide (user's title, no interpretation)

## Findings (k=2 main sample, utility and state x year FE)
- 1985-1989 joint pre-trend p, continuous sulfur: mines <0.01, nitrate 0.05, arsenic 0.03, IOC 0.04, any/informal enforcement <0.01, formal 0.92, enforcement visits 0.20
- 2SLS nitrate: full 3.94 (1.75); no 1988-91 1.16 (1.72); 1985-89 + 1996-2005 3.64 (1.77)
- 1988-91 rise is mostly western PA: about 15 utilities with an identical 1988-06-24 to 1991-06-23 missed-monitoring period, first reported 1991-09-06, coded as violating in all four calendar years
- First stage is PA: F 85.7 in PA, 0.7 outside
- PA region (3rd PWSID character, assumed) x year FE: F 6.4

## Verification Results
- [x] Scripts exit 0; published estimates reproduced; deck compiles in scratch, slides viewed

## Open Questions
- Why western PA utilities missed the 1988-91 monitoring period; PA region meaning of PWSID digit to confirm
- Exploration code: .claude/logs/2026-12-31-drill-1988-1991.r
