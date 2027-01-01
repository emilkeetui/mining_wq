# ============================================================
# Script: run_k2_drop_adjustment_slide.r
# Purpose: Appendix slide table for brattle_job_talk.tex: main MR-violation
#          OLS and 2SLS estimates on 1985-1989 and 1996-2005, dropping the ARP
#          adjustment years 1990-1995.
# Inputs:  clean_data/cws_data/*.parquet (via k2_common.r)
# Outputs: output/reg/2sls_dwnstrm_minevio_mr_ivsum_binvio_k2_drop9095_slide_present.tex
# Author: EK  Date: 2026-12-31
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")

main_dat <- build_k2_panel("main")
stopifnot(is.character(main_dat$PWSID))
lone_states <- main_dat %>% dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>% dplyr::pull(STATE_CODE)
main_dat <- main_dat %>% dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states))

coalvar  <- "num_coal_mines_linked_sum"
outcomes <- c("nitrates_MR_bin", "arsenic_MR_bin", "inorganic_chemicals_MR_bin")
fe       <- "PWSID + STATE_CODE^year"
fit_all <- function(d) lapply(setNames(outcomes, outcomes), function(oc) list(
  ols = fixest::feols(as.formula(paste(oc, "~", coalvar, "+ num_facilities |", fe)), data = d, cluster = ~PWSID, notes = FALSE),
  iv  = fixest::feols(as.formula(paste(oc, "~ num_facilities |", fe, "|", coalvar, "~ post95:sulfur_mean0")), data = d, cluster = ~PWSID, notes = FALSE)))

# Gate: the full sample must reproduce the published 2SLS estimates.
full_est <- vapply(fit_all(main_dat), function(m) get_term(m$iv, coalvar)$est, numeric(1))
stopifnot(all(abs(round(full_est, 2) - c(3.94, 3.78, 3.06)) < 0.01))

drop_dat <- main_dat %>% dplyr::filter(year <= 1989 | year >= 1996)
m <- fit_all(drop_dat)
n_obs <- unique(unlist(lapply(m, function(x) c(nobs(x$ols), nobs(x$iv)))))
stopifnot(length(n_obs) == 1)
rows <- function(type) list(list(label = k2_dict[[coalvar]], terms = unname(lapply(m, function(x) get_term(x[[type]], coalvar)))))

render_slide_table_k2(
  blocks      = list(list(title = "OLS", rows = rows("ols")), list(title = "2SLS", rows = rows("iv"))),
  col_headers = c("Nitrates", "Arsenic", "Inorganic chemicals"),
  superheader = "Under-reporting (percentage points)",
  notes = c("Sample period 1985--1989 and 1996--2005.",
            paste0("Number of observations: ", fmt_int(n_obs), "."),
            "All specifications include utility and state-by-year fixed effects.",
            paste0("First-stage F-statistic: ", fmt_fixed(f_clustered(drop_dat, fe)), ".")),
  label   = "tab:2sls_dwnstrm_minevio_mr_ivsum_binvio_k2_drop9095_slide",
  title   = "Effect of coal mines on inorganic chemical violations at utilities, 1985--1989 and 1996--2005",
  outfile = "2sls_dwnstrm_minevio_mr_ivsum_binvio_k2_drop9095_slide",
  label_w_cm = 4.1, data_w_cm = 1.85, font_size = "\\footnotesize")
