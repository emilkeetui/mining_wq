# ============================================================
# Script: k2updn_diag_2_triple_iv.r
# Purpose: Triple-interaction instrument (Post x sulfur x baseline mines) with Post x baseline controls: first stage and MR 2SLS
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
for (x in c(UP, DN)) {
  m <- fixest::feols(as.formula(paste(x, "~", paste(zs, collapse="+"), "+", ctrl, "|", fe)), d, cluster = ~PWSID)
  print(round(fixest::coeftable(m)[c(zs, "pb_up", "pb_dn"), 1:3], 3))
  cat(sprintf("joint F %s = %.2f\n", x, fixest::wald(m, keep = "^zb_", print = FALSE)$stat))
}
sw <- function(x1, x2) {
  m <- fixest::feols(as.formula(paste(x1, "~", ctrl, "|", fe, "|", x2, "~ zb_up + zb_dn")), d, warn=FALSE, notes=FALSE)
  d$e <- NA_real_; d$e[fixest::obs(m)] <- resid(m)
  r <- fixest::feols(as.formula(paste("e ~ zb_up + zb_dn +", ctrl, "|", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
  2 * fixest::wald(r, keep = "^zb_", print = FALSE)$stat
}
cat(sprintf("SW F up %.2f, dn %.2f\n", sw(UP, DN), sw(DN, UP)))
cat("\n2SLS MR inorganic (with post95 x baseline controls):\n")
oc <- "inorganic_chemicals_MR_bin"
if (!oc %in% names(d)) oc <- grep("inorganic.*MR", names(d), value = TRUE)[1]
cat("outcome:", oc, "\n")
iv <- fixest::feols(as.formula(paste0(oc, " ~ ", ctrl, " | ", fe, " | ", UP, " + ", DN, " ~ zb_up + zb_dn")), d, cluster = ~PWSID)
print(round(fixest::coeftable(iv)[1:2, ], 3))
cat("\nAll MR outcomes, both FE specs, triple interaction + Post x B controls:\n")
for (fe in c("PWSID + year", "PWSID + STATE_CODE^year")) for (oc in c("nitrates_MR_bin","arsenic_MR_bin","inorganic_chemicals_MR_bin")) {
  iv <- fixest::feols(as.formula(paste0(oc, " ~ ", ctrl, " | ", fe, " | ", UP, " + ", DN, " ~ zb_up + zb_dn")), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
  ct <- fixest::coeftable(iv)[1:2, ]
  cat(sprintf("%-28s %-24s up %6.2f (%5.2f) p=%.2f | dn %6.2f (%5.2f) p=%.2f\n", oc, fe, ct[1,1], ct[1,2], ct[1,4], ct[2,1], ct[2,2], ct[2,4]))
}
