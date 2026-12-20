# ============================================================
# Script: enforcement_mr_mcl_national_costs.r
# Purpose: Share of MR and MCL violation utility-years receiving each type of
#          enforcement action (all community water systems, 1985-2005) next to
#          the mean cost of that action type in 2005 dollars. Costs come from
#          ECHO ICIS-FE&C federal case conclusions where the action has a
#          dollar amount, and from the EPA public notification rule estimate
#          otherwise. Combines the slide 13 and slide 14 tables of the
#          Brattle job talk.
# Inputs:
#   clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet  (utility-year x category flags)
#   clean_data/cws_data/icis_fec_pws_conclusions_1985_2005.parquet  (ECHO case conclusions, 2005 $)
#   clean_data/cpi_u_annual.csv  (BLS CPI-U annual mean)
# Outputs:
#   output/sum/enforcement_mr_mcl_national_costs.tex
#   output/sum/enforcement_mr_mcl_national_costs_present.tex
# Author: EK  Date: 2026-12-20
# ============================================================

.libPaths(c("C:/Users/ek559/AppData/Local/R/win-library/4.6", "Z:/ek559/RPackages"))
library(arrow)
library(data.table)

ROOT <- "Z:/ek559/mining_wq"
setwd(ROOT)

flags_path   <- "clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet"
fec_path     <- "clean_data/cws_data/icis_fec_pws_conclusions_1985_2005.parquet"
out_path     <- "output/sum/enforcement_mr_mcl_national_costs.tex"
out_path_pre <- "output/sum/enforcement_mr_mcl_national_costs_present.tex"
stopifnot(file.exists(flags_path), file.exists(fec_path))
for (p in c(out_path, out_path_pre)) {
  if (file.exists(p)) cat("WARNING:", p, "already exists -- overwriting\n")
}

# ── 1. Shares of utility-years (cached flags from enforcement_mr_mcl_national.r) ──
cells <- as.data.table(arrow::read_parquet(flags_path))
stopifnot(is.character(cells$PWSID), is.integer(cells$year))
group_levels <- c("Notices of violation", "Public notification", "Boil water orders",
                  "Meetings, site and technical visits", "Compliance agreements",
                  "Administrative orders", "Penalties", "Court action",
                  "No action taken / case closed", "Other")
grp_cols_f <- paste0("gF", seq_along(group_levels))
grp_cols_i <- paste0("gI", seq_along(group_levels))
n_mr  <- cells[violation_category == "MR",  .N]
n_mcl <- cells[violation_category == "MCL", .N]
cat("Utility-years: MR", n_mr, " MCL", n_mcl, "\n")
stopifnot(n_mr == 176597, n_mcl == 60126)

rate <- function(flag, cat_code) 100 * mean(cells[violation_category == cat_code][[flag]])

# ── 2. Mean costs, 2005 dollars ──────────────────────────────────────────────
fec <- as.data.table(arrow::read_parquet(fec_path))
# A federal consent decree over a failure to filter a surface water supply is a
# treatment-technique (health-based) case; ECHO codes it only as a notification violation
fec[CASE_NUMBER == "02-1997-0043", health_based := TRUE]
fec[, tot_2005 := fed_penalty_2005 + compliance_cost_2005]
fec_pos <- fec[!is.na(health_based) & tot_2005 > 0]
echo_mean <- function(act, hb) fec_pos[action == act & health_based == hb, mean(tot_2005)]

cpi <- fread("clean_data/cpi_u_annual.csv")
pn_mean <- 329.08 * cpi[year == 2005, cpi_u] / cpi[year == 2000, cpi_u]  # 65 FR 25982, 2000 $

# Stand-in for informal court action (mostly state default judgments, which carry
# no recorded amounts): federal consent decree penalty only, excluding the NYC
# filtration decree, whose scale is unlike a small-system default judgment
jdc_pen <- fec[action == "Judicial consent decree" & CASE_NUMBER != "02-1997-0043" &
                 !is.na(health_based) & fed_penalty_2005 > 0]
proxy_mean <- function(hb) jdc_pen[health_based == hb, mean(fed_penalty_2005)]

# group index -> list(mr, mcl, src), separately by panel;
# src "a" = ECHO, "b" = EPA estimate, "c" = federal stand-in for an informal action.
# Informal administrative orders (show-cause hearings, proposed orders) get no cost.
pn_cost <- list(mr = pn_mean, mcl = pn_mean, src = "b")
cost_map_formal <- list(
  "2" = pn_cost,
  "6" = list(mr = echo_mean("Administrative compliance order", FALSE),
             mcl = echo_mean("Administrative compliance order", TRUE), src = "a"),
  "7" = list(mr = echo_mean("Administrative penalty order", FALSE),
             mcl = echo_mean("Administrative penalty order", TRUE), src = "a"),
  "8" = list(mr = echo_mean("Judicial consent decree", FALSE),
             mcl = echo_mean("Judicial consent decree", TRUE), src = "a"))
cost_map_informal <- list(
  "2" = pn_cost,
  "8" = list(mr = proxy_mean(FALSE), mcl = proxy_mean(TRUE), src = "c"))

# ── 3. Sanity checks against known values ────────────────────────────────────
stopifnot(round(cost_map_formal[["6"]]$mr) == 18388, round(cost_map_formal[["6"]]$mcl) == 103706,
          round(cost_map_formal[["7"]]$mr) == 32385, round(cost_map_formal[["7"]]$mcl) == 37995,
          round(cost_map_formal[["8"]]$mr) == 70051, round(cost_map_formal[["8"]]$mcl) == 135950192,
          round(cost_map_informal[["8"]]$mr) == 63756, round(cost_map_informal[["8"]]$mcl) == 65930,
          round(pn_mean) == 373)
stopifnot(round(rate("f_any", "MR"), 1) == 70.5,      round(rate("f_any", "MCL"), 1) == 82.0,
          round(rate("f_formal", "MR"), 1) == 10.9,   round(rate("f_formal", "MCL"), 1) == 18.2,
          round(rate("f_informal", "MR"), 1) == 68.0, round(rate("f_informal", "MCL"), 1) == 78.6)
cat("Sanity checks passed (cost means and shares match expected values)\n")

# ── 4. Rows ──────────────────────────────────────────────────────────────────
pct_digits <- 1
mk_row <- function(label, flag, idx = NA, cmap = NULL, bold = FALSE, indent = FALSE)
  list(label = label, flag = flag, idx = idx, cmap = cmap, bold = bold, indent = indent,
       mr = rate(flag, "MR"), mcl = rate(flag, "MCL"))
sub_rows <- function(cols, cmap) {
  rs <- lapply(seq_along(group_levels), function(i)
    mk_row(group_levels[i], cols[i], idx = i, cmap = cmap, indent = TRUE))
  Filter(function(r) max(round(r$mr, pct_digits), round(r$mcl, pct_digits)) > 0, rs)
}
row_any      <- mk_row("Any enforcement",      "f_any",      bold = TRUE)
row_formal   <- mk_row("Formal enforcement",   "f_formal",   bold = TRUE)
row_informal <- mk_row("Informal enforcement", "f_informal", bold = TRUE)
rows_formal   <- sub_rows(grp_cols_f, cost_map_formal)
rows_informal <- sub_rows(grp_cols_i, cost_map_informal)

# ── 5. LaTeX ─────────────────────────────────────────────────────────────────
fn <- function(x) format(as.integer(x), big.mark = ",")
max_int_digits <- max(sapply(c(list(row_any, row_formal, row_informal), rows_formal, rows_informal),
  function(r) nchar(sub("\\..*", "", sprintf(paste0("%.", pct_digits, "f"), c(r$mr, r$mcl))))))
fr <- function(x) {
  s <- sprintf(paste0("%.", pct_digits, "f"), x)
  paste0(paste(rep("\\phantom{0}", max_int_digits - nchar(sub("\\..*", "", s))), collapse = ""), s)
}
dash <- "\\multicolumn{1}{c}{--}"
mean_cell <- function(r, which) {
  if (is.na(r$idx)) return("")                       # total rows: no mean
  cm <- r$cmap[[as.character(r$idx)]]
  if (is.null(cm)) return(dash)                      # no dollar amount in ECHO or EPA estimates
  paste0(formatC(round(cm[[which]]), format = "d", big.mark = ","), "$^{", cm$src, "}$")
}
make_row <- function(r) {
  lab <- r$label
  if (r$bold)   lab <- paste0("\\textbf{", lab, "}")
  if (r$indent) lab <- paste0("\\hspace{1em}", lab)
  paste0(lab, " & ", fr(r$mr), " & ", mean_cell(r, "mr"), " & ", fr(r$mcl), " & ",
         mean_cell(r, "mcl"), " \\\\")
}

col_spec <- paste0(">{\\raggedright\\arraybackslash}p{6.2cm} ",
                   ">{\\centering\\arraybackslash}p{1.2cm} r ",
                   ">{\\centering\\arraybackslash}p{1.2cm} r")
body <- c(
  paste0("\\begin{tabular}{", col_spec, "}"),
  "\\toprule",
  " & \\multicolumn{2}{c}{\\textbf{MR violations}} & \\multicolumn{2}{c}{\\textbf{MCL violations}} \\\\",
  "\\cmidrule(lr){2-3} \\cmidrule(lr){4-5}",
  " & \\multicolumn{1}{c}{\\textbf{\\%}} & \\multicolumn{1}{c}{\\textbf{Mean}} & \\multicolumn{1}{c}{\\textbf{\\%}} & \\multicolumn{1}{c}{\\textbf{Mean}} \\\\",
  "\\midrule",
  make_row(row_any),
  "\\midrule",
  make_row(row_formal),
  sapply(rows_formal, make_row),
  "\\midrule",
  make_row(row_informal),
  sapply(rows_informal, make_row),
  "\\bottomrule",
  "\\end{tabular}"
)

legend_short <- paste0(
  "Mean is the average cost in 2005 dollars of an action with a positive amount; -- means no cost is available. ",
  "$^{a}$ ECHO federal enforcement cases. $^{b}$ EPA rule estimate. ",
  "$^{c}$ Federal consent decree penalty as a stand-in; no costs are recorded for state default judgments.")
note <- paste0(
  "\\textit{Notes:} All community water systems in the United States, 1985--2005, all contaminants. ",
  "A utility-year is an MR (MCL) violation year if the utility had at least one monitoring and ",
  "reporting (maximum contaminant level) violation beginning that year. The percentage is the share ",
  "of such utility-years (", fn(n_mr), " MR and ", fn(n_mcl), " MCL) in which at least one of those ",
  "violations was linked to an enforcement action of the given type. Formal and informal enforcement ",
  "follow the EPA classification of each enforcement action, and any enforcement is a utility-year ",
  "with either. Rows may overlap, because one utility-year can receive several action types. ",
  "Mean is the average cost, in 2005 dollars, of an action of that type with a positive amount, ",
  "shown separately for MR and MCL cases. ",
  "$^{a}$ Federal civil cases against public water systems settled in federal fiscal years 1985--2005, ",
  "from EPA's ECHO enforcement case data: administrative orders are the compliance cost ",
  "of administrative compliance orders, penalties are the penalty plus compliance cost of ",
  "administrative penalty orders, and court action is the penalty plus compliance cost of judicial ",
  "consent decrees. Cases are classified as MCL if they cite a health-based violation, and a ",
  "consent decree over a failure to filter a surface water supply is classified as MCL. ",
  "$^{b}$ EPA estimate of the cost per system with a violation of public notification. ",
  "$^{c}$ Informal court actions are mostly state default judgments, for which no amounts are ",
  "recorded; the mean shown is the penalty alone in the federal consent decrees above, excluding one ",
  "filtration consent decree against a large city system. ",
  "Informal administrative orders are show-cause hearings and proposed orders, which carry no cost ",
  "to comply of their own. -- indicates that no cost is available. ",
  "State enforcement actions are not recorded with costs. ",
  "Notices of violation include reminder notices. Court action covers civil and criminal cases, ",
  "consent decrees, judgments, and injunctions. No action taken records intentional no-action, ",
  "unresolved violations, dropped cases, and variances.")

total_w <- "15.5cm"
table_shell <- function(label, title, body_lines, note_text) {
  c("\\begin{table}[htbp]",
    "\\centering",
    paste0("\\begin{minipage}{", total_w, "}"),
    paste0("\\caption{\\label{", label, "} ", title, "}"),
    "\\end{minipage}",
    "\\small",
    "{\\setlength{\\tabcolsep}{4pt}%",
    body_lines,
    "}",
    c(paste0("\\begin{minipage}{", total_w, "}"),
      "\\vspace{4pt}", "\\footnotesize", "\\raggedright", note_text,
      "\\end{minipage}"),
    "\\end{table}")
}
title <- "Enforcement of MR and MCL violations and mean cost of enforcement, all community water systems, 1985--2005"
hdr <- c("% ============================================================",
         "% Table: Enforcement of MR and MCL violations and mean cost, all CWS, 1985-2005",
         paste0("% N: MR utility-years = ", fn(n_mr), "; MCL utility-years = ", fn(n_mcl)),
         "% Generated by code/coal_mining_water_quality/enforcement_mr_mcl_national_costs.r",
         "% ============================================================")
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national_costs", title, body, note)), out_path)
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national_costs", title, body, legend_short)), out_path_pre)
for (p in c(out_path, out_path_pre))
  cat(sprintf("Written %s (%d lines)\n", p, length(readLines(p))))
stopifnot(!any(grepl("e[+-][0-9]", readLines(out_path))))
cat("=== DONE ===\n")
