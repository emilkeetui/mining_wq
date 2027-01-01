# ============================================================
# Script: run_k2_pretrend_1985_1989.r
# Purpose: Joint pre-trend tests on 1985-1989 (before the 1990 ARP was
#          enacted) by upstream sulfur, k=2 main sample: upstream mines, MR
#          violations, enforcement.
# Inputs:  clean_data/cws_data/*.parquet (via k2_common.r)
# Outputs: output/reg/pretrend_1985_1989_k2.csv
# Author: EK  Date: 2026-12-31
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")
out_file <- file.path(ROOT, "output/reg/pretrend_1985_1989_k2.csv")
if (file.exists(out_file)) stop("Output exists: ", out_file)

main_dat <- build_k2_panel("main")
lone_states <- main_dat %>% dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>% dplyr::pull(STATE_CODE)
main_dat <- main_dat %>% dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states))
stopifnot(is.character(main_dat$PWSID),
          nobs(fixest::feols(nitrates_MR_bin ~ num_facilities | PWSID + STATE_CODE^year, data = main_dat, notes = FALSE)) == 10641)
main_dat$high_sulfur <- as.integer(main_dat$sulfur_mean0 >= 1.5)

pre <- main_dat[main_dat$year %in% 1985:1989, ]
outcomes <- c("num_coal_mines_linked_sum", "nitrates_MR_bin", "arsenic_MR_bin",
              "inorganic_chemicals_MR_bin", "any_enf", "any_formal", "any_informal", "any_enfvisit")
res <- list()
for (tr in c("sulfur_mean0", "high_sulfur")) for (oc in outcomes) {
  fe <- "PWSID + STATE_CODE^year"
  m  <- fixest::feols(as.formula(paste0(oc, " ~ i(year, ", tr, ", ref = 1985) + num_facilities | ", fe)),
                      data = pre, cluster = ~PWSID, notes = FALSE)
  w  <- fixest::wald(m, "^year::", print = FALSE)
  # linear differential trend, 1985-1989
  pre$tr_trend <- (pre$year - 1985) * pre[[tr]]
  sl <- fixest::coeftable(fixest::feols(as.formula(paste0(oc, " ~ tr_trend + num_facilities | ", fe)),
                      data = pre, cluster = ~PWSID, notes = FALSE))["tr_trend", ]
  b  <- coef(m)[grep("^year::", names(coef(m)))]
  res[[length(res) + 1]] <- data.frame(sulfur_measure = tr, outcome = oc, mean = mean(pre[[oc]]),
    b1986 = b[1], b1987 = b[2], b1988 = b[3], b1989 = b[4],
    joint_f = w$stat, joint_p = w$p, slope = sl[1], slope_se = sl[2], slope_p = sl[4], n_obs = nobs(m))
}
res <- do.call(rbind, res); rownames(res) <- NULL
num <- sapply(res, is.numeric); res[num] <- lapply(res[num], round, 3)
write.csv(res, out_file, row.names = FALSE)
options(width = 220); print(res)
