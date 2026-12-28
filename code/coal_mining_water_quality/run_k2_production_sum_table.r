# ============================================================
# Script: run_k2_production_sum_table.r
# Purpose: Summary statistics of upstream coal production for the exact
#          estimation sample of the k=2 2SLS tables (565 utilities, 10,641
#          utility-years).
# Inputs:  k2_common.r panel inputs (clean_data/cws_data/step_instruments.parquet, ...)
# Outputs:
#   output/sum/upstream_coal_production_k2.tex (+ _present.tex)
# Author: EK  Date: 2026-12-27
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")

# ── 1. Estimation sample: same screens as the k=2 2SLS tables ───────────
main_dat <- build_k2_panel("main")
stopifnot(is.character(main_dat$PWSID))
lone_states <- main_dat %>%
  dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>%
  dplyr::pull(STATE_CODE)
main_dat <- main_dat %>% dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states))
need <- c("nitrates_MR_bin", "num_coal_mines_linked_sum", "num_facilities", "sulfur_mean0")
main_dat <- main_dat[complete.cases(main_dat[, need]), ]
# fixest drops utilities observed once (singleton utility fixed effect)
main_dat <- main_dat[main_dat$PWSID %in% names(which(table(main_dat$PWSID) > 1)), ]
stopifnot(nrow(main_dat) == 10641, dplyr::n_distinct(main_dat$PWSID) == 565,
          !anyNA(main_dat$production_linked_sum))

# ── 2. Production variables ─────────────────────────────────────────────
main_dat <- main_dat[order(main_dat$PWSID, main_dat$year), ]
main_dat$prod_1mst <- main_dat$production_linked_sum / 1e6
# Running total over the years a utility is in the panel (447 of 565 are in all 21)
main_dat$prod_cumsum_10mst <- ave(main_dat$production_linked_sum, main_dat$PWSID, FUN = cumsum) / 1e7
active_dat <- main_dat[main_dat$prod_1mst > 0, ]

# ── 3. Table body ───────────────────────────────────────────────────────
fp2 <- function(x) sprintf("%.2f", x)
fn  <- function(x) format(as.integer(x), big.mark = ",")
make_row <- function(label, x) {
  stats <- c(mean(x), sd(x), quantile(x, c(0.50, 0.90, 0.99), names = FALSE))
  paste0(label, " & ", paste(fp2(stats), collapse = " & "), " \\\\")
}
panel_head <- function(txt) paste0("\\multicolumn{6}{l}{\\textbf{", txt, "}} \\\\")
hc <- function(txt) paste0("\\multicolumn{1}{c}{\\textbf{", txt, "}}")

lab_prod  <- "Annual upstream coal prod. (1M ST)"
lab_mines <- "Number of mines upstream"
body_lines <- c(
  "\\begin{tabular}{lrrrrr}",
  "\\toprule",
  paste0("\\textbf{Variable} & ", paste(hc(c("Mean", "SD", "Median", "P90", "P99")), collapse = " & "), " \\\\"),
  "\\hline",
  panel_head(paste0("Panel A: All utility-years (N = ", fn(nrow(main_dat)), ")")),
  make_row(lab_prod, main_dat$prod_1mst),
  make_row("Cumul. upstream coal prod. (10M ST)", main_dat$prod_cumsum_10mst),
  make_row(lab_mines, main_dat$num_coal_mines_linked_sum),
  make_row("Percentage of coal weight as sulfur", main_dat$sulfur_mean0),
  "\\hline",
  panel_head(paste0("Panel B: Utility-years with upstream coal prod. (N = ", fn(nrow(active_dat)), ", ",
                    fp2(100 * nrow(active_dat) / nrow(main_dat)), "\\%)")),
  make_row(lab_prod, active_dat$prod_1mst),
  make_row(lab_mines, active_dat$num_coal_mines_linked_sum),
  "\\bottomrule",
  "\\end{tabular}"
)

note <- paste0(
  "\\textit{Notes:} Sample of ", dplyr::n_distinct(main_dat$PWSID), " drinking water utilities with a coal mine ",
  "within two flow steps upstream of their intake and no coal mine colocated with their intake, 1985--2005. ",
  "Production is summed over watersheds within two flow steps upstream. ST = short tons. Cumulative production ",
  "is the running total over the years a utility is observed. Panel B restricts Panel A to utility-years with ",
  "nonzero upstream coal production; the percentage is its share of Panel A."
)

head_lines <- c(
  "\\begin{table}[htbp]",
  "\\raggedright",
  "\\caption{\\label{tab:upstream_coal_production_k2} Upstream coal production, 1985--2005}",
  "\\small"
)

# ── 4. Write paper version and slide version (no notes) ─────────────────
out_path <- file.path(ROOT, "output/sum/upstream_coal_production_k2.tex")
out_path_present <- sub("\\.tex$", "_present.tex", out_path)
writeLines(c(head_lines, body_lines,
             "\\begin{minipage}{\\linewidth}", "\\vspace{4pt}", "\\footnotesize", "\\raggedright",
             note, "\\end{minipage}", "\\end{table}"), out_path)
writeLines(c(head_lines, body_lines, "\\end{table}"), out_path_present)
cat("Written:", out_path, "\nWritten:", out_path_present, "\n")
