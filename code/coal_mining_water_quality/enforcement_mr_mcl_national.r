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
noact_label  <- "No action taken / case closed"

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
enf[, f_any_ex   := is_enf & grp != noact_label]
grp_cols <- paste0("g", seq_along(group_levels))
for (i in seq_along(group_levels)) set(enf, j = grp_cols[i], value = enf$grp %in% group_levels[i])
flag_cols <- c("f_formal", "f_informal", "f_any", "f_any_ex", grp_cols)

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

rows <- c(
  list(row_spec("Formal",   "f_formal",   bold = TRUE),
       row_spec("Informal", "f_informal", bold = TRUE),
       row_spec("Any",      "f_any",      bold = TRUE),
       row_spec("Any, excluding no-action codes", "f_any_ex", bold = TRUE)),
  lapply(seq_along(group_levels), function(i)
    row_spec(group_levels[i], grp_cols[i], indent = TRUE))
)

# Drop the catch-all row when no code falls into it
rows <- Filter(function(r) !(r$label == "Other" && r$mr$cnt == 0 && r$mcl$cnt == 0), rows)
cat("\n=== Results (% , N) ===\n")
for (r in rows) cat(sprintf("%-38s MR %6.2f %8s | MCL %6.2f %8s\n", r$label,
                            r$mr$rate, format(r$mr$cnt, big.mark = ","),
                            r$mcl$rate, format(r$mcl$cnt, big.mark = ",")))

# Sanity checks from the plan
chk_ok <- TRUE
for (cc in c("mr", "mcl")) {
  s <- function(f) rows[[which(sapply(rows, `[[`, "flag") == f)]][[cc]]$rate
  if (s("f_any") + 1e-9 < max(s("f_formal"), s("f_informal"))) chk_ok <- FALSE
  for (g in intersect(grp_cols, sapply(rows, `[[`, "flag"))) if (s(g) > s("f_any") + 1e-9) chk_ok <- FALSE
}
stopifnot(chk_ok)
cat("Sanity checks passed (Any >= Formal/Informal; every sub-type <= Any)\n")

# ── 7. LaTeX ─────────────────────────────────────────────────────────────────
fn <- function(x) format(as.integer(x), big.mark = ",")
# Right-justified decimals: pad shorter integer parts with \phantom{0}
fr <- function(x) {
  s <- sprintf("%.2f", x)
  int_digits <- nchar(sub("\\..*", "", s))
  paste0(paste(rep("\\phantom{0}", 3 - int_digits), collapse = ""), s)
}

make_row <- function(r) {
  lab <- r$label
  if (r$bold)   lab <- paste0("\\textbf{", lab, "}")
  if (r$indent) lab <- paste0("\\hspace{1em}", lab)
  paste0(lab, " & ", fr(r$mr$rate), " & ", fn(r$mr$cnt),
         " & ", fr(r$mcl$rate), " & ", fn(r$mcl$cnt), " \\\\")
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
w_num   <- 1.6
total_w <- paste0(round(w_label + 4 * w_num + 2 * 5 * 4 * 2.54 / 72.27, 4), "cm")
col_spec <- paste0(">{\\raggedright\\arraybackslash}p{", w_label, "cm} ",
                   "*{4}{>{\\raggedleft\\arraybackslash}p{", w_num, "cm}}")

body <- c(
  paste0("\\begin{tabular}{", col_spec, "}"),
  "\\toprule",
  " & \\multicolumn{2}{c}{\\textbf{MR violation years}} & \\multicolumn{2}{c}{\\textbf{MCL violation years}} \\\\",
  "\\cmidrule(lr){2-3}\\cmidrule(lr){4-5}",
  " & \\textbf{\\%} & \\textbf{N} & \\textbf{\\%} & \\textbf{N} \\\\",
  "\\midrule",
  paste0("Utility-years & & ", fn(n_mr), " & & ", fn(n_mcl), " \\\\"),
  "\\midrule",
  sapply(rows[1:4], make_row),
  "\\midrule",
  sapply(rows[-(1:4)], make_row),
  "\\bottomrule",
  "\\end{tabular}"
)

note <- paste0(
  "\\textit{Notes:} All community water systems in the United States, 1985--2005, all contaminants. ",
  "A utility-year is an MR (MCL) violation year if the utility had at least one monitoring and ",
  "reporting (maximum contaminant level) violation beginning that year. The share is the fraction ",
  "of such utility-years in which at least one of those violations was linked to an enforcement ",
  "action of the given type; N is the number of such utility-years. Formal and Informal follow the ",
  "EPA classification of enforcement actions, and Any is a utility-year with either. Informal ",
  "includes records of intentional no-action, unresolved violations, dropped cases, and variances; ",
  "Any, excluding no-action codes removes utility-years whose only linked actions are of this kind. ",
  "The lower rows group actions by type and may overlap, because one utility-year can receive ",
  "several action types, so they need not sum to Any. Notices of violation include reminder notices. ",
  "Court action covers civil and criminal cases, consent decrees, judgments, and injunctions.")

title <- "Enforcement of MR and MCL violations, all community water systems, 1985--2005"
hdr <- c("% ============================================================",
         "% Table: Enforcement of MR and MCL violations, all CWS, 1985-2005",
         paste0("% N: MR utility-years = ", fn(n_mr), "; MCL utility-years = ", fn(n_mcl)),
         "% Generated by code/coal_mining_water_quality/enforcement_mr_mcl_national.r",
         "% ============================================================")

writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national", title, total_w, body, note)), out_path)
writeLines(c(hdr, "", table_shell("tab:enforcement_mr_mcl_national", title, total_w, body, NULL)), out_path_pre)
cat("\nWritten:", out_path, "\nWritten:", out_path_pre, "\n=== DONE ===\n")
