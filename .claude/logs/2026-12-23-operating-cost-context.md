# Session: 2026-12-23 â€” Operating spending context for monitoring costs

## Changes Made
- Merged origin/master (Overleaf edits) into brattle-slides-17-26. One conflict: kept the user's Overleaf wording inside the takeaway box.
- `operating_cost_by_size.py` (new) -> `output/sum/operating_cost_by_size_present.tex`.
- `brattle_job_talk.tex`: bullet on slide 12, appendix slide 37 with the table.

## Design Decisions
- Compare by size class, not median to median: the $9,000 median cost is the smallest class's cost.
- 2006 survey not used: outside 1985-2005 and routine items list no payroll.

## Results
- Monitoring / median operating spending: 101-500 people 25.0% (1995), 23.9% (2000); 3,301-10,000 people 2.0%, 2.2%.
- 100 or fewer: 121-148%, since CBO assumes full compliance.

## Verification
- Script exits 0; deck compiles with no errors; slides 6, 12, 37 viewed.

## Open
- Size-class medians still not checked against EPA Volume II (scanned text garbled; needs the PDF).
- Slide 12 says the median utility "spent" $9,000; it is an assumed full-compliance cost, not observed spending.

## Check against EPA published figures (nominal; EPA vs microdata)
- 1995 (Vol. I pp. 13-14): total $22.1bn vs 22.5; O&M 16.9 + depreciation 2.4 = 19.3 vs operating 19.5.
- 2000 (Vol. I): total $32.2bn vs 32.3; routine O&M "70 percent ... or $21 billion" vs 23.0 (71%).
- 2000 (Vol. II, Table 60 example): public systems over 500,000 people $131.5M +/- 23.7M vs 130.2M.
- The 1995 operating figure includes depreciation, which EPA lists separately from O&M. The table note does not say so.

---
**[COMPACTION NOTE — 2026-12-24T01:22:25Z]**  
Auto-compact triggered. Active plan: `none`.  
Resume by reading CLAUDE.md + most recent plan + `git log --oneline -5`.
---
