# Session: 2026-12-20 — enforcement table with mean costs (Brattle talk slides 13-14)

## Objective
Combine slide 13 (share of MR/MCL violation-years with each enforcement action) and slide 14
(cost of enforcement) into one table with Mean cost columns and ECHO / EPA source footnotes.
Plan: ~/.claude/plans/enforcement-table-with-mean-costs.md

## Changes Made
- code/coal_mining_water_quality/enforcement_mr_mcl_national_costs.r (new): reads cached flags + ECHO conclusions parquet; no rebuild.
- output/sum/enforcement_mr_mcl_national_costs{,_present}.tex (new).
- brattle_job_talk.tex: slide 13 uses the new table; slide 14 keeps bullets, table removed.
- Branch: enforcement-table-costs (not merged).

## Design Decisions
| Decision | Rationale |
|---|---|
| Cost = penalty + cost to comply, mean over positive amounts | User choice |
| NYC Croton consent decree (3 conclusions) reclassified to MCL | User: it is a treatment-technique case; ECHO codes only a notice violation. Otherwise MR court mean = $135.7M |
| Rows with no dollar amount show "--"; totals blank | User choice |
| Public notification = EPA PN estimate $373 | Only row with an EPA estimate |

## Verification Results
- [x] Script exits 0; shares and means asserted (stopifnot)
- [x] Talk compiled; slides 13/14 inspected as images; no overfull boxes on them
- Citations show undefined in the scratchpad build (biber run outside talk dir); not from this change.

## Open Questions
- Penalties row uses penalty + cost to comply (MR $32,385, MCL $37,995); penalty only would be $2,293 / $4,577.
- Court action MCL mean ($135.9M) is dominated by the NYC decree.

## Follow-up: informal rows (user request)
- No data separates formal vs informal costs: informal "administrative orders" are show-cause hearings / proposed AOs (SFN, EF!, EFN); informal "court action" is mostly state default judgments (SFS: 47 actions, 19 CWS, NC/WI), hook-up bans, injunctions. ECHO has zero PWS default orders; SDWIS has no dollar fields.
- User chose option 2: informal court action = federal consent decree penalty only, excluding NYC Croton (MR $63,756, MCL $65,930), footnote c. Informal administrative orders = "--". Removed "same cost for formal and informal" from the note.
- Slide 13 recompiled and checked; fits. New overfull vbox (70pt) at talk line 361 is the Model slide from the Overleaf edit, not this table.
- Header Mean -> Mean (2005 $); dropped 'Mean is the average cost...' clause from slide legend (user request). Full-table note sentence defining Mean kept.
