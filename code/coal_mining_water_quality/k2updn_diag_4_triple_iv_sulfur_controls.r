# ============================================================
# Script: k2updn_diag_4_triple_iv_sulfur_controls.r
# Purpose: Stricter triple-interaction 2SLS that also controls for Post x sulfur (all lower-order interactions)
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
zs <- c("zb_up", "zb_dn")
sw <- function(x1, x2, fe) {
  m <- fixest::feols(as.formula(paste(x1, "~", ctrl, "|", fe, "|", x2, "~ zb_up + zb_dn")), d, warn=FALSE, notes=FALSE)
  d$e <- NA_real_; d$e[fixest::obs(m)] <- resid(m)
  r <- fixest::feols(as.formula(paste("e ~ zb_up + zb_dn +", ctrl, "|", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
  2 * fixest::wald(r, keep = "^zb_", print = FALSE)$stat
}
for (fe in c("PWSID + year", "PWSID + STATE_CODE^year")) {
  cat("\n================ FE:", fe, "================\n")
  for (x in c(UP, DN)) {
    m <- fixest::feols(as.formula(paste(x, "~ zb_up + zb_dn +", ctrl, "|", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
    cat("First stage:", x, "\n"); print(round(fixest::coeftable(m)[c(zs, "z_up", "z_dn", "pb_up", "pb_dn"), 1:3], 3))
    cat(sprintf("  joint F = %.2f\n", fixest::wald(m, keep = "^zb_", print = FALSE)$stat))
  }
  cat(sprintf("Conditional (SW) F: up %.2f, dn %.2f\n", sw(UP, DN, fe), sw(DN, UP, fe)))
  for (oc in c("nitrates_MR_bin", "arsenic_MR_bin", "inorganic_chemicals_MR_bin")) {
    iv <- fixest::feols(as.formula(paste0(oc, " ~ ", ctrl, " | ", fe, " | ", UP, " + ", DN, " ~ zb_up + zb_dn")), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
    rf <- fixest::feols(as.formula(paste0(oc, " ~ zb_up + zb_dn + ", ctrl, " | ", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
    ct <- fixest::coeftable(iv)[1:2, ]; cr <- fixest::coeftable(rf)[zs, ]
    cat(sprintf("%-27s 2SLS up %6.2f (%5.2f) p=%.2f | dn %6.2f (%5.2f) p=%.2f || RF zb_up %6.2f (%5.2f) zb_dn %6.2f (%5.2f) | N=%d\n",
      oc, ct[1,1], ct[1,2], ct[1,4], ct[2,1], ct[2,2], ct[2,4], cr[1,1], cr[1,2], cr[2,1], cr[2,2], nobs(iv)))
  }
}
