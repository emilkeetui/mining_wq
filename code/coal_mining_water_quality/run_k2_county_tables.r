# ============================================================
# Script: run_k2_county_tables.r
# Purpose: Exogeneity test for the k2 2SLS. Adds coal mines in the utility's
#          intake counties that are NOT hydrologically upstream of the intake
#          (they share the local-economy channel of the Acid Rain Program but
#          not the water channel). (1) "alone": county mines instrumented by
#          Post-1995 x county sulfur; (2) "joint": upstream and county mines
#          instrumented jointly. Two variants of the county set: excluding
#          watersheds within two flow steps upstream (_k2cnty2) or all
#          upstream watersheds (_k2cntyall). Sources k2_common.r; writes only
#          new `_k2cnty*`-suffixed files under output/reg/.
# Inputs:
#   clean_data/cws_data/county_nonup_instruments.parquet
#   (k2 panel inputs via k2_common.r)
# Outputs (SFX in _k2cnty2, _k2cntyall; each also _present.tex):
#   output/reg/fs_dwnstrm_minevio_ivsum<SFX>.tex
#   output/reg/2sls_dwnstrm_minevio_{mr,mcl}_ivsum_binvio<SFX>_{alone,joint}.tex
#   output/reg/h2_snsv_d12<SFX>_{alone,joint}.tex
#   output/reg/h3_inf_formal_d12<SFX>_{alone,joint}.tex
# Mode: env WQ_CNTY_SULF=bhx replaces county sulfur with the borehole-disjoint
#   version (clean_data/cws_data/county_nonup_bhx_sulfur.parquet: no coal
#   sample within 20 km of an intake or excluded upstream watershed) and
#   appends "bhx" to SFX (_k2cnty2bhx, _k2cntyallbhx). Default mode unchanged.
# Author: EK  Date: 2026-12-21
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")

# ── 1. Panel (verbatim from run_k2_updn_tables.r:30-46) ──────────────────
main_dat <- build_k2_panel("main")
lone_states <- main_dat %>%
  dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>%
  dplyr::pull(STATE_CODE)
n_util_before <- dplyr::n_distinct(main_dat$PWSID); n_obs_before <- nrow(main_dat)
main_dat <- main_dat %>% dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states))
cat(sprintf("Stable-sample screen: dropped %d utilities / %d obs (lone-state: %s; missing state)\n",
            n_util_before - dplyr::n_distinct(main_dat$PWSID), n_obs_before - nrow(main_dat),
            paste(lone_states, collapse = ", ")))

FE_TWO      <- c("PWSID + year", "PWSID + STATE_CODE^year")
fe_state_yr <- "PWSID + STATE_CODE^year"
UP <- "num_coal_mines_linked_sum"
DN <- "num_coal_mines_cnty_nonup_sum"   # kept as DN so the copied renderer block is unchanged

# ── 2. Sample-identity anchor (as run_k2_updn_tables.r:111-128) ──────────
single_iv <- function(dat, oc, fe, endog = UP, instr = "post95:sulfur_mean0") {
  dat_y <- dat[!is.na(dat[[oc]]), ]
  fixest::feols(as.formula(paste0(oc, " ~ num_facilities | ", fe, " | ", endog, " ~ ", instr)),
                data = dat_y, cluster = ~PWSID, warn = FALSE, notes = FALSE)
}
anchor_want <- list(nitrates_MR_bin = c(3.94, 1.75), arsenic_MR_bin = c(3.78, 1.55),
                    inorganic_chemicals_MR_bin = c(3.06, 1.66))
anchor_n <- NULL
for (oc in names(anchor_want)) {
  m <- single_iv(main_dat, oc, fe_state_yr)
  t <- get_term(m, UP)
  cat(sprintf("Anchor (single instrument, state x year FE): %s %.2f (%.2f) [want %.2f (%.2f)]\n",
              oc, t$est, t$se, anchor_want[[oc]][1], anchor_want[[oc]][2]))
  stopifnot(abs(round(t$est, 2) - anchor_want[[oc]][1]) < 0.01,
            abs(round(t$se, 2)  - anchor_want[[oc]][2]) < 0.01)
  anchor_n <- rbind(anchor_n, c(n_obs = nobs(m), n_utils = length(fixest::fixef(m)$PWSID)))
}
stopifnot(all(anchor_n[, "n_obs"] == 10641), all(anchor_n[, "n_utils"] == 565))
cat("Sample-identity anchor gate PASSED (565 utilities / 10,641 obs).\n")
# f_clustered default must still give the main-table F (backward-compat check of the k2_common.r edit)
f_main_chk <- f_clustered(main_dat[!is.na(main_dat$inorganic_chemicals_MR_bin), ], fe_state_yr)
cat(sprintf("f_clustered main-instrument F (state x year FE, MR): %.2f\n", f_main_chk))

cnty_all <- read_parquet(file.path(ROOT, "clean_data/cws_data/county_nonup_instruments.parquet"))
IS_BHX <- identical(Sys.getenv("WQ_CNTY_SULF"), "bhx")
if (IS_BHX) {
  # Borehole-disjoint county sulfur: overwrite the county instrument column in memory only.
  bhx <- read_parquet(file.path(ROOT, "clean_data/cws_data/county_nonup_bhx_sulfur.parquet"))
  stopifnot(is.character(bhx$PWSID), !any(duplicated(bhx[, c("PWSID", "year", "excl")])))
  n0 <- nrow(cnty_all)
  cnty_all <- cnty_all %>% dplyr::inner_join(bhx, by = c("PWSID", "year", "excl"))
  stopifnot(nrow(cnty_all) == n0, !anyNA(cnty_all$sulfur_cnty_bhx_mean0))
  cnty_all$sulfur_cnty_nonup_mean0_orig <- cnty_all$sulfur_cnty_nonup_mean0
  cnty_all$sulfur_cnty_nonup_mean0 <- cnty_all$sulfur_cnty_bhx_mean0
  cat("MODE bhx: county sulfur uses only coal samples not within 20 km of intake/excluded upstream watersheds.\n")
}
stopifnot(is.character(cnty_all$PWSID), is.integer(cnty_all$year) || is.numeric(cnty_all$year))

sw_f <- function(dat, x1, x2, zs, fe) {
  # Sanderson-Windmeijer conditional F for x1 (two endogenous, two instruments)
  f2 <- as.formula(paste(x1, "~ num_facilities |", fe, "|", x2, "~", paste(zs, collapse = "+")))
  m  <- fixest::feols(f2, dat, warn = FALSE, notes = FALSE)
  dat <- as.data.frame(dat); dat$e_sw <- NA_real_; dat$e_sw[fixest::obs(m)] <- resid(m)
  r <- fixest::feols(as.formula(paste("e_sw ~", paste(zs, collapse = "+"), "+ num_facilities |", fe)),
                     dat, cluster = ~PWSID, warn = FALSE, notes = FALSE)
  w <- fixest::wald(r, keep = paste0("^(", paste(zs, collapse = "|"), ")$"), print = FALSE)
  unname(w$stat) * length(zs) / (length(zs) - 1)
}

# ── 3. Helpers (copied from run_k2_updn_tables.r:140-338; z_dn -> z_cnty, downstream -> county) ──
# Clustered first-stage F for each endogenous variable: clustered Wald F of
# (z_up, z_cnty) in that variable's first stage (never fixest's ivf1 -- HC1).
fs_stats_cnty <- function(dat, fe) {
  endo <- c(up = UP, dn = DN)
  out <- list()
  for (nm in names(endo)) {
    fs <- fixest::feols(as.formula(paste0(endo[[nm]], " ~ z_up + z_cnty + num_facilities | ", fe)),
                        data = dat, cluster = ~PWSID, warn = FALSE, notes = FALSE)
    joint_f <- unname(fixest::wald(fs, keep = "^z_(up|cnty)$", print = FALSE)$stat)
    out[[nm]] <- list(fs = fs, joint_f = joint_f)
  }
  out
}

# Decimal-alignment width computed over every term in a column.
fmt_col_multi <- function(terms_list, digits = 2) {
  # tight cells: hanging sign / parentheses in a right-aligned column, so no
  # integer-width padding is needed
  lapply(terms_list, function(t) fmt_num_wide(t$est, t$se, t$pval, 1, digits, tight = TRUE))
}

range_str <- function(v) {
  u <- unique(round(v, 2))
  if (length(u) == 1) fmt_single(u) else paste0(fmt_single(min(v)), " to ", fmt_single(max(v)))
}

# Copy of render_panel_k2 (k2_common.r:250-438) with two endogenous
# variables and two instruments: each OLS / 2SLS / RF panel has two
# coefficient + SE row pairs.
render_panel_k2_cnty <- function(dat, outcomes, fe_specs, dict,
                                  title, label, outfile,
                                  depvar_sentence, extra_note = NULL, superheader = NULL,
                                  notes_present = NULL) {
  n_oc  <- length(outcomes)
  n_fe  <- length(fe_specs)
  n_col <- n_oc * n_fe

  oc_labels <- unname(sapply(names(outcomes), function(v) if (v %in% names(dict)) dict[[v]] else v))
  up_lab <- dict[[UP]]; dn_lab <- dict[[DN]]
  zu_lab <- dict[["z_up"]]; zd_lab <- dict[["z_cnty"]]

  col_oc <- rep(names(outcomes), each = n_fe)
  col_fe <- rep(fe_specs, times = n_oc)

  ols_list <- vector("list", n_col); rf_list <- vector("list", n_col); iv_list <- vector("list", n_col)
  jf_up <- numeric(n_col); jf_dn <- numeric(n_col)
  n_utils <- integer(n_col); n_obs <- integer(n_col)

  for (j in seq_len(n_col)) {
    oc <- col_oc[j]; fe <- col_fe[j]
    dat_y <- dat[!is.na(dat[[oc]]), ]
    f_ols <- as.formula(paste0(oc, " ~ ", UP, " + ", DN, " + num_facilities | ", fe))
    f_rf  <- as.formula(paste0(oc, " ~ z_up + z_cnty + num_facilities | ", fe))
    f_iv  <- as.formula(paste0(oc, " ~ num_facilities | ", fe, " | ", UP, " + ", DN, " ~ z_up + z_cnty"))
    ols_list[[j]] <- fixest::feols(f_ols, data = dat_y, cluster = ~PWSID, warn = FALSE, notes = FALSE)
    rf_list[[j]]  <- fixest::feols(f_rf,  data = dat_y, cluster = ~PWSID, warn = FALSE, notes = FALSE)
    iv_list[[j]]  <- fixest::feols(f_iv,  data = dat_y, cluster = ~PWSID, warn = FALSE, notes = FALSE)
    fsj <- fs_stats_cnty(dat_y, fe)
    jf_up[j] <- fsj$up$joint_f; jf_dn[j] <- fsj$dn$joint_f
    n_utils[j] <- length(fixest::fixef(iv_list[[j]])$PWSID)
    n_obs[j]   <- nobs(iv_list[[j]])
  }

  col_fmts <- lapply(seq_len(n_col), function(j) fmt_col_multi(list(
    get_term(ols_list[[j]], UP), get_term(ols_list[[j]], DN),
    get_term(iv_list[[j]],  UP), get_term(iv_list[[j]],  DN),
    get_term(rf_list[[j]], "z_up"), get_term(rf_list[[j]], "z_cnty"))))
  cells_k <- function(k) lapply(col_fmts, `[[`, k)

  # Wider than render_panel_k2: long row labels (e.g. "Post-1995 x Downstream
  # sulfur %") must fit on one line, and downstream 2SLS coefs/SEs reach two
  # integer digits. adjustbox scales the whole tabular to \linewidth.
  label_w_cm <- 7
  max_w_cm   <- 19
  data_w_cm  <- min(2, (max_w_cm - label_w_cm) / n_col)
  label_w    <- paste0(label_w_cm, "cm")
  data_w     <- paste0(data_w_cm, "cm")
  col_spec   <- paste0(">{\\raggedright\\arraybackslash}p{", label_w, "}",
                        paste(rep(paste0(">{\\raggedleft\\arraybackslash}p{", data_w, "}"), n_col), collapse = ""))
  centered_data_col <- paste0(">{\\centering\\arraybackslash}p{", data_w, "}")

  superheader_lines <- if (!is.null(superheader)) {
    paste0(" & \\multicolumn{", n_col, "}{c}{", superheader, "} \\\\")
  } else NULL

  colnum_cells <- paste0("\\multicolumn{1}{", centered_data_col, "}{(", seq_len(n_col), ")}")
  colnum_row   <- paste0(" & ", paste(colnum_cells, collapse = " & "), " \\\\")
  if (n_fe > 1) {
    grp_header_cells <- paste0("\\multicolumn{", n_fe, "}{c}{", oc_labels, "}")
    header_block <- c(paste0(" & ", paste(grp_header_cells, collapse = " & "), " \\\\"), colnum_row)
  } else {
    header_cells <- paste0("\\multicolumn{1}{", centered_data_col, "}{\\footnotesize ", oc_labels, "}")
    header_block <- c(paste0(" & ", paste(header_cells, collapse = " & "), " \\\\"), colnum_row)
  }

  title_row <- function(model_label) paste0("\\multicolumn{", n_col + 1, "}{l}{", model_label, "} \\\\")
  coef_line <- function(cells, row_label) paste0(row_label, " & ", paste(sapply(cells, `[[`, "coef"), collapse = " & "), " \\\\")
  se_line   <- function(cells) paste0(" & ", paste(sapply(cells, `[[`, "se"), collapse = " & "), " \\\\")
  pair      <- function(k, row_label) c(coef_line(cells_k(k), row_label), se_line(cells_k(k)))

  fe_state     <- vapply(col_fe, function(fe) grepl("STATE_CODE^year", fe, fixed = TRUE), logical(1))
  fe_year      <- vapply(col_fe, function(fe) "year" %in% trimws(strsplit(fe, "\\+")[[1]]), logical(1))
  fe_res <- fe_block(list("Utility" = rep(TRUE, n_col), "Year" = fe_year, "State $\\times$ year" = fe_state), data_w)
  nb     <- n_block(n_obs, n_utils)
  f_rows <- c(
    paste0("First-stage F-statistic (upstream) & ", paste0(fmt_fixed(jf_up, 2), "\\phantom{$^{***}$}", collapse = " & "), " \\\\"),
    paste0("First-stage F-statistic (county) & ", paste0(fmt_fixed(jf_dn, 2), "\\phantom{$^{***}$}", collapse = " & "), " \\\\")
  )

  tabcolsep_pt    <- 4
  cm_per_pt       <- 2.54 / 72.27
  textwidth_cm    <- 16.51
  intercol_pad_cm <- 2 * (n_col + 1) * tabcolsep_pt * cm_per_pt
  natural_w_cm    <- label_w_cm + n_col * data_w_cm + intercol_pad_cm
  needs_scale     <- natural_w_cm > textwidth_cm
  total_w         <- if (needs_scale) "\\linewidth" else paste0(round(natural_w_cm, 4), "cm")

  wrap_panel <- function(lines) {
    if (!needs_scale) return(lines)
    tab_start <- grep("^\\\\begin\\{tabular\\}", lines)[1]
    tab_end   <- max(grep("^\\\\end\\{tabular\\}", lines))
    c(lines[seq_len(tab_start - 1)],
      "\\begin{adjustbox}{max width=\\linewidth}",
      lines[tab_start:tab_end],
      "\\end{adjustbox}",
      if (tab_end < length(lines)) lines[(tab_end + 1):length(lines)] else NULL)
  }

  panel_ols <- wrap_panel(c(
    paste0("\\begin{tabular}{", col_spec, "}"),
    "\\toprule",
    superheader_lines,
    header_block,
    "\\hline",
    title_row("OLS"),
    pair(1, up_lab), pair(2, dn_lab),
    "\\end{tabular}"
  ))
  panel_iv <- wrap_panel(c(
    paste0("\\begin{tabular}{", col_spec, "}"),
    "\\hline",
    title_row("2SLS"),
    pair(3, up_lab), pair(4, dn_lab),
    "\\end{tabular}"
  ))
  panel_rf <- wrap_panel(c(
    paste0("\\begin{tabular}{", col_spec, "}"),
    "\\hline",
    title_row("RF"),
    pair(5, zu_lab), pair(6, zd_lab),
    "\\hline",
    fe_res$rows,
    nb$rows,
    f_rows,
    "\\bottomrule",
    "\\end{tabular}"
  ))

  f_note <- paste0(
    "Upstream and county coal mines are instrumented jointly using both instruments. ",
    "The first-stage F-statistics (clustered at the utility level) test both instruments jointly."
  )
  extra_note <- paste(c(extra_note, fe_res$note, nb$note), collapse = " ")
  note_text <- notes_k2(depvar_sentence, f_note = f_note, extra = extra_note)

  build_table_lines <- function(note_text_val) c(
    "\\begin{table}[htbp]",
    "\\centering",
    paste0("\\begin{minipage}{", total_w, "}"),
    paste0("\\caption{\\label{", label, "} ", title, "}"),
    "\\end{minipage}",
    "\\small",
    "{\\setlength{\\tabcolsep}{4pt}%",
    panel_ols,
    panel_iv,
    panel_rf,
    "}",
    paste0("\\begin{minipage}{", total_w, "}"),
    "\\vspace{4pt}",
    "\\footnotesize",
    "\\raggedright",
    note_text_val,
    "\\end{minipage}",
    "\\end{table}"
  )

  out_path <- file.path(ROOT, "output/reg", paste0(outfile, ".tex"))
  writeLines(build_table_lines(note_text), out_path)
  cat("  k2cnty panel table written to:", out_path, "\n")
  if (!is.null(notes_present)) {
    out_path_present <- file.path(ROOT, "output/reg", paste0(outfile, "_present.tex"))
    writeLines(build_table_lines(notes_present), out_path_present)
    cat("  k2cnty panel presentation table written to:", out_path_present, "\n")
  }

  invisible(list(jf_up = jf_up, jf_dn = jf_dn,
                 n_utils = n_utils, n_obs = n_obs, col_oc = col_oc, col_fe = col_fe,
                 iv_list = iv_list, rf_list = rf_list, ols_list = ols_list))
}

# ── 4. Dictionary and note text ──────────────────────────────────────────
k2_dict_cnty <- c(k2_dict,
  num_coal_mines_cnty_nonup_sum = "County coal mines outside upstream watersheds (sum)",
  sulfur_cnty_nonup_mean0       = "County sulfur \\% outside upstream watersheds",
  num_coal_mines_linked_sum     = "Upstream coal mines (sum)",
  z_up                          = "Post-1995 $\\times$ Upstream sulfur \\%",
  z_cnty                        = "Post-1995 $\\times$ County sulfur \\% outside upstream watersheds"
)
k2_dict_cnty <- k2_dict_cnty[!duplicated(names(k2_dict_cnty), fromLast = TRUE)]

notes_present_panel <- "\\textit{Notes:} Standard errors clustered at the utility level. *** p$<$0.01, ** p$<$0.05, * p$<$0.1."
pp_sentence <- "coefficients and standard errors are multiplied by 100 to show percentage point change. "
sample_clause <- paste0(
  "The sample is utilities with a coal mine within two flow steps upstream of their ",
  "intake and no coal mine colocated with their intake, in states with at least one ",
  "other such utility."
)
up_sentence <- paste0(
  "Upstream coal mines is the number of active coal mines in watersheds within two flow ",
  "steps upstream of the utility's intake, summed across those watersheds. "
)
county_sentence <- function(excl, joint) {
  paste0(
    "County coal mines outside upstream watersheds is the number of active coal mines in ",
    "watersheds that intersect the counties containing the utility's intake, excluding the ",
    "intake watershed and watersheds ",
    if (excl == "k2") "within two flow steps upstream of it" else "upstream of it",
    ", summed across those watersheds; ",
    if (joint) "the second instrument" else "the instrument",
    " interacts the post-1995 indicator with the average coal sulfur content of those watersheds",
    if (IS_BHX) paste0(", measured only from coal samples more than 20 kilometers from the intake ",
                       "watershed and from the excluded upstream watersheds") else "",
    ". "
  )
}
first_instr_sentence <- paste0(
  "The first instrument interacts an indicator for the post-1995 period with the average ",
  "coal sulfur content of watersheds within two flow steps upstream of the utility's intake. "
)
depvar_lead <- list(
  vio   = "Dependent variable equals 1 if the utility had a violation of that type during the year, 0 otherwise; ",
  visit = "Dependent variable equals 1 if the utility received a regulator visit of that type during the year, 0 otherwise; ",
  enf   = paste0("Dependent variable equals 1 if the utility had an enforcement action of that type during the year ",
                 "(\"None\" equals 1 if it had no enforcement action), 0 otherwise; ")
)
depvar_note <- function(kind, excl, joint) {
  paste0(depvar_lead[[kind]], pp_sentence,
         if (joint) paste0(up_sentence, first_instr_sentence) else "",
         county_sentence(excl, joint), sample_clause)
}

# Outcome families: name, outcomes, FE, superheader, file stem, title tail
fam <- list(
  mr  = list(oc = c(nitrates_MR_bin = "Nitrates", arsenic_MR_bin = "Arsenic", inorganic_chemicals_MR_bin = "Inorganic chemicals"),
             fe = FE_TWO, sh = "Monitoring and reporting (MR) violation", kind = "vio",
             stem = "2sls_dwnstrm_minevio_mr_ivsum_binvio", tail = "inorganic chemical violations at utilities"),
  mcl = list(oc = c(nitrates_MCL_bin = "Nitrates", arsenic_MCL_bin = "Arsenic", inorganic_chemicals_MCL_bin = "Inorganic chemicals"),
             fe = FE_TWO, sh = "Maximum contaminant level (MCL) violation", kind = "vio",
             stem = "2sls_dwnstrm_minevio_mcl_ivsum_binvio", tail = "inorganic chemical violations at utilities"),
  vis = list(oc = c(any_snsv = "Sanitary", any_tech = "Technical assistance", any_enfvisit = "Enforcement",
                    any_smpl = "Sample collection", any_insp = "Inspection"),
             fe = fe_state_yr, sh = NULL, kind = "visit",
             stem = "h2_snsv_d12", tail = "regulator visit probability by visit type"),
  enf = list(oc = c(any_informal = "Informal", any_formal = "Formal", no_enf = "None"),
             fe = FE_TWO, sh = "Enforcement", kind = "enf",
             stem = "h3_inf_formal_d12", tail = "enforcement actions by type")
)

CN <- "num_coal_mines_cnty_nonup_sum"
summ_all <- list()
weak_warn <- character(0)

for (EXCL in c("k2", "allup")) {
  SFX <- paste0(c(k2 = "_k2cnty2", allup = "_k2cntyall")[[EXCL]], if (IS_BHX) "bhx" else "")
  cat(sprintf("\n################ VARIANT excl = %s (suffix %s) ################\n", EXCL, SFX))

  ci <- cnty_all %>% dplyr::filter(excl == EXCL) %>%
    dplyr::select(PWSID, year, num_coal_mines_cnty_nonup_sum, sulfur_cnty_nonup_mean0,
                  n_hucs_cnty_nonup, n_counties)
  stopifnot(!any(duplicated(ci[, c("PWSID", "year")])))
  n_obs_pre <- nrow(main_dat); n_util_pre <- dplyr::n_distinct(main_dat$PWSID)
  dat <- main_dat %>% dplyr::left_join(ci, by = c("PWSID", "year"))
  stopifnot(nrow(dat) == n_obs_pre, dplyr::n_distinct(dat$PWSID) == n_util_pre,
            !anyNA(dat[[CN]]), !anyNA(dat$sulfur_cnty_nonup_mean0))
  dat$z_up   <- dat$post95 * dat$sulfur_mean0
  dat$z_cnty <- dat$post95 * dat$sulfur_cnty_nonup_mean0

  # ── Diagnostics (decision point) ──
  n_util_cm <- dplyr::n_distinct(dat$PWSID[dat[[CN]] > 0])
  if (n_util_cm == 0) stop("0 utilities with county mines > 0 — stop and ask.")
  cat(sprintf("Utilities with county mines > 0 in some year: %d of %d; obs share > 0: %.3f; mean mines %.2f (upstream %.2f)\n",
              n_util_cm, dplyr::n_distinct(dat$PWSID), mean(dat[[CN]] > 0), mean(dat[[CN]]), mean(dat[[UP]])))
  cat(sprintf("Mean county HUC set size %.1f; mean counties %.2f; share with empty set %.3f\n",
              mean(dat$n_hucs_cnty_nonup), mean(dat$n_counties), mean(dat$n_hucs_cnty_nonup == 0)))
  cat(sprintf("corr(sulfur_mean0, county sulfur) = %.2f; corr(z_up, z_cnty) = %.2f\n",
              cor(dat$sulfur_mean0, dat$sulfur_cnty_nonup_mean0), cor(dat$z_up, dat$z_cnty)))
  r_up <- resid(fixest::feols(as.formula(paste("z_up ~ num_facilities |", fe_state_yr)), dat))
  r_cn <- resid(fixest::feols(as.formula(paste("z_cnty ~ num_facilities |", fe_state_yr)), dat))
  cat(sprintf("partial corr(z_up, z_cnty | state x year FE) = %.2f\n", cor(r_up, r_cn)))
  fs_alone_f <- f_clustered(dat, fe_state_yr, endog = CN, instr = "post95:sulfur_cnty_nonup_mean0")
  fs_all <- fs_stats_cnty(dat, fe_state_yr)
  sw_up <- sw_f(dat, UP, CN, c("z_up", "z_cnty"), fe_state_yr)
  sw_cn <- sw_f(dat, CN, UP, c("z_up", "z_cnty"), fe_state_yr)
  cat(sprintf("First stage (state x year FE): alone county F %.2f | joint F up %.2f / county %.2f | SW F up %.2f / county %.2f\n",
              fs_alone_f, fs_all$up$joint_f, fs_all$dn$joint_f, sw_up, sw_cn))
  if (any(c(sw_up, sw_cn) < 10) || fs_alone_f < 10) {
    msg <- sprintf("WEAK-INSTRUMENT WARNING [%s]: alone F %.2f; SW F up %.2f, county %.2f (one or more < 10)",
                   EXCL, fs_alone_f, sw_up, sw_cn)
    weak_warn <- c(weak_warn, msg); cat(msg, "\n")
  }

  # ── First-stage table ──
  fs_notes_fn <- function(extra) notes_k2(paste0(
    "The dependent variable is the number of active coal mines in watersheds within two flow ",
    "steps upstream of the utility's intake (column 1) or in the county watersheds described ",
    "below (column 2), each summed across those watersheds. ", first_instr_sentence,
    county_sentence(EXCL, TRUE), sample_clause), extra = extra)
  render_coef_table_k2(
    rows = list(
      list(label = k2_dict_cnty[["z_up"]],   terms = list(get_term(fs_all$up$fs, "z_up"),   get_term(fs_all$dn$fs, "z_up"))),
      list(label = k2_dict_cnty[["z_cnty"]], terms = list(get_term(fs_all$up$fs, "z_cnty"), get_term(fs_all$dn$fs, "z_cnty")))
    ),
    col_headers = c("Upstream coal mines (sum)", "County coal mines outside upstream watersheds (sum)"),
    fe_list     = list("Utility" = c(TRUE, TRUE), "State $\\times$ year" = c(TRUE, TRUE)),
    f_rows      = list("First-stage F-statistic (joint)" = c(fs_all$up$joint_f, fs_all$dn$joint_f),
                       "Sanderson-Windmeijer F-statistic" = c(sw_up, sw_cn)),
    n_obs       = c(nobs(fs_all$up$fs), nobs(fs_all$dn$fs)),
    n_utils     = c(length(fixest::fixef(fs_all$up$fs)$PWSID), length(fixest::fixef(fs_all$dn$fs)$PWSID)),
    label       = paste0("tab:fs_dwnstrm_minevio_ivsum", SFX),
    title       = "First stage: effect of the Acid Rain Program on upstream and county coal mines",
    outfile     = paste0("fs_dwnstrm_minevio_ivsum", SFX),
    note_text_fn = fs_notes_fn, notes_present = notes_present_panel,
    label_w_cm  = 6.5, data_w_cm = 3
  )

  # ── Alone and joint panels ──
  for (nm in names(fam)) {
    f <- fam[[nm]]
    stem_out <- paste0(f$stem, SFX)
    ttl_alone <- paste0("Effect of county coal mines outside upstream watersheds on ", f$tail)
    ttl_joint <- paste0("Effect of upstream and county coal mines on ", f$tail)

    ra <- render_panel_k2(
      dat = dat, outcomes = f$oc, fe_specs = f$fe, dict = k2_dict_cnty,
      coalvar = CN, instr_str = "post95:sulfur_cnty_nonup_mean0",
      title = ttl_alone, label = paste0("tab:", stem_out, "_alone"), outfile = paste0(stem_out, "_alone"),
      depvar_sentence = depvar_note(f$kind, EXCL, FALSE),
      compact_layout = TRUE, superheader = f$sh, notes_present = notes_present_panel
    )
    rj <- render_panel_k2_cnty(
      dat = dat, outcomes = f$oc, fe_specs = f$fe, dict = k2_dict_cnty,
      title = ttl_joint, label = paste0("tab:", stem_out, "_joint"), outfile = paste0(stem_out, "_joint"),
      depvar_sentence = depvar_note(f$kind, EXCL, TRUE),
      superheader = f$sh, notes_present = notes_present_panel
    )
    if (nm %in% c("mr", "enf")) {
      for (r in list(ra, rj)) {
        stopifnot(length(unique(r$n_obs)) == 1, length(unique(r$n_utils)) == 1,
                  r$n_obs[1] == 10641, r$n_utils[1] == 565)
      }
    }

    col_oc <- rep(names(f$oc), each = length(f$fe)); col_fe <- rep(f$fe, times = length(f$oc))
    for (j in seq_along(col_oc)) {
      ta <- get_term(ra$iv_list[[j]], CN)
      tjc <- get_term(rj$iv_list[[j]], CN); tju <- get_term(rj$iv_list[[j]], UP)
      ci_j <- confint(rj$iv_list[[j]], parm = paste0("fit_", CN), level = 0.95)
      summ_all[[length(summ_all) + 1]] <- data.frame(
        excl = EXCL, family = nm, outcome = col_oc[j],
        fe = ifelse(grepl("STATE_CODE", col_fe[j]), "st x yr", "util+yr"),
        alone_est = round(ta$est, 2), alone_se = round(ta$se, 2), alone_p = round(ta$pval, 3),
        joint_cnty_est = round(tjc$est, 2), joint_cnty_se = round(tjc$se, 2),
        joint_cnty_p = round(tjc$pval, 3),
        joint_up_est = round(tju$est, 2), joint_up_se = round(tju$se, 2), joint_up_p = round(tju$pval, 3),
        main_up_est = round(get_term(single_iv(dat, col_oc[j], col_fe[j]), UP)$est, 2))
    }
  }
}

# ── 5. Console summary ───────────────────────────────────────────────────
summ <- do.call(rbind, summ_all)
options(width = 250)
cat("\n=============== SUMMARY ===============\n")
if (length(weak_warn)) { cat("!!! ", paste(weak_warn, collapse = "\n!!! "), "\n", sep = "") }
print(summ, row.names = FALSE)
for (ex in unique(summ$excl)) {
  s <- summ[summ$excl == ex, ]
  cat(sprintf("[%s] county coef significant at 10%%: alone %d / %d, joint %d / %d\n", ex,
              sum(s$alone_p < 0.1), nrow(s), sum(s$joint_cnty_p < 0.1), nrow(s)))
}
cat("\n=== run_k2_county_tables.r DONE ===\n")
