# ============================================================
# Script: run_k2_ar_tables.r
# Purpose: Appendix tables of Anderson-Rubin (weak-instrument-robust) confidence
#          sets for the k=2 main-arm 2SLS effects of upstream coal mines on any,
#          MR and MCL violations, regulator visits and enforcement (same
#          sample/specs as run_k2_main_tables.r 4.1-4.3 and 4.6-4.7)
# Inputs:  clean_data/cws_data/* via k2_common.r::build_k2_panel("main")
# Outputs: output/reg/ar_dwnstrm_minevio_allcat_ivsum_binvio_k2.tex
#          output/reg/ar_dwnstrm_minevio_mr_ivsum_binvio_k2.tex
#          output/reg/ar_dwnstrm_minevio_mcl_ivsum_binvio_k2.tex
#          output/reg/ar_h2_snsv_d12_k2.tex
#          output/reg/ar_h3_inf_formal_d12_k2.tex
#   output/reg/{ar_dwnstrm_minevio_mr_ivsum_binvio,ar_h2_snsv_d12}_k2_appx_present.tex
# Author: EK  Date: 2026-12-11
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")
stopifnot(WQ_SAMPLE == "k2")  # notes below describe the k2 sample only

# ── 1. Sample: identical screen to run_k2_main_tables.r ─────────────────────
main_dat <- build_k2_panel("main")
lone_states <- main_dat %>%
  dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>%
  dplyr::pull(STATE_CODE)
main_dat <- main_dat %>%
  dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states)) %>%
  as.data.frame()

coalvar   <- "num_coal_mines_linked_sum"
instr_str <- "post95:sulfur_mean0"
controls  <- "num_facilities"
FE_TWO    <- c("PWSID + year", "PWSID + STATE_CODE^year")

# ── 2. Anderson-Rubin confidence set (just-identified, cluster-robust) ──────
# Copied from run_main_tables.r::ar_ci() with one change: interacted fixed
# effects written as `a^b` are turned into a single combined factor before
# demeaning. The original passes all.vars() of the FE formula to demean(),
# which silently splits STATE_CODE^year into additive state and year effects.
#
# Method: by Frisch-Waugh-Lovell, residualise y, d, z on controls and FE. For
# cluster g with within-cluster sums A_g = z'y, B_g = z'd, S_g = z'z,
#     AR(b0) = (A - b0*B)^2 / sum_g (a_g - b0*b_g)^2,
# a_g = A_g - S_g*A/S, b_g = B_g - S_g*B/S. {b0 : AR(b0) <= crit} solves a
# quadratic inequality in closed form; a non-positive leading coefficient
# means the set is unbounded.
ar_ci <- function(data, y, d, z_str, controls, fe, cluster = "PWSID",
                  level = 0.95) {
  fe_terms <- trimws(strsplit(fe, "+", fixed = TRUE)[[1]])
  fe_parts <- lapply(fe_terms, function(t) trimws(strsplit(t, "^", fixed = TRUE)[[1]]))
  fe_vars  <- unique(unlist(fe_parts))
  z_parts  <- strsplit(z_str, ":", fixed = TRUE)[[1]]
  df <- data.frame(
    .y = as.numeric(data[[y]]),
    .d = as.numeric(data[[d]]),
    .z = Reduce(`*`, lapply(z_parts, function(p) as.numeric(data[[p]]))),
    data[, unique(c(controls, cluster, fe_vars)), drop = FALSE],
    check.names = FALSE
  )
  df <- df[stats::complete.cases(df), , drop = FALSE]
  if (nrow(df) < 3L) return(c(lo = NA_real_, hi = NA_real_))

  # one column per FE term; interactions become one pasted factor
  fe_df <- as.data.frame(lapply(fe_parts, function(p) do.call(paste, c(df[p], sep = "_"))))
  names(fe_df) <- paste0(".fe", seq_along(fe_parts))
  res <- fixest::demean(as.matrix(df[, c(".y", ".d", ".z")]), fe_df)
  if (length(controls)) {
    ctrl_d <- fixest::demean(as.matrix(df[, controls, drop = FALSE]), fe_df)
    qr_c   <- qr(ctrl_d)
    if (qr_c$rank > 0L) res <- qr.resid(qr_c, res)
  }
  ry <- res[, 1]; rd <- res[, 2]; rz <- res[, 3]

  g   <- as.factor(df[[cluster]])
  A_g <- tapply(rz * ry, g, sum); B_g <- tapply(rz * rd, g, sum)
  S_g <- tapply(rz * rz, g, sum)
  A <- sum(A_g); B <- sum(B_g); S <- sum(S_g)
  if (!is.finite(S) || S <= 0) return(c(lo = NA_real_, hi = NA_real_))
  a_g <- A_g - S_g * A / S
  b_g <- B_g - S_g * B / S
  Saa <- sum(a_g^2); Sab <- sum(a_g * b_g); Sbb <- sum(b_g^2)

  # fixest's small-sample/cluster corrections scale the statistic by a
  # constant: recover it from one auxiliary regression on the same rows.
  rhs   <- if (length(controls)) paste(controls, collapse = " + ") else "1"
  m_cal <- fixest::feols(stats::as.formula(paste0(".y ~ .z + ", rhs, " | ", fe)),
                         data = df, cluster = stats::as.formula(paste0("~", cluster)),
                         warn = FALSE, notes = FALSE)
  v_adj <- stats::vcov(m_cal)[".z", ".z"]
  v_raw <- stats::vcov(m_cal, ssc = fixest::ssc(adj = FALSE, cluster.adj = FALSE))[".z", ".z"]
  phi   <- v_raw / v_adj
  crit  <- stats::qt(1 - (1 - level) / 2,
                     fixest::degrees_freedom(m_cal, type = "t"))^2 / phi

  p    <- B^2    - crit * Sbb
  q    <- -2*A*B + 2 * crit * Sab
  r    <- A^2    - crit * Saa
  disc <- q^2 - 4 * p * r
  if (p > 0 && disc >= 0) {
    roots <- sort(c((-q - sqrt(disc)) / (2*p), (-q + sqrt(disc)) / (2*p)))
    c(lo = roots[1], hi = roots[2])            # bounded interval
  } else if (p > 0) {
    c(lo = NA_real_, hi = NA_real_)            # empty set
  } else {
    c(lo = -Inf, hi = Inf)                     # unbounded (may be two rays)
  }
}

# Interval cell: "[lo, hi]" at the table's 2 decimals, no scientific notation.
fmt_interval <- function(ci, digits = 2) {
  if (any(is.na(ci))) return("Empty")
  if (any(is.infinite(ci))) return("Unbounded")
  paste0("\\mbox{[", fmt_fixed(ci[["lo"]], digits), ", ", fmt_fixed(ci[["hi"]], digits), "]}")  # never wrap
}

# ── 3. Table renderer ───────────────────────────────────────────────────────
render_ar_table_k2 <- function(dat, outcomes, fe_specs, superheader = NULL, title, label,
                               outfile, depvar_sentence, digits = 2, note_body = NULL) {
  n_fe  <- length(fe_specs); n_col <- length(outcomes) * n_fe
  col_oc <- rep(names(outcomes), each = n_fe)
  col_fe <- rep(fe_specs, times = length(outcomes))

  iv_t <- vector("list", n_col)
  wald95 <- ar95 <- ar90 <- vector("list", n_col)
  f_vals <- numeric(n_col); n_obs <- integer(n_col); n_utils <- integer(n_col)
  for (j in seq_len(n_col)) {
    oc <- col_oc[j]; fe <- col_fe[j]
    dat_y <- dat[!is.na(dat[[oc]]), ]
    f_iv <- as.formula(paste0(oc, " ~ ", controls, " | ", fe, " | ", coalvar, " ~ ", instr_str))
    iv   <- fixest::feols(f_iv, data = dat_y, cluster = ~PWSID, warn = FALSE, notes = FALSE)
    iv_t[[j]]   <- get_term(iv, coalvar)
    t_crit      <- stats::qt(0.975, fixest::degrees_freedom(iv, type = "t"))
    wald95[[j]] <- c(lo = iv_t[[j]]$est - t_crit * iv_t[[j]]$se,
                     hi = iv_t[[j]]$est + t_crit * iv_t[[j]]$se)
    ar95[[j]]   <- ar_ci(dat_y, oc, coalvar, instr_str, controls, fe, level = 0.95)
    ar90[[j]]   <- ar_ci(dat_y, oc, coalvar, instr_str, controls, fe, level = 0.90)
    f_vals[j]   <- f_clustered(dat_y, fe, endog = coalvar)
    n_obs[j]    <- nobs(iv)
    n_utils[j]  <- length(fixest::fixef(iv)$PWSID)
    cat(sprintf("  %-28s %-24s 2SLS %6.2f (%4.2f)  AR95 %s  AR90 %s\n", oc, fe,
                iv_t[[j]]$est, iv_t[[j]]$se, fmt_interval(ar95[[j]]), fmt_interval(ar90[[j]])))
  }

  label_w_cm <- 5.5; data_w_cm <- 2.9
  data_w <- paste0(data_w_cm, "cm")
  cen    <- paste0(">{\\centering\\arraybackslash}p{", data_w, "}")
  col_spec <- paste0(">{\\raggedright\\arraybackslash}p{", label_w_cm, "cm}",
                     paste(rep(paste0(">{\\raggedleft\\arraybackslash}p{", data_w, "}"), n_col), collapse = ""))
  pad      <- "\\phantom{$^{***}$}"  # right-aligned cells line up with starred coefficients
  cen_cell <- function(x) paste0("\\multicolumn{1}{", cen, "}{", x, "}")
  row_of   <- function(lab, cells) paste0(lab, " & ", paste(cells, collapse = " & "), " \\\\")

  oc_labels <- unname(vapply(names(outcomes), function(v) if (v %in% names(k2_dict)) k2_dict[[v]] else outcomes[[v]], character(1)))
  coal_lab  <- k2_dict[[coalvar]]
  # Several FE specs per outcome: outcome labels span their columns. One FE
  # spec: one footnotesize label per column, as in render_panel_k2().
  oc_header <- if (n_fe > 1) {
    paste0(" & ", paste0("\\multicolumn{", n_fe, "}{c}{", oc_labels, "}", collapse = " & "), " \\\\")
  } else {
    paste0(" & ", paste0(cen_cell(paste0("\\footnotesize ", oc_labels)), collapse = " & "), " \\\\")
  }
  hdr <- c(
    if (!is.null(superheader)) paste0(" & \\multicolumn{", n_col, "}{c}{", superheader, "} \\\\"),
    oc_header,
    paste0(" & ", paste0(cen_cell(paste0("(", seq_len(n_col), ")")), collapse = " & "), " \\\\")
  )

  cells <- lapply(iv_t, function(t) fmt_num_wide(t$est, t$se, t$pval, 1, digits, tight = TRUE))
  fe_state <- grepl("STATE_CODE^year", col_fe, fixed = TRUE)
  fe_year  <- vapply(col_fe, function(fe) "year" %in% trimws(strsplit(fe, "\\+")[[1]]), logical(1))
  fe_res   <- fe_block(list("Utility" = rep(TRUE, n_col), "Year" = fe_year,
                            "State $\\times$ year" = fe_state), data_w)
  nb <- n_block(n_obs, n_utils)

  tab_lines <- c(
    paste0("\\begin{tabular}{", col_spec, "}"),
    "\\toprule", hdr, "\\hline",
    paste0("\\multicolumn{", n_col + 1, "}{l}{2SLS} \\\\"),
    row_of(coal_lab, sapply(cells, `[[`, "coef")),
    row_of("", sapply(cells, `[[`, "se")),
    "\\hline",
    paste0("\\multicolumn{", n_col + 1, "}{l}{Confidence sets} \\\\"),
    row_of("Wald 95\\%",           paste0(vapply(wald95, fmt_interval, character(1), digits = digits), pad)),
    row_of("Anderson--Rubin 95\\%", paste0(vapply(ar95, fmt_interval, character(1), digits = digits), pad)),
    row_of("Anderson--Rubin 90\\%", paste0(vapply(ar90, fmt_interval, character(1), digits = digits), pad)),
    "\\hline",
    fe_res$rows, nb$rows,
    row_of("First-stage F-statistic", paste0(fmt_fixed(f_vals, digits), "\\phantom{$^{***}$}")),
    "\\bottomrule", "\\end{tabular}"
  )
  tw <- table_width(c(label_w_cm, rep(data_w_cm, n_col)))
  if (tw$needs_scale) tab_lines <- c("\\begin{adjustbox}{max width=\\linewidth}", tab_lines, "\\end{adjustbox}")

  # note_body, when given, replaces the default note text (the SE, sample
  # period, N and stars sentences are still appended by notes_k2())
  note_text <- notes_k2(
    if (!is.null(note_body)) note_body else paste0(depvar_sentence, " Coefficients, standard errors and confidence sets are multiplied ",
           "by 100 to show percentage point change. ",
           "Upstream coal mines is the number of active coal mines in watersheds within two flow ",
           "steps upstream of the utility's intake, summed across those watersheds. The instrument ",
           "interacts an indicator for the post-1995 period with the average coal sulfur content of ",
           "watersheds within two flow steps upstream of the utility's intake. The Wald confidence ",
           "interval is the two-stage least squares estimate plus or minus the critical value times its ",
           "standard error. The Anderson--Rubin confidence set contains every effect size that the ",
           "Anderson--Rubin test, which uses standard errors clustered at the utility level, does not ",
           "reject at the stated level; its coverage does not depend on the strength of the instrument."),
    extra = paste(c(fe_res$note, nb$note), collapse = " ")
  )
  out_path <- file.path(ROOT, "output/reg", paste0(outfile, ".tex"))
  if (file.exists(out_path)) cat("  WARNING: overwriting", out_path, "\n")
  writeLines(table_shell(label, title, tw$total_w, tab_lines, note_text), out_path)
  cat("  Written:", out_path, "\n")
  invisible(list(ar95 = ar95, ar90 = ar90, iv = iv_t, f = f_vals, n_obs = n_obs))
}

# ── 4. The three tables ────────────────────────────────────────────────────
specs <- list(
  list(oc = c(nitrates_bin = "Nitrates", arsenic_bin = "Arsenic", inorganic_chemicals_bin = "Inorganic chemicals"),
       sh = "Any violation", stem = "allcat",
       title = "Anderson--Rubin confidence sets for the effect of coal mines on inorganic chemical violations at utilities"),
  list(oc = c(nitrates_MR_bin = "Nitrates", arsenic_MR_bin = "Arsenic", inorganic_chemicals_MR_bin = "Inorganic chemicals"),
       sh = "Monitoring and reporting (MR) violation", stem = "mr",
       title = "Anderson--Rubin confidence sets for the effect of coal mines on inorganic chemical MR violations at utilities"),
  list(oc = c(nitrates_MCL_bin = "Nitrates", arsenic_MCL_bin = "Arsenic", inorganic_chemicals_MCL_bin = "Inorganic chemicals"),
       sh = "Maximum contaminant level (MCL) violation", stem = "mcl",
       title = "Anderson--Rubin confidence sets for the effect of coal mines on inorganic chemical MCL violations at utilities")
)
depvar_vio <- "Dependent variable equals 1 if the utility had a violation of that type during the year, 0 otherwise."
# Shorter notes for the three violation (ar_dwnstrm) tables (user request 2026-12-18)
note_ar_dwnstrm <- paste0(
  "The Wald confidence interval is the two-stage least squares estimate plus or minus the critical ",
  "value times its standard error. The Anderson--Rubin confidence set contains every effect size that ",
  "the Anderson--Rubin test, which uses standard errors clustered at the utility level, does not ",
  "reject at the stated level; its coverage does not depend on the strength of the instrument.")
res <- list()
for (s in specs) {
  cat("\n==", s$sh, "==\n")
  res[[s$stem]] <- render_ar_table_k2(
    main_dat, s$oc, FE_TWO, superheader = s$sh, title = s$title,
    label   = paste0("tab:ar_dwnstrm_minevio_", s$stem, "_ivsum_binvio_k2"),
    outfile = paste0("ar_dwnstrm_minevio_", s$stem, "_ivsum_binvio_k2"),
    depvar_sentence = depvar_vio,
    note_body = note_ar_dwnstrm)
}

# ── 5. Regulator visits and enforcement (same specs as the h2/h3 main tables) ─
cat("\n== Regulator visits ==\n")
res$visit <- render_ar_table_k2(
  main_dat,
  c(any_snsv = "Sanitary", any_tech = "Technical assistance", any_enfvisit = "Enforcement",
    any_smpl = "Sample collection", any_insp = "Inspection"),
  "PWSID + STATE_CODE^year",
  title   = "Anderson--Rubin confidence sets for the effect of coal mining on regulator visit probability by visit type",
  label   = "tab:ar_h2_snsv_d12_k2", outfile = "ar_h2_snsv_d12_k2",
  depvar_sentence = paste0("Dependent variable equals 1 if the utility received a regulator visit ",
                           "of that type during the year, 0 otherwise."))

cat("\n== Enforcement ==\n")
res$enf <- render_ar_table_k2(
  main_dat, c(any_informal = "Informal", any_formal = "Formal", no_enf = "None"), FE_TWO,
  superheader = "Enforcement",
  title   = "Anderson--Rubin confidence sets for the effect of coal mining on enforcement actions by type",
  label   = "tab:ar_h3_inf_formal_d12_k2", outfile = "ar_h3_inf_formal_d12_k2",
  depvar_sentence = paste0("Dependent variable equals 1 if the utility had an enforcement action ",
                           "of that type during the year (\"None\" equals 1 if it had no enforcement ",
                           "action), 0 otherwise."))

# Anchor gate: 2SLS estimates must reproduce the published MR table (state x
# year columns 2, 4, 6), otherwise the sample has diverged from the main tables.
mr_iv <- res$mr$iv
stopifnot(abs(round(mr_iv[[2]]$est, 2) - 3.94) < 0.01, abs(round(mr_iv[[4]]$est, 2) - 3.78) < 0.01,
          abs(round(mr_iv[[6]]$est, 2) - 3.06) < 0.01)
# In a just-identified model the AR set always contains the 2SLS estimate.
for (r in res) for (j in seq_along(r$iv)) if (all(is.finite(r$ar95[[j]])))
  stopifnot(r$ar95[[j]][["lo"]] <= r$iv[[j]]$est, r$iv[[j]]$est <= r$ar95[[j]][["hi"]])
cat("\nAnchor and containment gates PASSED.\n=== run_k2_ar_tables.r DONE ===\n")

# ── 6. Relabelled appendix copies for brattle_job_talk.tex ───────────────────
write_appx_copy("ar_dwnstrm_minevio_mr_ivsum_binvio_k2", src_suffix = "", drop_n = TRUE,
  c("{c}{Monitoring and reporting (MR) violation}" = "{c}{Under-reporting (percentage points)}",
    "inorganic chemical MR violations at utilities" = "under-reporting of inorganic chemicals at utilities"))
write_appx_copy("ar_h2_snsv_d12_k2", src_suffix = "", drop_n = TRUE,
  c("\\toprule"                  = "\\toprule\n & \\multicolumn{5}{c}{Regulator visit (percentage points)} \\\\",
    "{\\footnotesize Sanitary}"    = "{\\footnotesize Sanitary visits}",
    "{\\footnotesize Enforcement}" = "{\\footnotesize Enforcement visits}",
    "{\\footnotesize Inspection}"  = "{\\footnotesize Inspection visits}"))
