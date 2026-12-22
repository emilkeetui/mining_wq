# Session: 2026-12-22 — Brattle slides: table fonts and layout

- Merged origin/master (holds the latest Overleaf edits; brattle_job_talk.tex identical to overleaf/main).
- Slide 7: kept "up-arrow self-reporting costs" on one line.
- Slides 17, 22, 23, 25, 26: larger table fonts, done by narrowing columns in the generators so beamer no longer shrinks the tables (`render_slide_table_k2` gained `font_size`, `tabcolsep_pt`).
- Slide 17: table is text width, cells centred under headings; equation and chain box compacted to fit.
- Verified: three R scripts exit 0, slides compile, pages viewed. Not committed or pushed.
