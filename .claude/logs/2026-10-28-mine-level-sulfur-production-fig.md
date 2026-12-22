# Session: 2026-10-28 — Mine-level coal production by sulfur figure (planning)

## Objective
1. Pull the latest Overleaf/GitHub commit (b039f45) into master. Done: fast-forward, 2 files changed (citation.bib, job_app_jmp.tex).
2. Plan a mine-level version of coal_summary_plot.png (mean mine production, total mine production, active mines) for job_app_jmp.tex line 266.

## Changes Made
- git pull --ff-only to b039f45. Uncommitted hook counters and the JMP PDF were left untouched.
- Plan written to ~/.claude/plans/mine-level-coal-production-by-sulfur-figure.md (to be implemented by Sonnet).
- Memory added: project_sulfur_cutoff_1_5.md.

## Design Decisions
| Decision | Rationale |
|----------|-----------|
| Sulfur cutoff 1.5% paper-wide (user choice) | Line 262 used 1.5% and line 374 / coal_summary_plot used 2%. 1.5% matches the ARP low-sulfur definition. |
| New figure with its own label; keep the map (user choice) | Line 266 wrongly cites map:map_huc12_main_sample. Line 376 cites the map correctly. |
| Mine sulfur from the HUC panel's sulfur_colocated, not the mine file's sulfur_huc | sulfur_huc disagrees by up to 6.7. Using sulfur_colocated keeps mines classified the same way as the HUC12 figure. |
| Sum production over mine_id × year | 2,273 duplicate rows, one per mine_type (surface/underground/refuse). |
| Active = summed production > 0 | 5,079 rows have production <= 0. |

## Open Questions / Blockers
- Line 378 text may no longer match coal_summary_plot after it is regenerated at 1.5%. The implementer will flag it.

## Next Steps
- Sonnet implements the plan on branch mine-level-sulfur-production-fig.

## Implementation (2026-10-28)
- Added regen_coal_summary_plot_mines.r -> output/fig/coal_summary_plot_mines.png; 0 of 5,798 mines dropped for missing sulfur; active mine-years 17,919 low / 7,736 high.
- regen_coal_summary_plot.r cutoff 2 -> 1.5, PNG regenerated.
- job_app_jmp.tex: line 266 now cites plot:coal_summary_plot_mines; line 374 cutoff text updated; new figure block before HUC hierarchy figure. Compiles, no undefined refs.
- Branch mine-level-sulfur-production-fig committed; not merged/pushed.
