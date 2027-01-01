# ============================================================
# Script: run_k2_pre1995_window_check.r
# Purpose: Check whether the main k=2 MR-violation 2SLS estimates depend on
#          the 1988-1991 rise in under-reporting: re-estimate dropping
#          1988-1991, and starting the sample in 1992.
# Inputs:  clean_data/cws_data/*.parquet (via k2_common.r)
# Outputs: output/reg/pre1995_window_check_k2.csv
# Author: EK  Date: 2026-12-31
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")
out_file <- file.path(ROOT, "output/reg/pre1995_window_check_k2.csv")
if (file.exists(out_file)) stop("Output exists: ", out_file)

main_dat <- build_k2_panel("main")
stopifnot(is.character(main_dat$PWSID))

# Stable-sample screen, as in run_k2_main_tables.r.
lone_states <- main_dat %>% dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>% dplyr::pull(STATE_CODE)
main_dat <- main_dat %>% dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states))
main_dat$z <- main_dat$post95 * main_dat$sulfur_mean0

samples <- list("Full 1985-2005"  = 1985:2005,
                "Drop 1988-1991"  = setdiff(1985:2005, 1988:1991),
                "Start in 1992"   = 1992:2005)
outcomes <- c("nitrates_MR_bin", "arsenic_MR_bin", "inorganic_chemicals_MR_bin")
fe <- "PWSID + STATE_CODE^year"

fit <- function(fml, d) fixest::feols(as.formula(fml), data = d, cluster = ~PWSID, notes = FALSE)
res <- list()
for (s in names(samples)) {
  d  <- main_dat[main_dat$year %in% samples[[s]], ]
  fs <- fixest::coeftable(fit(paste("num_coal_mines_linked_sum ~ z + num_facilities |", fe), d))["z", ]
  for (oc in outcomes) {
    rf <- fixest::coeftable(fit(paste(oc, "~ z + num_facilities |", fe), d))["z", ]
    m  <- fit(paste(oc, "~ num_facilities |", fe, "| num_coal_mines_linked_sum ~ z"), d)
    iv <- fixest::coeftable(m)["fit_num_coal_mines_linked_sum", ]
    res[[length(res) + 1]] <- data.frame(
      sample = s, outcome = oc, iv = iv[1], iv_se = iv[2], iv_p = iv[4],
      rf = rf[1], rf_se = rf[2], rf_p = rf[4],   # rf_p is also the Anderson-Rubin p (one instrument)
      fs = fs[1], fs_se = fs[2], first_stage_f = fs[3]^2, n_obs = nobs(m))
  }
}
res <- do.call(rbind, res); rownames(res) <- NULL

# Gate: full sample must reproduce the published state x year columns.
stopifnot(all(abs(round(res$iv[1:3], 2) - c(3.94, 3.78, 3.06)) < 0.01),
          all(abs(round(res$iv_se[1:3], 2) - c(1.75, 1.55, 1.66)) < 0.01),
          res$n_obs[1] == 10641)
cat("Published-estimate gate PASSED.\n")
num <- sapply(res, is.numeric); res[num] <- lapply(res[num], round, 3)
write.csv(res, out_file, row.names = FALSE)
print(res, width = 200)
