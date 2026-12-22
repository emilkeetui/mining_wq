# Session: 2026-12-18 — Why the k2 up+down two-instrument first stage is weak

## Objective
Diagnose the weak conditional first stage in the `_k2updn` 2SLS (up + down mines, Post × S_up and Post × S_dn instruments) and test ways to make it more precise. Scratch scripts only; no project files or outputs changed.

## Findings
- corr(S_up, S_dn) = 0.85; corr(z_up, z_dn) = 0.89; partial corr after FE = 0.78. The two instruments carry nearly the same variation, so the joint F is 18–25 but the SW F is only 4.0 / 3.8.
- Downstream exposure is thin: 95 of 574 CWS ever have a downstream mine, 267 have downstream sulfur but no mine, and 7.4% of obs have a downstream mine.
- Triple-interaction instrument (Post × S × 1985–1990 mean mines, with Post × B controls), state×yr FE: SW F 193 / 33. MR 2SLS SEs fall to about 1.1 upstream and about 3.5 downstream.
- Stricter version, which also controls for Post × S_up and Post × S_dn: SW F 177–223 / 19–24, but every 2SLS estimate is about 0 and insignificant. The violation reduced form loads on Post × S_up (−0.95 to −1.88), not on the triple interaction (about 0), so violations don't scale with baseline mines.

## Corrections
- [LEARN:econometrics] I called the triple-interaction instrument "shift-share". Wrong: it has no share weights. Use "triple-interaction / exposure-scaled instrument".

## Scratch scripts
Z:\ek559\.claude-tmp\claude\s\584288134856\scratchpad\fs_diag*.r

## Open questions
- Is mine count a poor exposure measure (size/production)? Is there a non-mining ARP channel tied to sulfur (exclusion threat)? Or is this just low power?

## Over-identified run (fs_diag7_overid.r)
- 2 endogenous variables, 4 instruments (Post×S_up, Post×S_dn, both triple interactions), Post×B controls. Hansen J is cluster-robust two-step GMM, hand-coded.
- SW F: 70–76 upstream, 13–15 downstream. 2SLS upstream 0.0–1.6 (n.s.), downstream n.s.
- Hansen J rejects at 5% for all 3 MR outcomes with CWS+year FE (p 0.025–0.047). With state×year FE, p = 0.08–0.15.
- In the first stage, conditional on the triple interaction, Post×S_up is positive (+0.18–0.21), so the implied sulfur effect on mines is ≈0 or positive at low baseline mines.

## Research note and scripts
- Research note (Claude Doc): https://claude.ai/artifact/CgEKJqBVFjRybVTk2U4KXb — "Research note: weak first stage in the joint upstream/downstream 2SLS".
- Scratch scripts copied to code/coal_mining_water_quality/k2updn_diag_1..6_*.r, with header blocks. Fixed the double ×100 scaling in diag_2 and diag_3 (the _bin outcomes are already ×100). All six run with exit 0 and reproduce the note's numbers.
