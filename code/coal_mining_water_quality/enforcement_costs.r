# ============================================================
# Script: enforcement_costs.r
# Purpose: Approximate cost to a utility of each SDWA enforcement action,
#          1985-2005, in 2005 dollars: federal penalties and costs to comply
#          from ECHO ICIS-FE&C federal cases against public water systems,
#          plus EPA rule estimates of public notification, consumer confidence
#          report, and MCL treatment costs. Also prints the 2005-dollar
#          versions of the per-sample self-reporting costs used in the talk.
# Inputs:
#   Z:/ek559/sdwa_violations/ICIS_FEC_case_downloads/case_downloads.zip
#     (ECHO ICIS-FE&C case download, https://echo.epa.gov/files/echodownloads/case_downloads.zip,
#      vintage 2026-12-12)
#   clean_data/cpi_u_annual.csv  (BLS CPI-U, CUUR0000SA0, annual mean of monthly values)
# Outputs:
#   clean_data/cws_data/icis_fec_pws_conclusions_1985_2005.parquet
#   output/sum/enforcement_costs.tex
#   output/sum/enforcement_costs_present.tex
# Author: EK  Date: 2026-12-19
# ============================================================

.libPaths(c("C:/Users/ek559/AppData/Local/R/win-library/4.6", "Z:/ek559/RPackages"))
library(arrow)
library(data.table)

ROOT <- "Z:/ek559/mining_wq"
FEC_ZIP <- "Z:/ek559/sdwa_violations/ICIS_FEC_case_downloads/case_downloads.zip"
setwd(ROOT)

cache_path   <- "clean_data/cws_data/icis_fec_pws_conclusions_1985_2005.parquet"
out_path     <- "output/sum/enforcement_costs.tex"
out_path_pre <- "output/sum/enforcement_costs_present.tex"
for (p in c(cache_path, out_path, out_path_pre)) {
  if (file.exists(p)) cat("WARNING:", p, "already exists -- overwriting\n")
}

# ── 0. CPI-U deflator to 2005 dollars ────────────────────────────────────────
cpi <- fread("clean_data/cpi_u_annual.csv")
stopifnot(all(1976:2005 %in% cpi$year))
to_2005 <- function(x, yr) x * cpi[year == 2005, cpi_u] / cpi$cpi_u[match(yr, cpi$year)]

# ── 1. ICIS-FE&C federal civil cases ─────────────────────────────────────────
fec_files <- c("CASE_PROGRAMS.csv", "CASE_LAW_SECTIONS.csv", "CASE_VIOLATIONS.csv",
               "CASE_ENFORCEMENT_CONCLUSIONS.csv")
tmp <- file.path(tempdir(), "icis_fec")
unzip(FEC_ZIP, files = fec_files, exdir = tmp, overwrite = TRUE)
rd <- function(f) fread(file.path(tmp, f), colClasses = "character", encoding = "Latin-1")

# Cases whose every program is a public water system program: drops UIC, the
# Lead Free Pipes rule, and multimedia cases against industrial defendants
pws_programs <- c("SDWAPWS", "SDWAPWSCO", "SDWAPWSPC")
prog <- rd("CASE_PROGRAMS.csv")
case_prog <- prog[, .(any_pws = any(PROGRAM_CODE %in% pws_programs),
                      all_pws = all(PROGRAM_CODE %in% pws_programs)), by = ACTIVITY_ID]
pws_ids <- case_prog[any_pws & all_pws, ACTIVITY_ID]

# SDWA 1431 emergency orders target whoever contaminates a source (industrial
# sites, military bases), not the water system, so they are not utility costs
law <- rd("CASE_LAW_SECTIONS.csv")
emerg_ids <- unique(law[STATUTE_CODE == "SDWA" & grepl("^1431", LAW_SECTION_CODE), ACTIVITY_ID])
pws_ids <- setdiff(pws_ids, emerg_ids)
cat("PWS federal cases (non-emergency):", format(length(pws_ids), big.mark = ","), "\n")

# Violation type of the case: health-based (MCL / treatment technique) if any
# cited violation is an MCL, SWTR, TCR, microbial, or treatment violation;
# otherwise monitoring, reporting, or notice
hb_codes <- c("PWSMCL", "SWTR", "PWTCR", "MICRO", "TRT")
viol <- rd("CASE_VIOLATIONS.csv")[ACTIVITY_ID %in% pws_ids]
case_viol <- viol[, .(health_based = any(VIOLATION_TYPE_CODE %in% hb_codes)), by = ACTIVITY_ID]

conc <- rd("CASE_ENFORCEMENT_CONCLUSIONS.csv")[ACTIVITY_ID %in% pws_ids]
conc[, settlement_fy := as.integer(SETTLEMENT_FY)]
conc <- conc[!is.na(settlement_fy) & settlement_fy >= 1985 & settlement_fy <= 2005]
num0 <- function(x) { v <- suppressWarnings(as.numeric(x)); v[is.na(v)] <- 0; v }
conc[, fed_penalty := num0(FED_PENALTY_ASSESSED_AMT)]
conc[, compliance_cost := num0(COMPLIANCE_ACTION_COST)]
conc[, fed_penalty_2005 := to_2005(fed_penalty, settlement_fy)]
conc[, compliance_cost_2005 := to_2005(compliance_cost, settlement_fy)]
conc <- merge(conc, case_viol, by = "ACTIVITY_ID", all.x = TRUE)
conc[, action := fcase(ENF_CONCLUSION_ACTION_CODE == "ACO", "Administrative compliance order",
                       ENF_CONCLUSION_ACTION_CODE == "APO", "Administrative penalty order",
                       ENF_CONCLUSION_ACTION_CODE == "CDC", "Judicial consent decree",
                       default = "Other")]
cat("Case conclusions, settlement FY 1985-2005:", format(nrow(conc), big.mark = ","), "\n")
print(conc[, .N, by = .(action, health_based)][order(action, health_based)])
stopifnot(nrow(conc) > 5000)

keep <- conc[, .(ACTIVITY_ID, CASE_NUMBER, ENF_CONCLUSION_ID, ENF_CONCLUSION_NAME, settlement_fy,
                 action, health_based, fed_penalty, compliance_cost, fed_penalty_2005,
                 compliance_cost_2005)]
str(keep)
arrow::write_parquet(keep, cache_path)
cat("Written", format(nrow(arrow::read_parquet(cache_path)), big.mark = ","), "rows to", cache_path, "\n")

# Summary among conclusions with a positive amount
summ <- function(x) {
  x <- x[x > 0]
  list(n = length(x), mean = mean(x), max = max(x))
}
aco_mr  <- summ(conc[action == "Administrative compliance order" & health_based %in% FALSE, compliance_cost_2005])
aco_mcl <- summ(conc[action == "Administrative compliance order" & health_based %in% TRUE,  compliance_cost_2005])
apo_pen <- summ(conc[action == "Administrative penalty order", fed_penalty_2005])
apo_cc  <- summ(conc[action == "Administrative penalty order", compliance_cost_2005])
cdc_pen <- summ(conc[action == "Judicial consent decree", fed_penalty_2005])
cdc_cc  <- summ(conc[action == "Judicial consent decree", compliance_cost_2005])
apo_pen_median <- median(conc[action == "Administrative penalty order" & fed_penalty > 0, fed_penalty_2005])
cat("Median admin penalty (2005$):", round(apo_pen_median), "\n")

# ── 2. EPA rule cost estimates (per system per year) ─────────────────────────
# Public notification rule, 65 FR 25982 (May 4, 2000), Table D, p. 26016-26017:
#   $329.08 per system with a violation; size classes from $167.34 (25-500
#   people) to $40,218.10 (>100,000). No dollar year stated: 2000 assumed.
pn  <- list(mean = to_2005(329.08, 2000), max = to_2005(40218.10, 2000))
# Consumer confidence report rule, 63 FR 44512 (Aug 19, 1998), Cost Summary
#   Table, p. 44523: $442 per system; the highest size-class average is
#   10,001-50,000 people, $8,349,790 / 2,319 systems. 1998 dollars assumed.
ccr <- list(mean = to_2005(442, 1998), max = to_2005(8349790 / 2319, 1998))
# Arsenic rule, 66 FR 6976 (Jan 22, 2001), 1999 dollars, 3% discount rate:
#   Table III.E-1 (p. 7010-7011) annual treatment cost $169.6M (CWS) + $7.0M
#   (NTNCWS); about 3,433 systems need treatment (p. 7011). Table III.E-2:
#   household cost $31.85 on average, $326.82 in systems serving <100 people.
ars_sys <- list(mean = to_2005((169.6e6 + 7.0e6) / 3433, 1999))
ars_hh  <- list(mean = to_2005(31.85, 1999), max = to_2005(326.82, 1999))

# ── 3. Self-reporting per-sample costs used on the talk's monitoring slide ───
cat("\nPer-sample monitoring costs in 2005 dollars:\n")
cat("  Radioactivity, 1976 NIPDWR, $10-$30:", round(to_2005(10, 1976)), "-", round(to_2005(30, 1976)), "\n")
cat("  VOC / pesticides, 1991 Phase II, $150-$180:", round(to_2005(150, 1991)), "-", round(to_2005(180, 1991)), "\n")
cat("  Arsenic, 2001 rule (1999$), $40:", round(to_2005(40, 1999)), "\n")

# ── 4. LaTeX table ───────────────────────────────────────────────────────────
fd <- function(x) if (is.null(x) || is.na(x)) "\\multicolumn{1}{c}{--}" else
  formatC(round(x), format = "d", big.mark = ",")
fn <- function(x) if (is.null(x) || is.na(x)) "\\multicolumn{1}{c}{--}" else
  formatC(x, format = "d", big.mark = ",")
make_row <- function(label, s, indent = TRUE) {
  lab <- if (indent) paste0("\\hspace{1em}", label) else label
  paste0(lab, " & ", fn(s$n), " & ", fd(s$mean), " & ", fd(s$max), " \\\\")
}
panel_head <- function(txt) paste0("\\multicolumn{4}{l}{\\textbf{", txt, "}} \\\\")

col_spec <- ">{\\raggedright\\arraybackslash}p{7.6cm} r r r"
body <- c(
  paste0("\\begin{tabular}{", col_spec, "}"),
  "\\toprule",
  " & \\multicolumn{1}{c}{\\textbf{Actions}} & \\multicolumn{1}{c}{\\textbf{Mean}} & \\multicolumn{1}{c}{\\textbf{Max}} \\\\",
  "\\midrule",
  panel_head("Federal enforcement of public water systems, 1985--2005"),
  "\\hspace{0.5em}\\textit{Administrative compliance order, cost to comply} & & & \\\\",
  make_row("Monitoring, reporting, or notice violation", aco_mr),
  make_row("MCL or treatment technique violation", aco_mcl),
  "\\hspace{0.5em}\\textit{Administrative penalty order} & & & \\\\",
  make_row("Penalty", apo_pen),
  make_row("Cost to comply", apo_cc),
  "\\hspace{0.5em}\\textit{Judicial consent decree} & & & \\\\",
  make_row("Penalty", cdc_pen),
  make_row("Cost to comply", cdc_cc),
  "\\midrule",
  panel_head("EPA estimated cost per system per year"),
  make_row("Public notification of a violation \\parencite{epa2000pn}", pn),
  make_row("Consumer confidence report \\parencite{epa1998ccr}", ccr),
  make_row("Arsenic treatment, per system \\parencite{epa2001arsenic}", ars_sys),
  make_row("Arsenic treatment, per household \\parencite{epa2001arsenic}", ars_hh),
  "\\bottomrule",
  "\\end{tabular}"
)

note <- paste0(
  "\\textit{Notes:} All amounts are in 2005 dollars, deflated with the consumer price index for ",
  "all urban consumers. The upper panel covers federal civil cases against public water systems ",
  "settled in federal fiscal years 1985--2005 (October 1984--September 2005), from EPA's ECHO ",
  "enforcement case data \\parencite{epaicisfec}; SDWIS records the type of enforcement action but ",
  "not penalty amounts. States bring most enforcement actions and do not report penalty amounts. Actions counts the case conclusions with a positive amount, ",
  "and the mean is taken over those conclusions. Cost to comply is the estimated cost of the work a ",
  "case requires, such as new monitoring or treatment. A compliance order is classified by the ",
  "violations the case cites. In the lower panel, the mean is the average across systems and the ",
  "maximum is the largest average for a system-size class; public notification costs apply to ",
  "systems with a violation in the year, and arsenic treatment costs to systems that must install ",
  "treatment, annualized at a 3\\% discount rate. From 1986 the statute allowed penalties of up to ",
  "\\$25,000 per day of violation; EPA could assess up to \\$5,000 by administrative order, raised to ",
  "\\$25,000 in 1996, and larger penalties required a court action \\parencite{sdwa1986, sdwa1996}.")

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

title <- "Cost to a utility of Safe Drinking Water Act enforcement, 1985--2005"
hdr <- c("% ============================================================",
         "% Table: Cost to a utility of SDWA enforcement, 1985-2005, 2005 dollars",
         paste0("% N: federal PWS case conclusions, FY1985-2005 = ", fn(nrow(conc))),
         "% Generated by code/coal_mining_water_quality/enforcement_costs.r",
         "% ============================================================")
total_w <- "13.6cm"
writeLines(c(hdr, "", table_shell("tab:enforcement_costs", title, total_w, body, note)), out_path)
writeLines(c(hdr, "", table_shell("tab:enforcement_costs", title, total_w, body, NULL)), out_path_pre)
cat("\nWritten:", out_path, "\nWritten:", out_path_pre, "\n=== DONE ===\n")
