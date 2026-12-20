# Session: 2026-12-20 — Enforcement cost feasibility and mean-cost column removal

## Objective
Assess whether ECHO enforcement costs can be an outcome / be attached to the
MR–MCL enforcement shares table; remove the mean-cost column after review.

## Findings
- k2 main sample (574 utilities, 10,650 utility-years): 21 federal formal
  actions in SDWIS; only 6 utility-years match an ECHO conclusion with a positive
  amount (name+state). Cost as a 2SLS outcome is infeasible.
- National: restricting the shares to actions linked to an ECHO cost gives
  ~0.5% (MR) / ~1.0% (MCL) of violation utility-years vs 10.9% / 18.2% formal
  overall (35% of ECHO conclusions name-matched to a CWS; lower bound).
- The table's means were per ECHO case conclusion (positive amounts only),
  never linked to PWSID or utility-year; MR/MCL split by ECHO case codes.

## Changes Made
- `code/coal_mining_water_quality/enforcement_mr_mcl_national_costs.r`: removed
  the mean (2005 $) columns, ECHO/CPI inputs, cost maps, cost sanity checks,
  cost footnotes; title now "Enforcement of MR and MCL violations, ...".
  Filename and label kept so the Brattle talk `\pressum{}` call still works.
- Regenerated `output/sum/enforcement_mr_mcl_national_costs{,_present}.tex`.
- Plan for a proper expected-cost table saved:
  `Z:/ek559/.claude/plans/enforcement-expected-cost-estimation.md`.

## Design Decisions
| Decision | Rationale |
|---|---|
| Drop cost column rather than restrict it | User: extrapolating a few dozen non-zero costs to thousands of actions is incorrect |
| Keep file name / label | brattle_job_talk.tex line 314 inputs it |

## Verification Results
- [x] Script exits 0; shares match prior values (sanity stopifnot)
- [x] Both .tex outputs written; standalone compile: 0 errors, 0 overfull
- [x] No scientific notation; no cost footnote markers left

## Open Questions / Next Steps
- Table is now content-identical to `enforcement_mr_mcl_national.tex` except
  header wording/notes — consider consolidating.
- Brattle talk slide "What enforcement costs a utility (2005 $)" still cites
  per-case federal means ($104,000 MCL order, $18,000 MR order) — review.
- Expected-cost table: see saved plan (needs FRS crosswalk download).
