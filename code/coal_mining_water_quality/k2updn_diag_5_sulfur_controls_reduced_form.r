# ============================================================
# Script: k2updn_diag_5_sulfur_controls_reduced_form.r
# Purpose: Reduced-form coefficients on Post x sulfur once the triple interaction is included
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
# Stricter version: also control for the old instruments Post x S_up, Post x S_dn
ctrl <- "num_facilities + pb_up + pb_dn + z_up + z_dn"
for (fe in c("PWSID + year", "PWSID + STATE_CODE^year")) for (oc in c("nitrates_MR_bin", "arsenic_MR_bin", "inorganic_chemicals_MR_bin")) {
  rf <- fixest::feols(as.formula(paste0(oc, " ~ zb_up + zb_dn + ", ctrl, " | ", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
  ct <- fixest::coeftable(rf)
  cat(sprintf("%-24s %-27s z_up %6.2f (%4.2f) p=%.2f | z_dn %6.2f (%4.2f) | pb_up %6.2f (%4.2f) p=%.2f\n", fe, oc,
    ct["z_up",1], ct["z_up",2], ct["z_up",4], ct["z_dn",1], ct["z_dn",2], ct["pb_up",1], ct["pb_up",2], ct["pb_up",4]))
}
