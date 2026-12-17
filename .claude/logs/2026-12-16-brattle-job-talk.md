# Session: 2026-12-16 â€” Brattle job talk (slides 19+)

## Objective
Pull brattle_job_talk.tex (Overleaf -> GitHub 43b6cd0) and rewrite everything after slide 18 (Data)
so the core deck is at most 30 slides, with an appendix; every table/figure must be one used in
the latest job_app_jmp.tex. Audience: Brattle Group associate interview (45 min content, consulting lens,
"how does it apply to the real world").

## Changes Made
- master fast-forwarded b44a6cd -> 43b6cd0 (origin/master == overleaf/main tree)
- Branch `brattle-job-talk`
- brattle_job_talk.tex: lines 1-416 (slides 1-18 + preamble) untouched except header comment (file name/purpose/output).
  Slides 19-30 rewritten; appendix rebuilt from JMP exhibits only.

## Design Decisions
| Decision | Rationale |
|----------|-----------|
| Slide 18 = Data frame (counted frames; no overlays/sections before it) | user "happy up to slide 18" |
| Dropped \section dividers after slide 18 | each divider is a numbered frame; would push core to 33 |
| Use *_present.tex of each JMP table, not *_placement | JMP tables; _placement only exists for 4 tables, one (6yr_..._k2) not in JMP |
| Concentration slide uses 6yr_huc02fe_inorg_ravalli_2005_annprod_ab (annual prod.) | JMP switched from cumulative k2 table; equation updated to annual production |
| coal_summary_plot_mines, scatterhuccoalsulfur_pooled_k2, first_stage_scatter_dwnstrm_k2 | JMP versions of the figures |
| Removed kgrid_* figures and mining_exposure_covariates_k2 | not in JMP; replaced by k2_ring_coefs_* and k2_scaled_* robustness figs |
| Removed duplicate slides (2SLS/IV design x2, validity x2, maps duplicated, two conclusions) | merge of job_talk + placement_week |
| Added consulting-lens implications to conclusion slide | Brattle guidance: real-world application |
| Fixed SYR2 takeaway "7-14 pp" -> 7.2 pp (p=0.09) per table | old text did not match table |

## Verification Results
- Local build (MiKTeX, TEXINPUTS=.;repo root so the writeup/... img paths resolve, as on Overleaf): 0 errors, 55 pages,
  page 30 = conclusion ("30 / 30"), appendix pages unnumbered
- Rendered PNGs: fixed slide 21 overlapping note (negative vspace), slide 24 equations overflowing (shorter names,
  split lines), slide 25 tiny first-stage table (moved to appendix), ring-figure caption overflow
- Lines 9-416 byte-identical to the pushed version; Python rewrite turned file CRLF -> converted back to LF

## Open Questions / Blockers
- Slides 1-18 untouched; "What I find" (slide 10) still cites formal enforcement -3.4 pp, which the JMP treats as not robust.
- Final build: 0 errors, 56 pages (30 core + appendix title + 22 backup + references); residual overfull vboxes <= 5pt, not visible
- Not committed (waiting on user); branch brattle-job-talk

## Next Steps
- User reviews PDF; then commit on branch, merge to master, push to GitHub/Overleaf
- Optional: slides 5/6 near-duplicates and slide 10 enforcement wording (both inside user's approved slides 1-18)

---
**[COMPACTION NOTE — 2026-12-17T00:30:06Z]**  
Auto-compact triggered. Active plan: `none`.  
Resume by reading CLAUDE.md + most recent plan + `git log --oneline -5`.
---

## Follow-up: self-reporting cost bullet (slide 13)
- Replaced `%\item how much did it actually cost?` with an EPA cost-estimate bullet. Searched job_app_jmp.tex (no testing cost) and all lit/ PDFs via pdftotext.
- No source gives a per-test lab price for arsenic, nitrate, barium or selenium. Used: Phase II final rule (56 FR 3526, 1991): 0.7 hr/response, IOC monitoring $4.5M/yr, all 200,183 systems monitor nitrate; Arsenic final rule (66 FR 6976, 2001): 94% of 71,011 small systems pay <$40/yr on average, mostly monitoring; 4 burden hours/response.
- Other figures found, not used: VOC ~$150/sample and pesticides <=$180/sample (1991); radionuclide assays $10 gross alpha, $30 Ra-226, +$15 Ra-228 and routine monitoring $17-35M/yr (1976 NIPDWR).
- Added bib entries epa1991phaseii, epa2001arsenic (shortauthor EPA). Build: 0 errors, 57 pages, core still 30.
- Added to slide 13 at user request: 1976 radioactivity testing ($568K first national survey, $184K/yr after, $10-30 per assay; EPA 1976 NIPDWR doc, lit/nipdwr 1976.pdf, 1984 CDC reprint) and 1991 per-sample prices (VOC ~$150, pesticides <=$180). New bib key epa1976nipdwr. Correction: the $17-35M/yr 1976 figure is routine monitoring for all contaminants (AWWA reprint), not radioactivity only; not used.
- National CWS count, 1985 (SDWA_PUB_WATER_SYSTEMS.csv, 2024Q4 ECHO download; type = current PWS_TYPE_CODE): 61,349 CWS first reported by 12/31/1985 and not deactivated before 1985 (60,302 still active at year end); 59,846 state-primacy, 770 territory, 733 tribal; 48,460 groundwater / 12,743 surface water. Script: scratchpad count_cws_1985.py (not saved to project).
