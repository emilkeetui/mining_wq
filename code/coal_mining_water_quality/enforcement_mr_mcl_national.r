# ============================================================
# Script: enforcement_mr_mcl_national.r
# Purpose: Share of utility-years receiving each type of enforcement action,
#          separately for MR and MCL violations, for all community water
#          systems (CWS) nationally, 1985-2005, all contaminants. An action
#          counts only if SDWIS links it to a violation of that category in
#          that utility-year.
# Inputs:
#   Z:/ek559/sdwa_violations/SDWA_latest_downloads/SDWA_VIOLATIONS_ENFORCEMENT.parquet
#   Z:/ek559/sdwa_violations/SDWA_latest_downloads/SDWA_PUB_WATER_SYSTEMS.csv
# Outputs:
#   clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet  (utility-year x category flags)
#   output/sum/enforcement_mr_mcl_national.tex
#   output/sum/enforcement_mr_mcl_national_present.tex
# Author: EK  Date: 2026-12-17
# ============================================================

.libPaths(c("C:/Users/ek559/AppData/Local/R/win-library/4.6", "Z:/ek559/RPackages"))
library(arrow)
library(data.table)

ROOT <- "Z:/ek559/mining_wq"
SDWA <- "Z:/ek559/sdwa_violations/SDWA_latest_downloads"
setwd(ROOT)

cache_path   <- "clean_data/cws_data/sdwa_enf_mr_mcl_national.parquet"
out_path     <- "output/sum/enforcement_mr_mcl_national.tex"
out_path_pre <- "output/sum/enforcement_mr_mcl_national_present.tex"
for (p in c(cache_path, out_path, out_path_pre)) {
  if (file.exists(p)) cat("WARNING:", p, "already exists -- overwriting\n")
}

# ── 1. Community water systems ───────────────────────────────────────────────
pws <- fread(file.path(SDWA, "SDWA_PUB_WATER_SYSTEMS.csv"),
             select = c("PWSID", "PWS_TYPE_CODE"), colClasses = "character")
cws_ids <- unique(pws[PWS_TYPE_CODE == "CWS", PWSID])
cat("CWS PWSIDs:", format(length(cws_ids), big.mark = ","), "\n")

# ── 2. Violation x enforcement records, MR and MCL only ──────────────────────
enf <- as.data.table(arrow::read_parquet(
  file.path(SDWA, "SDWA_VIOLATIONS_ENFORCEMENT.parquet"),
  col_select = c("PWSID", "VIOLATION_ID", "VIOLATION_CATEGORY_CODE",
                 "NON_COMPL_PER_BEGIN_DATE", "COMPL_PER_BEGIN_DATE",
                 "ENFORCEMENT_ID", "ENFORCEMENT_ACTION_TYPE_CODE",
                 "ENF_ACTION_CATEGORY")))
enf <- enf[VIOLATION_CATEGORY_CODE %in% c("MR", "MCL") & PWSID %in% cws_ids]

# Dates are MM/DD/YYYY strings; fall back to the compliance-period start date
date_str <- ifelse(is.na(enf$NON_COMPL_PER_BEGIN_DATE) | enf$NON_COMPL_PER_BEGIN_DATE == "",
                   enf$COMPL_PER_BEGIN_DATE, enf$NON_COMPL_PER_BEGIN_DATE)
enf[, year := as.integer(substr(date_str, 7, 10))]
enf <- enf[!is.na(year) & year >= 1985 & year <= 2005]
cat("MR/MCL violation-enforcement rows, CWS, 1985-2005:",
    format(nrow(enf), big.mark = ","), "\n")
stopifnot(is.character(enf$PWSID))

# ── 3. Action-type crosswalk (59 codes seen for MR/MCL violations) ───────────
xwalk_list <- list(
  "Notices of violation"                = c("SIA", "EIA", "SFJ", "EFJ", "SII"),
  "Public notification"                 = c("SIE", "EIE", "SIF", "EIF", "SFG", "EFG"),
  "Boil water orders"                   = c("SFH", "EFH"),
  "Meetings, site and technical visits" = c("SIB", "EIB", "SIC", "EIC", "SID", "EID"),
  "Compliance agreements"               = c("SFK", "EFK"),
  "Administrative orders"               = c("SFL", "EFL", "EF!", "SFN", "EFN", "EF/"),
  "Penalties"                           = c("SFO", "SFM", "EF<", "EF-", "EF="),
  "Court action"                        = c("SFQ", "EFQ", "SF%", "EF%", "SFR", "EFR", "SFV",
                                            "SFW", "SFT", "SFU", "SFS", "EFS", "SF3", "SF5"),
  "No action taken / case closed"       = c("SO6", "EO6", "SO7", "EO7", "SO8", "EO8", "SO+",
                                            "EO+", "SF4", "SOY", "EOY", "SOZ")
)
xwalk <- unlist(lapply(names(xwalk_list), function(g)
  setNames(rep(g, length(xwalk_list[[g]])), xwalk_list[[g]])))
stopifnot(!anyDuplicated(names(xwalk)))
group_levels <- c(names(xwalk_list), "Other")

# ── 4. Row-level flags (only Formal / Informal rows are enforcement) ─────────
enf[, is_enf := ENF_ACTION_CATEGORY %in% c("Formal", "Informal")]
enf[, grp := fifelse(is_enf, xwalk[ENFORCEMENT_ACTION_TYPE_CODE], NA_character_)]
enf[is_enf & is.na(grp), grp := "Other"]

unmapped <- enf[grp == "Other", .N, by = ENFORCEMENT_ACTION_TYPE_CODE][order(-N)]
cat("\nUnmapped action codes sent to 'Other':", nrow(unmapped), "codes,",
    sum(unmapped$N), "rows (",
    sprintf("%.3f", 100 * sum(unmapped$N) / sum(enf$is_enf)), "% of enforcement rows )\n")
if (nrow(unmapped)) print(head(unmapped, 20))

enf[, f_formal   := ENF_ACTION_CATEGORY %in% "Formal"]
enf[, f_informal := ENF_ACTION_CATEGORY %in% "Informal"]
enf[, f_any      := is_enf]
# Action-type x EPA category flags: a group's records are split by the EPA
# Formal/Informal classification of each record (SDWIS files some formal-looking
# codes, e.g. boil water orders, as Informal), so each sub-row nests in its header
grp_cols_f <- paste0("gF", seq_along(group_levels))
grp_cols_i <- paste0("gI", seq_along(group_levels))
for (i in seq_along(group_levels)) {
  set(enf, j = grp_cols_f[i], value = enf$grp %in% group_levels[i] & enf$f_formal)
  set(enf, j = grp_cols_i[i], value = enf$grp %in% group_levels[i] & enf$f_informal)
}
flag_cols <- c("f_formal", "f_informal", "f_any", grp_cols_f, grp_cols_i)

# ── 5. Collapse to utility-year x category cells ─────────────────────────────
cells <- enf[, lapply(.SD, any), by = .(PWSID, year, violation_category = VIOLATION_CATEGORY_CODE),
             .SDcols = flag_cols]
cells[, PWSID := as.character(PWSID)]
cells[, year  := as.integer(year)]
print(cells[, .N, by = violation_category])

den <- cells[, .N, by = violation_category]
n_mr  <- den[violation_category == "MR",  N]
n_mcl <- den[violation_category == "MCL", N]
cat("\nUtility-years with an MR violation :", format(n_mr,  big.mark = ","), "\n")
cat("Utility-years with an MCL violation:", format(n_mcl, big.mark = ","), "\n")
if (n_mcl < 1000 || n_mr < 10000)
  stop("Denominators implausibly small -- check CWS filter / year parsing")

# Cache cell-level flags (PWSID chr, year int) so the table can be rebuilt cheaply
cat("\nCache dtypes:\n"); print(sapply(cells, class))
arrow::write_parquet(cells, cache_path)
chk <- arrow::read_parquet(cache_path)
cat(sprintf("Written %s rows x %d columns to %s\n",
            format(nrow(chk), big.mark = ","), ncol(chk), cache_path))

# ── 6. Shares and counts ─────────────────────────────────────────────────────
stat <- function(flag, cat_code) {
  x <- cells[violation_category == cat_code][[flag]]
  list(rate = 100 * mean(x), cnt = sum(x))
}
row_spec <- function(label, flag, bold = FALSE, indent = FALSE)
  list(label = label, flag = flag, bold = bold, indent = indent,
       mr = stat(flag, "MR"), mcl = stat(flag, "MCL"))

pct_digits <- 1  # percentages shown to one decimal place

# Sub-rows under a header; drop those that round to 0.0 in both columns
# (e.g. the handful of compliance agreements SDWIS files as Informal)
sub_rows <- function(cols) {
  rs <- lapply(seq_along(group_levels), function(i)
    row_spec(group_levels[i], cols[i], indent = TRUE))
  Filter(function(r) max(round(r$mr$rate, pct_digits), round(r$mcl$rate, pct_digits)) > 0, rs)
}

row_any      <- row_spec("Any enforcement",      "f_any",      bold = TRUE)
row_formal   <- row_spec("Formal enforcement",   "f_formal",   bold = TRUE)
row_informal <- row_spec("Informal enforcement", "f_informal", bold = TRUE)
rows_formal   <- sub_rows(grp_cols_f)
rows_informal <- sub_rows(grp_cols_i)
rows <- c(list(row_any, row_formal), rows_formal, list(row_informal), rows_informal)

cat("\n=== Results (% , N) ===\n")
for (r in rows) cat(sprintf("%-38s MR %6.2f %8s | MCL %6.2f %8s\n", r$label,
                            r$mr$rate, format(r$mr$cnt, big.mark = ","),
                            r$mcl$rate, format(r$mcl$cnt, big.mark = ",")))

# Sanity checks: Any >= Formal/Informal; every sub-row <= its own header
chk_ok <- TRUE
for (cc in c("mr", "mcl")) {
  if (row_any[[cc]]$rate + 1e-9 < max(row_formal[[cc]]$rate, row_informal[[cc]]$rate)) chk_ok <- FALSE
  for (r in rows_formal)   if (r[[cc]]$rate > row_formal[[cc]]$rate   + 1e-9) chk_ok <- FALSE
  for (r in rows_informal) if (r[[cc]]$rate > row_informal[[cc]]$rate + 1e-9) chk_ok <- FALSE
}
stopifnot(chk_ok)
cat("Sanity checks passed (Any >= Formal/Informal; every sub-row <= its header)\n")

# ── 7. LaTeX ─────────────────────────────────────────────────────────────────
fn <- function(x) format(as.integer(x), big.mark = ",")
# Right-justified decimals: pad shorter integer parts with \phantom{0}
max_int_digits <- max(sapply(rows, function(r)
  nchar(sub("\\..*", "", sprintf(paste0("%.", pct_digits, "f"), c(r$mr$rate, r$mcl$rate))))))
fr <- function(x) {
  s <- sprintf(paste0("%.", pct_digits, "f"), x)
  int_digits <- nchar(sub("\\..*", "", s))
  paste0(paste(rep("\\phantom{0}", max_int_digits - int_digits), collapse = ""), s)
}

make_row <- function(r) {
  lab <- r$label
  if (r$bold)   lab <- paste0("\\textbf{", lab, "}")
  if (r$indent) lab <- paste0("\\hspace{1em}", lab)
  paste0(lab, " & ", fr(r$mr$rate), " & ", fr(r$mcl$rate), " \\\\")
}

table_shell <- function(label, title, total_w, body_lines, note_text) {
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

w_label <- 6.2
w_num   <- 2.8
# label + two share columns, plus 2 x 4pt tabcolsep per column
total_w <- paste0(round(w_label + 2 * w_num + 2 * 3 * 4 * 2.54 / 72.27, 4), "cm")
col_spec <- paste0(">{\\raggedright\\arraybackslash}p{", w_label, "cm} ",
                   "*{2}{>{\\centering\\arraybackslash}p{", w_num, "cm}}")  # values padded to equal width, so centred = decimal-aligned

body <- c(
  paste0("\\begin{tabular}{", col_spec, "}"),
  "\\toprule",
  " & \\multicolumn{1}{c}{\\textbf{MR violation years}} & \\multicolumn{1}{c}{\\textbf{MCL violation years}} \\\\",
  # Denominators shown in the header: shares are % of these utility-years
  paste0(" & \\multicolumn{1}{c}{\\textbf{\\% of ", fn(n_mr), "}} & \\multicolumn{1}{c}{\\textbf{\\% of ",
         fn(n_mcl), "}} \\\\"),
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

note <- paste0(
  "\\textit{Notes:} All community water systems in the United States, 1985--2005, all contaminants. ",
  "A utility-year is an MR (MCL) violation year if the utility had at least one monitoring and ",
  "reporting (maximum contaminant level) violation beginning that year. Each entry is the percentage ",
  "of such utility-years, whose number is given in the column header, in which at least one of those ",
  "violations was linked to an enforcement action of the given type. Formal and informal enforcement ",
  "follow the EPA classification of each enforcement action, and any enforcement is a utility-year ",
  "with either. The indented rows group actions by type within each class. Some administrative orders ",
  "and court actions are classified by EPA as informal, so these types appear in both panels. Rows ",
  "may overlap, because one utility-year can receive several action types, so they need not sum to ",
  "the panel total. Notices of violation include reminder notices. Court action covers civil and ",
  "criminal cases, consent decrees, judgments, and injunctions. No action taken records intentional ",
  "no-action, unresolved violations, dropped cases, and variances.")

title <- "Enforcement of MR and MCL violations, all community water systems, 1985--2005"
hdr <- c("% ============================================================",
         "% Table: Enforcement of MR and MCL violations, all CWS, 1985-2005",
         paste0("% N: MR utility-years = ", fn(n_mr), "; MCL utility-years = ", fn(n_mcl)),
         "% Generated by code/coal_mining_water_quality/enforcement_mr_mcl_national.r",
         "% ============================================================")

writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national", title, total_w, body, note)), out_path)
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national", title, total_w, body, NULL)), out_path_pre)
cat("\nWritten:", out_path, "\nWritten:", out_path_pre, "\n=== DONE ===\n")
