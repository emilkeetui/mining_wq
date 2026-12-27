# ============================================================
# Script: k2updn_diag_6_overid_hansen_j.r
# Purpose: Over-identified 2SLS (4 instruments, 2 endogenous) with cluster-robust Hansen J test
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
# Over-identified 2SLS: 2 endogenous (Up, Dn), 4 instruments (z_up, z_dn, zb_up, zb_dn),
# controls num_facilities + Post x B_up + Post x B_dn. Cluster-robust Hansen J (two-step GMM).
d$st_yr <- paste(d$STATE_CODE, d$year)
ctrl <- c("num_facilities", "pb_up", "pb_dn")
zs <- c("z_up", "z_dn", "zb_up", "zb_dn")
xs <- c(UP, DN)
hansen_j <- function(dat, y, fe_cols) {
  dat <- dat[!is.na(dat[[y]]), ]
  vars <- c(y, xs, zs, ctrl)
  dm <- fixest::demean(as.matrix(dat[, vars]), f = dat[, fe_cols, drop = FALSE])
  W0 <- cbind(dm[, ctrl])                       # partial out exogenous controls too
  pr <- function(v) v - W0 %*% qr.solve(W0, v)
  Y <- pr(dm[, y, drop = FALSE]); X <- pr(dm[, xs]); Z <- pr(dm[, zs])
  cl <- dat$PWSID
  ZX <- crossprod(Z, X); ZY <- crossprod(Z, Y); ZZi <- solve(crossprod(Z))
  b1 <- solve(t(ZX) %*% ZZi %*% ZX, t(ZX) %*% ZZi %*% ZY)
  meat <- function(e) { g <- rowsum(Z * as.vector(e), cl); crossprod(g) }
  Wm <- solve(meat(Y - X %*% b1))
  b2 <- solve(t(ZX) %*% Wm %*% ZX, t(ZX) %*% Wm %*% ZY)
  gbar <- crossprod(Z, Y - X %*% b2)
  J <- as.numeric(t(gbar) %*% Wm %*% gbar)
  c(J = J, df = length(zs) - length(xs), p = pchisq(J, length(zs) - length(xs), lower.tail = FALSE))
}
sw <- function(x1, x2, fe) {
  m <- fixest::feols(as.formula(paste(x1, "~", paste(ctrl, collapse="+"), "|", fe, "|", x2, "~", paste(zs, collapse="+"))), d, warn=FALSE, notes=FALSE)
  d$e <- NA_real_; d$e[fixest::obs(m)] <- resid(m)
  r <- fixest::feols(as.formula(paste("e ~", paste(c(zs, ctrl), collapse="+"), "|", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
  w <- fixest::wald(r, keep = "^z", print = FALSE)
  w$stat * length(zs) / (length(zs) - 1)
}
specs <- list("CWS + year" = list(fe = "PWSID + year", cols = c("PWSID", "year")),
              "CWS + state x year" = list(fe = "PWSID + st_yr", cols = c("PWSID", "st_yr")))
for (nm in names(specs)) {
  fe <- specs[[nm]]$fe
  cat("\n================", nm, "================\n")
  for (x in xs) {
    m <- fixest::feols(as.formula(paste(x, "~", paste(c(zs, ctrl), collapse="+"), "|", fe)), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
    cat("First stage:", x, "\n"); print(round(fixest::coeftable(m)[zs, 1:3], 3))
    cat(sprintf("  joint F (4 instruments) = %.2f\n", fixest::wald(m, keep = "^z", print = FALSE)$stat))
  }
  cat(sprintf("Conditional (SW) F: up %.2f, dn %.2f\n", sw(UP, DN, fe), sw(DN, UP, fe)))
  for (oc in c("nitrates_MR_bin", "arsenic_MR_bin", "inorganic_chemicals_MR_bin")) {
    iv <- fixest::feols(as.formula(paste0(oc, " ~ ", paste(ctrl, collapse="+"), " | ", fe, " | ", UP, " + ", DN, " ~ ", paste(zs, collapse="+"))), d, cluster = ~PWSID, warn=FALSE, notes=FALSE)
    ct <- fixest::coeftable(iv)[1:2, ]
    hj <- hansen_j(d, oc, specs[[nm]]$cols)
    sg <- fixest::fitstat(iv, "sargan")$sargan
    cat(sprintf("%-27s up %5.2f (%4.2f) p=%.2f | dn %5.2f (%4.2f) p=%.2f | Hansen J %.2f (df %d) p=%.3f | Sargan p=%.3f | N=%d\n",
      oc, ct[1,1], ct[1,2], ct[1,4], ct[2,1], ct[2,2], ct[2,4], hj["J"], hj["df"], hj["p"], sg$p, nobs(iv)))
  }
}
