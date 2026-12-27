# ============================================================
# Script: k2updn_diag_3_triple_iv_reduced_form.r
# Purpose: Reduced form and first stage behind the triple-interaction 2SLS, with and without Post x baseline controls
# Inputs: run_k2_updn_tables.r (first 101 lines, panel build) and the
#         clean_data/cws_data parquets it reads via k2_common.r
# Outputs: none (prints to console)
# Author: EK  Date: 2026-12-18
# Note: diagnostics for the weak joint up/down first stage; see
#       .claude/logs/2026-12-18-k2-updn-weak-first-stage.md
# ============================================================
src <- readLines("Z:/ek559/mining_wq/code/coal_mining_water_quality/run_k2_updn_tables.r")
eval(parse(text = src[1:101]))
UP <- "num_coal_mines_linked_sum"; DN <- "num_coal_mines_down_sum"
fe <- "PWSID + STATE_CODE^year"
base <- main_dat %>% dplyr::filter(year <= 1990) %>% dplyr::group_by(PWSID) %>%
  dplyr::summarise(b_up = mean(.data[[UP]]), b_dn = mean(.data[[DN]]), .groups = "drop")
d <- as.data.frame(main_dat %>% dplyr::left_join(base, by = "PWSID") %>%
  dplyr::mutate(b_up = dplyr::coalesce(b_up, 0), b_dn = dplyr::coalesce(b_dn, 0),
                zb_up = z_up * b_up, zb_dn = z_dn * b_dn,
                pb_up = post95 * b_up, pb_dn = post95 * b_dn))
ctrl <- "num_facilities + pb_up + pb_dn"
zs <- c("zb_up", "zb_dn")
oc <- "nitrates_MR_bin"; fe <- "PWSID + year"
cat(sprintf("mean %s = %.3f; obs non-missing %d\n", oc, mean(d[[oc]], na.rm=TRUE), sum(!is.na(d[[oc]]))))
cat("baseline-mine distribution (CWS level) b_up:\n"); print(quantile(base$b_up, c(.5,.75,.9,.95,.99,1)))
for (cc in c("num_facilities", ctrl)) {
  cat("\n== controls:", cc, "\n")
  rf <- fixest::feols(as.formula(paste0(oc, " ~ zb_up + zb_dn + ", cc, " | ", fe)), d, cluster = ~PWSID)
  print(round(fixest::coeftable(rf)[c("zb_up","zb_dn"), 1:3], 3))
  fs <- fixest::feols(as.formula(paste0(UP, " ~ zb_up + zb_dn + ", cc, " | ", fe)), d[!is.na(d[[oc]]),], cluster = ~PWSID)
  print(round(fixest::coeftable(fs)[c("zb_up","zb_dn"), 1:3], 3))
  iv <- fixest::feols(as.formula(paste0(oc, " ~ ", cc, " | ", fe, " | ", UP, " + ", DN, " ~ zb_up + zb_dn")), d, cluster = ~PWSID)
  print(round(fixest::coeftable(iv)[1:2, 1:3], 3))
}
