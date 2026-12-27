# ============================================================
# Script: k2updn_diag_1_first_stage_weakness.r
# Purpose: Why the joint up/down first stage is weak: instrument collinearity, downstream exposure, conditional F
# Inputs: run_k2_updn_tables.r (first 101 lines, panel build) and the
#         clean_data/cws_data parquets it reads via k2_common.r
# Outputs: none (prints to console)
# Author: EK  Date: 2026-12-18
# Note: diagnostics for the weak joint up/down first stage; see
#       .claude/logs/2026-12-18-k2-updn-weak-first-stage.md
# ============================================================
src <- readLines("Z:/ek559/mining_wq/code/coal_mining_water_quality/run_k2_updn_tables.r")
eval(parse(text = src[1:105]))
UP <- "num_coal_mines_linked_sum"; DN <- "num_coal_mines_down_sum"
d <- main_dat
fe <- "PWSID + STATE_CODE^year"

cat("\n--- Distribution ---\n")
cat(sprintf("obs share with upstream mines > 0: %.3f; downstream > 0: %.3f\n",
            mean(d[[UP]] > 0), mean(d[[DN]] > 0)))
cat(sprintf("mean mines: upstream %.2f, downstream %.2f\n", mean(d[[UP]]), mean(d[[DN]])))
cat(sprintf("obs share with downstream sulfur > 0: %.3f\n", mean(d$sulfur_down_mean0 > 0)))
cat(sprintf("CWS with downstream sulfur>0 but never downstream mine: %d\n",
  sum(util_cov$dn_sulfur_pos & !util_cov$dn_mine_ever)))

# partial correlation after FE
r_up <- resid(fixest::feols(as.formula(paste("z_up ~ num_facilities |", fe)), d))
r_dn <- resid(fixest::feols(as.formula(paste("z_dn ~ num_facilities |", fe)), d))
cat(sprintf("partial corr(z_up, z_dn | FE) = %.2f\n", cor(r_up, r_dn)))

sw_f <- function(dat, x1, x2, zs) {
  # Sanderson-Windmeijer conditional F for x1, L = K = 2 so df = 1
  f2 <- as.formula(paste(x1, "~ num_facilities |", fe, "|", x2, "~", paste(zs, collapse = "+")))
  m  <- fixest::feols(f2, dat, warn = FALSE, notes = FALSE)
  dat <- as.data.frame(dat); dat$e_sw <- NA_real_; dat$e_sw[fixest::obs(m)] <- resid(m)
  r <- fixest::feols(as.formula(paste("e_sw ~", paste(zs, collapse = "+"), "+ num_facilities |", fe)),
                     dat, cluster = ~PWSID, warn = FALSE, notes = FALSE)
  w <- fixest::wald(r, keep = paste0("^(", paste(zs, collapse = "|"), ")$"), print = FALSE)
  unname(w$stat) * length(zs) / (length(zs) - 1)
}
joint_f <- function(dat, x, zs) {
  m <- fixest::feols(as.formula(paste(x, "~", paste(zs, collapse = "+"), "+ num_facilities |", fe)),
                     dat, cluster = ~PWSID, warn = FALSE, notes = FALSE)
  print(fixest::coeftable(m)[zs, ])
  unname(fixest::wald(m, keep = paste0("^(", paste(zs, collapse = "|"), ")$"), print = FALSE)$stat)
}

cat("\n--- Baseline instruments (sulfur x post95) ---\n")
cat(sprintf("joint F up %.2f, dn %.2f\n", joint_f(d, UP, c("z_up","z_dn")), joint_f(d, DN, c("z_up","z_dn"))))
cat(sprintf("SW F up %.2f, dn %.2f\n", sw_f(d, UP, DN, c("z_up","z_dn")), sw_f(d, DN, UP, c("z_up","z_dn"))))

cat("\n--- Triple interaction: sulfur x post95 x pre-period (1985-1990) mean mines ---\n")
base <- d %>% dplyr::filter(year <= 1990) %>% dplyr::group_by(PWSID) %>%
  dplyr::summarise(b_up = mean(.data[[UP]]), b_dn = mean(.data[[DN]]), .groups = "drop")
d2 <- d %>% dplyr::left_join(base, by = "PWSID") %>%
  dplyr::mutate(b_up = dplyr::coalesce(b_up, 0), b_dn = dplyr::coalesce(b_dn, 0),
                zb_up = z_up * b_up, zb_dn = z_dn * b_dn)
cat(sprintf("CWS with pre-period downstream mines > 0: %d of %d\n",
            sum(base$b_dn > 0), dplyr::n_distinct(d$PWSID)))
cat(sprintf("joint F up %.2f, dn %.2f\n", joint_f(d2, UP, c("zb_up","zb_dn")), joint_f(d2, DN, c("zb_up","zb_dn"))))
cat(sprintf("SW F up %.2f, dn %.2f\n", sw_f(d2, UP, DN, c("zb_up","zb_dn")), sw_f(d2, DN, UP, c("zb_up","zb_dn"))))

cat("\n--- Single endogenous (upstream), single z_up, for reference ---\n")
m1 <- fixest::feols(as.formula(paste(UP, "~ z_up + num_facilities |", fe)), d, cluster = ~PWSID)
print(fixest::fitstat(m1, "wald"))
m1b <- fixest::feols(as.formula(paste(UP, "~ zb_up + num_facilities |", fe)), d2, cluster = ~PWSID)
print(fixest::fitstat(m1b, "wald"))
