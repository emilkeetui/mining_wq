# Session: 2026-12-22 — Total self-reporting cost per utility, 1985-2005

## Objective
Estimate what self-reporting cost a utility in total over 1985-2005 (2005 $, undiscounted), by system size.

## Approach (Method A, chosen by user)
- 1993-2005: CBO (1995) Table 2 "no treatment" (monitoring-only) cost per household (1992 $) x class median population / 2.6.
- 1985-1992: required test frequencies x EPA 1975-76 lab prices, plus initial VOC round ($150-200/sample). Low = lab only; high = commercial prices + 1 hr labor/sample.
- Sizes: `clean_data/cws_data/k2_pop_earliest.parquet` (k2 main sample, 582 CWS), one fixed size per CWS.

## Results
| Sizes used | N | Median total | Mean total | Mean per year (/21) | Median per year |
|---|---|---|---|---|---|
| All earliest reported | 582 | $66,000 | $129,000 | $6,200 | $3,200 |
| Dated 1998-2006 only (SYR2, CWSS2006) | 428 | $78,000 | $153,000 | $7,300 | $3,700 |
| Modelled 1990 backcast | 315 | $71,000 | $115,000 | | |

Sample total (582): about $75M ($55-96M).

## Design Decisions
| Decision | Rationale |
|---|---|
| User: Method A, with earliest sizes from the backcasting project | User request |
| User: then asked for annual average on the 1998-2006 subset | User request |
| CBO "<$1" per household set to $0.50 (over 100,000 people) | Assumption; large-system rows very rough |

## Caveats / Open Questions
- Full-compliance cost, not observed spending; waivers and skipped tests lower it.
- Bottom-up check (Method B) for a ~180-person groundwater CWS gave $22,000-46,000, well below Method A.
- Method B SOC price is a 2023 South Dakota figure from a search summary, not checked at source.
- Some test frequencies came from general knowledge of the rules, not checked against the CFR.
- 1985-92 vs 1993-2005 increase partly reflects a change of source.
- Dropping the 154 CWS sized in 2010+ removes mostly small systems.

## Files
- No pipeline, clean_data, output or writeup files changed.
- Scratch scripts (temporary): `Z:/ek559/.claude-tmp/claude/s/421086699120/scratchpad/selfreport_cost.py`, `selfreport_cost_A.py`.

## Next Steps
- Awaiting user: save script to code/ and write a LaTeX table to output/sum/?

## Follow-up: CBO-only figure in the Brattle talk
- User: use only the CBO-based part (1993-2005), in 2025 $, sizes dated 1998-2006 (428 CWS). Mean $15,100/yr, median $9,100/yr.
- CPI-U 2025 = 321.943 (BLS annual average; October not published).
- New: `code/coal_mining_water_quality/self_reporting_cost_by_size.py` -> `output/sum/self_reporting_cost_by_size_present.tex`.
- `brattle_job_talk.tex`: slide 11 per-sample and staff-hour bullets replaced by the CBO sentence; new appendix slide 31 linked both ways. `citation.bib`: + cbo1995sdwa.
- Compiled in scratchpad: 0 undefined citations; only the known missing-image errors. Not committed.

- Deck changes reached Overleaf (1c9cdcd) through a parallel session's commit, together with the application slides; script and log committed separately on brattle-slides-17-26.
