# Session: 2026-11-11 — Weak-instrument test explainer (job_app_jmp.tex)

## Objective
Q&A only (no code or file changes): explain the null hypothesis of the first stage
in `writeup/.../job_app_jmp.tex` (Sec. "An instrumental variable for upstream coal mining",
lines ~446-461) and the Montiel Olea–Pflueger (MOP) effective-F weak-IV test.

## Changes Made
- None to code, data, or the paper. This log only.

## Key Points Explained
- Two distinct nulls: (1) relevance H0: alpha_2 = 0 (Wald/t-test); (2) MOP H0: 2SLS Nagar
  bias >= 10% of worst-case benchmark (instrument is weak). Paper reports F = 49.2 vs MOP
  critical value 23.1 (5% level, tau = 10%).
- Just-identified: F_eff = squared cluster-robust t on the instrument (t ~ 7.0).
- Bias: |bias|/BM <= 1/mu^2, BM = sigma_u/sigma_v (OLS bias at rho = ±1).
  H0 <=> mu^2 <= 10; crit value = (sqrt(10) + 1.645)^2 ~ 23.1.
- Implied bias at F = 49.2: ~2% of worst case (point), <= ~4% at the 95% lower bound for mu.
- sigma_uv = Cov(first-stage error, second-stage error) = endogeneity; sigma_v^2 = Var(first-stage error).
  The paper's utility-ability story implies sigma_uv < 0, so OLS is biased downward.
- Corrected the user's one-sentence summary: 10% is a bias magnitude (tau), not a frequency;
  5% is the test size.
- Perfect endogeneity != weak instrument: the bias is endogeneity x weakness; the test fixes
  endogeneity at its worst case so that it tests instrument strength alone.

## Anderson–Rubin follow-up (later in session)
- Explained AR steps: for each b0, regress Y − b0*Mines on Z (same controls/FE/cluster);
  keep b0 if the coefficient on Z is not significant. Valid = correct coverage/size regardless
  of instrument strength (NOT unbiasedness; 2SLS point estimate still carries its bias).
- An unbounded AR set means first-stage F < 3.84 (cannot reject pi = 0); it does not by itself
  mean the set contains 0. 0 is in the AR set iff the reduced form is insignificant.
- AR already implemented: `ar_ci()` in run_main_tables.r (also enforcement_chain_d12.r), off via
  `show_ar <- FALSE` (run_main_tables.r:393). Not turned on — user has not asked.
- Read the RF panel of output/reg/2sls_dwnstrm_minevio_allcat_ivsum_binvio_k2.tex: cols 1–5 RF
  p<0.05 (0 outside the 95% AR set); col 6 (inorganic chemicals, state×year, preferred spec)
  RF −1.53 (0.79), t≈1.94 → 0 inside the 95% AR set, outside the 90% one. Consistent with its
  single-star 2SLS coefficient (3.09, SE 1.67).
- Corrected user summaries: AR coverage = 95% of intervals contain the fixed true beta;
  MOP compares 2SLS bias to the worst-case OLS bias (sigma_u/sigma_v at |rho| = 1), not
  "predictive power vs OLS"; the 5% is the test's error rate. Final user statement of the MOP
  H0/H1 confirmed, with refinements (average gap; correlation not explanation; 5% level).

## Open Questions / Suggestions for the paper
- Line 461: state the MOP null explicitly; consider the sentence "at the weak end of the
  data, 2SLS retains < ~4% of worst-case OLS bias."
- F = 49.2 < 104.7 (Lee, McCrary, Moreira & Porter 2022 tF threshold): consider reporting
  Anderson–Rubin CIs or tF-adjusted inference for the 2SLS coefficients.

- Check the RF panels of the MR, MCL and enforcement (h2/h3) 2SLS tables the same way.
- Optionally set `show_ar <- TRUE` to print AR intervals (regenerates output/reg/*.tex; ask first).

## Next Steps
- None requested.
