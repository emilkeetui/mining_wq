# Session: 2026-12-22 — Brattle slide "How common is under-reporting?"

## Changes Made
- Cherry-picked Overleaf commit c461cd1 (blank slide) onto brattle-slides-17-26.
- `under_reporting_prevalence.py` (new): SDWIS shares, prints only.
- `brattle_job_talk.tex`: slide filled in. `citation.bib`: + gao2011unreliable, neprash2022trends, rice2012effective, nerc2024annual.

## Results (CWS, 1985-2005)
- MR violation: 13.8% of CWS-years, 62.7% of CWS at least once. MCL violation: 4.7% of CWS-years.
- MR rate is 2-4% in 1985-1990 and 14-28% in 1991-2005 (18.4% average).

## Caveats
- NERC 17% is 1 - 83% self-identified, a share of detected violations, not an under-reporting rate.
- Neprash: missing attacks may be exempt (under 500 people); lateness counted from attack, not discovery. 54% is of all 374 attacks.
- Rice and Weber: 32.4% disclosed; from the authors' post, full text not read. Restating firms only.
- GAO: 84% is states to EPA, 14 states audited in 2009, not national.

## Verification
- claim-verifier run: PARTIAL; healthcare line corrected after it. Slide compiled and viewed.
- Not committed (slide) or pushed.

## Follow-up: households and counts (user request)
- Households: SDWIS has latest population only (sums to 331M in 1985), so population shares x Census households (FRED TTLHH) x 85% coverage.
  Sample average year 8.0M (9.5%); 1991-2005 10.7M; 2023 14.7M (13.1%), or 17.0M from raw SDWIS population / 2.51.
- 2023 used because 2024 violations look incomplete in the 2024Q4 download.
- SOX source switched to Rice, Weber and Wu (2015): 525 of 659, 314 admitted later (AAA press release). GAO, MCL and "63% at least once" lines removed for space.
- NERC: 1,704 noncompliance submitted in 2023 (June 2025 FERC filing) x 15% not self-identified = about 250.

## Accuracy recheck (user request)
- Independent R recompute from the raw CSV matches: sample 8.04M (9.50%), 13.8% of utilities; 2023 14.68M (13.14%), 14.7%.
- claim-verifier: no FAILs. Wording tightened (public HIPAA data; material control weakness; potential violations; author's calculation).
- 85% coverage: USGS about 84-87% in 1995-2015, 83% in 2020; EPA 95% in 2021 (would give 16.4M in 2023). 1985 value not found.
- 2023 may still rise: 13% of 2022 violations were first reported two years later.

## 2026-12-23: source check and slide edits (user request)
- Merged origin/master (Overleaf edits) into brattle-slides-17-26; kept the GitHub version of the talk in the one conflict.
- Energy bullet now uses only the 15% (NERC 2024, printed p. 15; standards from Figures 6-7). The 250 of 1,700 is dropped.
- Added pcaob2012observations and cited it on the slide, per the user's note.
- OPEN: PCAOB's 22% (p. iv) is integrated audits in 2011 inspections where the AUDITOR's internal control opinion lacked support, not companies failing to self-report. Slide wording left as the user wrote it; flagged.
- RESOLVED: "Public companies" bullet now uses Rice, Weber and Wu (2015), p. 1180: 314 of 434 restating firms with an acknowledged material weakness (72%, own division) disclosed it only in hindsight. Full-sample counts (134 / 525 of 659) are on p. 1179. User asked to leave the counts and "author's calculation" off the slide. pcaob2012observations is now uncited.
