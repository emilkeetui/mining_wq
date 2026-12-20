# Session: 2026-12-19 — enforcement cost slide (Brattle job talk)

## Objective
Add a slide after "Safe Drinking Water Act: enforcement and penalties" in
brattle_job_talk.tex showing approximate mean/max costs to utilities of each
enforcement action, 1985-2005, in 2005 dollars. Also restate the self-reporting
per-sample costs on the earlier slide in 2005 dollars.
Plan: ~/.claude/plans/synthetic-coalescing-patterson-of-f8829aa1-d688-42ed-80db-bfea1baa74d6.md

## Key context / sources
- SDWIS has no dollar amounts. ECHO ICIS-FE&C federal case file (case_downloads.zip,
  Dec 2026 vintage) downloaded to Z:/ek559/sdwa_violations/ICIS_FEC_case_downloads/.
- Statute caps: lit/sdwa 1986.pdf, lit/sdwa 1996.pdf.
- Treatment cost for MCL orders: arsenic rule 66 FR 6976 (lit/federal_registry_arsenic_2001.pdf).
- Public notification: PN rule 65 FR 25982 Table D; CCR rule 63 FR 44511 cost table
  (both read verbatim from govinfo HTML). Bennear & Olmstead (2008) for disclosure effect.
- CPI-U (CUUR0000SA0) monthly from BLS API v1 -> annual means -> clean_data/cpi_u_annual.csv.
  FRED blocked automated download.

## Design Decisions
| Decision | Rationale |
|---|---|
| Keep only PWS program cases; drop SDWA 1431 emergency-powers cases | 1431 orders target polluters (AK Steel, Mass. Military Reservation), not utilities |
| Mean/median among conclusions with a positive amount | Most ACOs record $0 penalty by design |
| User: 2005 $ everywhere, incl. self-reporting slide | User answer to plan question |
| Statutory caps left nominal | Legal limits, not costs |
| Rule dollar-year = publication year when not stated (CCR 1998, PN 2000, Phase II 1991, NIPDWR 1976); arsenic 1999 stated | Documented assumption |
| Leave pre-existing uncommitted files untouched | User answer |

## Changes Made
- code/coal_mining_water_quality/enforcement_costs.r (new): ICIS-FE&C PWS case conclusions -> 2005$ penalties / cost to comply; EPA rule estimates; prints 2005$ per-sample costs.
- output/sum/enforcement_costs{,_present}.tex (new); clean_data/cws_data/icis_fec_pws_conclusions_1985_2005.parquet (new, 5,657 rows); clean_data/cpi_u_annual.csv (new).
- citation.bib: + epa1998ccr, epa2000pn, sdwa1986, sdwa1996, epaicisfec.
- brattle_job_talk.tex: self-reporting per-sample costs -> 2005$ ($34-$103, $215-$258, $47); new frame "What enforcement costs a utility (2005 $)" after the enforcement slide.

## Problems solved
- First filter pre-restricted programs to ^SDWA, which kept multimedia industrial cases (Witco $700K). Fixed: every program of the case must be a PWS program.
- Emergency (1431) cases dropped: polluters, not utilities.
- Arsenic "$40" on the self-reporting slide is, in the rule, the average annualized cost (mostly monitoring) of small systems that need no treatment, not a per-sample cost. Converted only; flagged to user.

## Verification Results
- [x] Script runs end-to-end (exit 0, 5,657 conclusions FY1985-2005)
- [x] Output exists at expected path; no scientific notation
- [x] Talk compiles (biber + 2x pdflatex into scratchpad); 0 undefined citations; new slide no overfull after max totalheight 0.58
- Pre-existing: 6 missing-image errors (writeup/... image paths are Overleaf-root relative) and overfull boxes on other slides — untouched.

## Open Questions / Blockers
- Bennear & Olmstead full text paywalled; 30-44% effect checked against authors' RFF commentary.

## Post-flight (CoVe) — PARTIAL -> fixed
- 7 claims checked: 6 PASS, 1 PARTIAL (CCR rule start page 44511 is the cover page; corrected to 63 FR 44512, pp. 44512-44536). No FAIL.
- Caveats noted: PN costs cover all PWS types with violations (FY1998); CCR $20.8M excludes California; 3,433 treating systems and FRFA 3,907 small systems are not to be combined.

---
**[COMPACTION NOTE � 2026-12-20T00:05:25Z]**  
Auto-compact triggered. Active plan: `none`.  
Resume by reading CLAUDE.md + most recent plan + `git log --oneline -5`.
---

## Follow-up: note years (user request)
- Upper-panel note now says federal fiscal years 1985--2005 (Oct 1984--Sep 2005), names ECHO enforcement case data as source, and says SDWIS records action type but not penalty amounts. Script re-run exit 0; slide (_present) table unchanged since it has no notes.
