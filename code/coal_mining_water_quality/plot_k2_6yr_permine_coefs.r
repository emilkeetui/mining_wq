# ============================================================
# Script: plot_k2_6yr_permine_coefs.r
# Purpose: Side-by-side coefficient plots (arsenic, nitrate) of the effect of
#          upstream coal production on SYR2 concentrations, for coal mines one
#          watershed upstream and within two watersheds upstream. Same models as
#          run_k2_6yr_annprod_ab.r (Panels A and B), scaled by the average
#          annual production of one mine upstream of the estimation sample.
# Inputs:
#   clean_data/cws_data/step_instruments.parquet
#   clean_data/cws_data/step_huc_links_k2.parquet
#   clean_data/cws_data/pwsid_huc02.parquet
#   clean_data/cws_6year_review_ravalli.parquet
#   clean_data/coal_mine_prod_charac.parquet
# Outputs:
#   output/fig/k2_6yr_permine_coefs.png
# Author: EK  Date: 2026-12-29
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")
library(ggplot2); library(patchwork)

out_path <- file.path(ROOT, "output/fig/k2_6yr_permine_coefs.png")
if (file.exists(out_path)) cat("WARNING:", out_path, "already exists -- overwriting\n")

CHEMS  <- c("arsenic", "nitrate")
regvar <- "coal_prod_upstream_1mst"
to_1mst <- function(x) replace(x, is.na(x), 0) / 1e6

# ── 1. Samples: as Panels A and B of run_k2_6yr_annprod_ab.r ────────────────
si <- read_parquet(file.path(ROOT, "clean_data/cws_data/step_instruments.parquet"))
huc02_lookup <- read_parquet(file.path(ROOT, "clean_data/cws_data/pwsid_huc02.parquet"))
d6r <- read_parquet(file.path(ROOT, "clean_data/cws_6year_review_ravalli.parquet"))
stopifnot(is.character(si$PWSID), is.character(huc02_lookup$PWSID), is.character(d6r$PWSID))
d6r <- d6r %>%
  dplyr::filter(year >= 1985, year <= 2005, PWSID != "WV3303401",
                CHEMID_name %in% CHEMS, !is.na(VALUE)) %>%
  dplyr::left_join(huc02_lookup %>% dplyr::select(PWSID, huc02), by = "PWSID")

a_df <- d6r %>% dplyr::filter(minehuc_downstream_of_mine == 1, minehuc_mine == 0)
a_df[[regvar]] <- to_1mst(a_df$production_short_tons_coal_upstream_sum)

dose_panel <- si %>%
  dplyr::filter(arm == "main", k == 2, n_mine_hucs_linked >= 1) %>%
  apply_a2() %>%
  dplyr::distinct(PWSID, year, production_linked_sum) %>%
  dplyr::mutate(!!regvar := to_1mst(production_linked_sum)) %>%
  dplyr::select(PWSID, year, dplyr::all_of(regvar))
b_df <- d6r %>% dplyr::inner_join(dose_panel, by = c("PWSID", "year"))

# ── 2. OLS, coefficients per 1M short tons ──────────────────────────────────
fml <- as.formula(paste0("VALUE ~ ", regvar, " + num_facilities | PWSID + huc02^year"))
samples <- list(One = a_df, Two = b_df)
res <- NULL
est_ids <- character(0)
for (s in names(samples)) for (chem in CHEMS) {
  d_chem <- samples[[s]][samples[[s]]$CHEMID_name == chem, ]
  m  <- fixest::feols(fml, data = d_chem, cluster = ~PWSID, warn = FALSE, notes = FALSE)
  tm <- get_term(m, regvar)
  # 90% interval from the same t distribution as the table's p-values, so it
  # excludes zero exactly when the table shows at least one star
  ci <- as.numeric(confint(m, regvar, level = 0.90))
  est_ids <- union(est_ids, d_chem$PWSID[fixest::obs(m)])
  res <- rbind(res, data.frame(watersheds = s, chem = chem, coef = unname(tm$est),
                               se = unname(tm$se), pval = unname(tm$pval),
                               ci_lo = ci[1], ci_hi = ci[2], n_obs = nobs(m)))
}
# Must reproduce 6yr_huc02fe_inorg_ravalli_2005_annprod_ab
stopifnot(res$n_obs == c(334, 432, 366, 472),
          signif(res$coef, 2) == c(0.0034, 0.075, 0.00038, 0.061),
          signif(res$se, 2) == c(0.0010, 0.045, 0.00028, 0.015))

# ── 3. Average annual production at one mine upstream of the sample ─────────
links <- read_parquet(file.path(ROOT, "clean_data/cws_data/step_huc_links_k2.parquet"))
mine_years <- read_parquet(file.path(ROOT, "clean_data/coal_mine_prod_charac.parquet"),
                           col_select = c("mine_id", "huc12", "year", "production_short_tons")) %>%
  dplyr::filter(huc12 %in% links$linked_huc12[links$PWSID %in% est_ids],
                year >= 1998, year <= 2005) %>%
  # A mine can file separate reports for parts of its operation in one year
  dplyr::group_by(mine_id, year) %>%
  dplyr::summarise(prod = sum(production_short_tons, na.rm = TRUE), .groups = "drop") %>%
  dplyr::filter(prod > 0)
mine_avg_1mst <- mean(mine_years$prod) / 1e6
cat(sprintf("Utilities: %d | mines: %d | mine-years: %d | mean production: %.4fM short tons\n",
            length(est_ids), dplyr::n_distinct(mine_years$mine_id), nrow(mine_years), mine_avg_1mst))

res <- res %>% dplyr::mutate(
  x  = coef * mine_avg_1mst,
  lo = ci_lo * mine_avg_1mst,
  hi = ci_hi * mine_avg_1mst,
  stars = strrep("*", vapply(pval, stars_from_p, numeric(1))),
  watersheds = factor(watersheds, levels = c("Two", "One")))
print(res)
stopifnot((res$lo > 0 | res$hi < 0) == (res$pval < 0.1))

# ── 4. Figure: style of plot_k2_ring_coefs.r ────────────────────────────────
plot_chem <- function(chem_name, heading, tick_step, y_lab) {
  ggplot(res[res$chem == chem_name, ], aes(x = x, y = watersheds)) +
    geom_vline(xintercept = 0, linetype = "dashed", colour = "grey50") +
    geom_linerange(aes(xmin = lo, xmax = hi), orientation = "y") +
    geom_point(size = 2.5) +
    geom_text(aes(label = stars), vjust = -0.3, size = 6) +
    scale_x_continuous(breaks = scales::breaks_width(tick_step),
                       labels = scales::label_number(accuracy = 10^floor(log10(tick_step)))) +
    labs(title = heading, x = "Effect of one average mine (mg/L)", y = y_lab) +
    theme_classic(base_size = 13) +
    theme(plot.title = element_text(size = 13), panel.grid = element_blank())
}
fig <- plot_chem("arsenic", "Arsenic", 0.002, "Watersheds upstream") |
  plot_chem("nitrate", "Nitrate", 0.05, NULL)
ggsave(out_path, fig, width = 8, height = 3.2, dpi = 300)
stopifnot(file.exists(out_path), file.info(out_path)$size > 10000)
cat("Written:", out_path, "\n")
