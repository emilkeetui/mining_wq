# Session: 2027-01-01 — Brattle talk Dyson style, 16:9

## Changes Made
- brattle_job_talk.tex: Cornell Dyson palette, footer and logos; 16:9; causal chain as boxes; finding-style titles; grey backup buttons; bordered news images; no shadows; shorter slide 22 note; grey research question boxes
- k2_common.r: render_slide_table_k2() rows take `key`, wrapped in \keycell / \keyest (no effect in decks that do not define them)
- run_k2_main_tables.r, run_mr_concentration_lag_ols_k2.r: mark the key estimates on slides 28, 30, 32, 33

## Design Decisions
- User: slides 13 and 14 keep original titles; slide 30 is "Under-reporting rises while self-reporting costs increase"
- Based on master, so the "dropping ARP adjustment years" slide is not included

## Verification Results
- Both R scripts exit 0; only the four slide tables changed, formatting only
- Deck builds, 39 main slides, no undefined references or overfull pages

## Follow-up: AI safety slide
- Slide 3: bullets left, FT clipping right at 0.70 textheight, byline cropped; `\newsimg` takes optional graphics options. Full build exit 0, 82 pages, only page 3 changed.

## Follow-up: road map
- Added `\roadmap{n}` / `\roadmapframe{n}`: five sections, first shown after Contribution (slide 13), repeated at each section change without adding to the slide count. Full build exit 0, 87 pages, 40 main slides; all other pages unchanged apart from slide numbers.

## Follow-up: introduction first
- Personal introduction is slide 1, title card slide 2; name and school replace the PhD candidate bullet. Full build exit 0.
