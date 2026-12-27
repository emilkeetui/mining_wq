# ============================================================
# Script: enforcement_mr_mcl_national_costs.r
# Purpose: Share of MR and MCL violation utility-years receiving each type of
#          enforcement action (all community water systems, 1985-2005).
#          The mean-cost column was removed 2026-12-20: per-case ECHO federal
#          means cannot be extrapolated to the thousands of SDWIS actions
#          (plan: ~/.claude/plans/enforcement-expected-cost-estimation.md).
# Inputs:
#   clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet  (utility-year x category flags)
# Outputs:
#   output/sum/enforcement_mr_mcl_national_costs.tex
#   output/sum/enforcement_mr_mcl_national_costs_present.tex
#   output/sum/enforcement_mr_mcl_national_costs_slide_present.tex  (Brattle talk:
#     sub-category names listed without their percentages, without the
#     informal court and no-action rows, and with names that separate the
#     formal from the informal actions)
# Author: EK  Date: 2026-12-20
# ============================================================

.libPaths(c("C:/Users/ek559/AppData/Local/R/win-library/4.6", "Z:/ek559/RPackages"))
library(arrow)
library(data.table)

ROOT <- "Z:/ek559/mining_wq"
setwd(ROOT)

flags_path   <- "clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet"
out_path     <- "output/sum/enforcement_mr_mcl_national_costs.tex"
out_path_pre <- "output/sum/enforcement_mr_mcl_national_costs_present.tex"
out_path_slide <- "output/sum/enforcement_mr_mcl_national_costs_slide_present.tex"
stopifnot(file.exists(flags_path))
for (p in c(out_path, out_path_pre, out_path_slide)) {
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

# ── 2. Sanity checks against known values ────────────────────────────────────
stopifnot(round(rate("f_any", "MR"), 1) == 70.5,      round(rate("f_any", "MCL"), 1) == 82.0,
          round(rate("f_formal", "MR"), 1) == 10.9,   round(rate("f_formal", "MCL"), 1) == 18.2,
          round(rate("f_informal", "MR"), 1) == 68.0, round(rate("f_informal", "MCL"), 1) == 78.6)
cat("Sanity checks passed (shares match expected values)\n")

# ── 3. Rows ──────────────────────────────────────────────────────────────────
pct_digits <- 1
mk_row <- function(label, flag, bold = FALSE, indent = FALSE)
  list(label = label, flag = flag, bold = bold, indent = indent,
       mr = rate(flag, "MR"), mcl = rate(flag, "MCL"))
sub_rows <- function(cols) {
  rs <- lapply(seq_along(group_levels), function(i)
    mk_row(group_levels[i], cols[i], indent = TRUE))
  Filter(function(r) max(round(r$mr, pct_digits), round(r$mcl, pct_digits)) > 0, rs)
}
row_any      <- mk_row("Any enforcement",      "f_any",      bold = TRUE)
row_formal   <- mk_row("Formal enforcement",   "f_formal",   bold = TRUE)
row_informal <- mk_row("Informal enforcement", "f_informal", bold = TRUE)
rows_formal   <- sub_rows(grp_cols_f)
rows_informal <- sub_rows(grp_cols_i)

# ── 4. LaTeX ─────────────────────────────────────────────────────────────────
fn <- function(x) format(as.integer(x), big.mark = ",")
max_int_digits <- max(sapply(c(list(row_any, row_formal, row_informal), rows_formal, rows_informal),
  function(r) nchar(sub("\\..*", "", sprintf(paste0("%.", pct_digits, "f"), c(r$mr, r$mcl))))))
# Right-justified decimals: pad shorter integer parts with \phantom{0}, so the
# centred columns are decimal-aligned
fr <- function(x) {
  s <- sprintf(paste0("%.", pct_digits, "f"), x)
  paste0(paste(rep("\\phantom{0}", max_int_digits - nchar(sub("\\..*", "", s))), collapse = ""), s)
}
make_row <- function(r, show_pct = TRUE) {
  lab <- r$label
  if (r$bold)   lab <- paste0("\\textbf{", lab, "}")
  if (r$indent) lab <- paste0("\\hspace{1em}", lab)
  if (!show_pct) return(paste0(lab, " & & \\\\"))
  paste0(lab, " & ", fr(r$mr), " & ", fr(r$mcl), " \\\\")
}

w_label <- 6.2
w_num   <- 2.8
# label + two share columns, plus 2 x 4pt tabcolsep per column
table_width <- function(w_lab) paste0(round(w_lab + 2 * w_num + 2 * 3 * 4 * 2.54 / 72.27, 4), "cm")
w_label_slide <- 7.6  # wider, so the longer slide names stay on one line
make_col_spec <- function(w_lab) paste0(">{\\raggedright\\arraybackslash}p{", w_lab, "cm} ",
                   "*{2}{>{\\centering\\arraybackslash}p{", w_num, "cm}}")
# Slide version: rename sub-rows by what SDWIS files under each EPA category, and
# leave out informal court action (<= 0.2% of utility-years, mostly hook-up bans)
# and no action taken
slide_names_formal   <- c("Administrative orders" = "Final administrative orders",
                          "Court action" = "Consent decrees, civil and criminal cases")
slide_names_informal <- c("Administrative orders" = "Proposed orders and show-cause hearings")
slide_drop_informal  <- c("Court action", "No action taken / case closed")
relabel <- function(rows, new_names) lapply(rows, function(r) {
  if (r$label %in% names(new_names)) r$label <- new_names[[r$label]]
  r
})
rows_formal_slide   <- relabel(rows_formal, slide_names_formal)
rows_informal_slide <- relabel(Filter(function(r) !r$label %in% slide_drop_informal, rows_informal),
                               slide_names_informal)
make_body <- function(show_sub_pct = TRUE, sub_formal = rows_formal, sub_informal = rows_informal,
                      w_lab = w_label) c(
  paste0("\\begin{tabular}{", make_col_spec(w_lab), "}"),
  "\\toprule",
  " & \\multicolumn{1}{c}{\\textbf{MR violations}} & \\multicolumn{1}{c}{\\textbf{MCL violations}} \\\\",
  " & \\multicolumn{1}{c}{\\textbf{\\%}} & \\multicolumn{1}{c}{\\textbf{\\%}} \\\\",
  "\\midrule",
  make_row(row_any),
  "\\midrule",
  make_row(row_formal),
  sapply(sub_formal, make_row, show_pct = show_sub_pct),
  "\\midrule",
  make_row(row_informal),
  sapply(sub_informal, make_row, show_pct = show_sub_pct),
  "\\bottomrule",
  "\\end{tabular}"
)

note <- paste0(
  "\\textit{Notes:} All community water systems in the United States, 1985--2005, all contaminants. ",
  "A utility-year is an MR (MCL) violation year if the utility had at least one monitoring and ",
  "reporting (maximum contaminant level) violation beginning that year. The percentage is the share ",
  "of such utility-years (", fn(n_mr), " MR and ", fn(n_mcl), " MCL) in which at least one of those ",
  "violations was linked to an enforcement action of the given type. Formal and informal enforcement ",
  "follow the EPA classification of each enforcement action, and any enforcement is a utility-year ",
  "with either. Rows may overlap, because one utility-year can receive several action types. ",
  "Notices of violation include reminder notices. Court action covers civil and criminal cases, ",
  "consent decrees, judgments, and injunctions. No action taken records intentional no-action, ",
  "unresolved violations, dropped cases, and variances.")

table_shell <- function(label, title, body_lines, note_text, total_w = table_width(w_label)) {
  c("\\begin{table}[htbp]",
    "\\centering",
    paste0("\\begin{minipage}{", total_w, "}"),
    paste0("\\caption{\\label{", label, "} ", title, "}"),
    "\\end{minipage}",
    "\\small",
    "{\\setlength{\\tabcolsep}{4pt}%",
    body_lines,
    "}",
    if (!is.null(note_text)) c(
      paste0("\\begin{minipage}{", total_w, "}"),
      "\\vspace{4pt}", "\\footnotesize", "\\raggedright", note_text,
      "\\end{minipage}"),
    "\\end{table}")
}
title <- "Enforcement of MR and MCL violations, all community water systems, 1985--2005"
hdr <- c("% ============================================================",
         "% Table: Enforcement of MR and MCL violations, all CWS, 1985-2005",
         paste0("% N: MR utility-years = ", fn(n_mr), "; MCL utility-years = ", fn(n_mcl)),
         "% Generated by code/coal_mining_water_quality/enforcement_mr_mcl_national_costs.r",
         "% ============================================================")
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national_costs", title, make_body(), note)), out_path)
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national_costs", title, make_body(), NULL)), out_path_pre)
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national_costs_slide", title,
                                  make_body(show_sub_pct = FALSE,
                                            sub_formal = rows_formal_slide,
                                            sub_informal = rows_informal_slide,
                                            w_lab = w_label_slide), NULL,
                                  total_w = table_width(w_label_slide))), out_path_slide)
for (p in c(out_path, out_path_pre, out_path_slide))
  cat(sprintf("Written %s (%d lines)\n", p, length(readLines(p))))
stopifnot(!any(grepl("e[+-][0-9]", readLines(out_path))), !any(grepl("\\$\\^\\{[abc]\\}", readLines(out_path))))
cat("=== DONE ===\n")
