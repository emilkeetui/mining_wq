# ============================================================
# Script: map_k2_sample_utilities.r
# Purpose: Map of where the 565 utilities in the k=2 main sample are located:
#          one point per intake HUC12 watershed (at the watershed centroid,
#          sized by the number of sample utilities drawing water there), over
#          the coal-mine watersheds within two flow steps upstream of them.
#          Watershed centroids, not intake coordinates (those are confidential).
# Inputs:
#   k2_common.r panel inputs (clean_data/cws_data/step_instruments.parquet, ...)
#   Z:/ek559/water_instrument/cws_intake_hucs/PWS_Loctations_HUC12_A_I_2022Q2.xlsx
#   Z:/ek559/sdwa_violations/SDWA_latest_downloads/SDWA_FACILITIES.csv
#   clean_data/coal_huc_prod.csv
#   clean_data/cws_data/step_huc_links_k2.parquet
#   Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/...shp
#   Z:/ek559/nys_algal_bloom/NYS algal bloom/census_data/contiguous_states.shp
# Outputs:
#   output/fig/map_k2_sample_utilities.png
# Author: EK  Date: 2026-12-18
# ============================================================

source("Z:/ek559/mining_wq/code/coal_mining_water_quality/k2_common.r")
library(data.table)
library(sf)
library(ggplot2)

HUC_SHP    <- "Z:/ek559/sdwa_violations/WBD_HUC12_CONUS_pulled10262020/WBD_HUC12_CONUS_pulled10262020.shp"
STATES_SHP <- "Z:/ek559/nys_algal_bloom/NYS algal bloom/census_data/contiguous_states.shp"
INTAKE_XL  <- "Z:/ek559/water_instrument/cws_intake_hucs/PWS_Loctations_HUC12_A_I_2022Q2.xlsx"
SDWA_DIR   <- "Z:/ek559/sdwa_violations/SDWA_latest_downloads"
out_path   <- file.path(ROOT, "output/fig/map_k2_sample_utilities.png")
if (file.exists(out_path)) cat("WARNING:", out_path, "already exists -- overwriting\n")

# ── 1. Sample utilities: same panel + lone-state screen as the k=2 tables ───
main_dat <- build_k2_panel("main")
lone_states <- main_dat %>%
  dplyr::filter(!is.na(STATE_CODE)) %>%
  dplyr::group_by(STATE_CODE) %>%
  dplyr::summarise(n_util = dplyr::n_distinct(PWSID), .groups = "drop") %>%
  dplyr::filter(n_util == 1) %>%
  dplyr::pull(STATE_CODE)
main_dat <- main_dat %>% dplyr::filter(!is.na(STATE_CODE), !(STATE_CODE %in% lone_states))
main_dat$coal_prod_upstream_1mst <- replace(main_dat$production_linked_sum,
                                            is.na(main_dat$production_linked_sum), 0) / 1e6

# Estimation sample of the main 2SLS (singletons dropped by fixest), so the
# map shows exactly the utilities behind the reported 565 / 10,641
m <- fixest::feols(nitrates_MR_bin ~ num_facilities | PWSID + STATE_CODE^year |
                     coal_prod_upstream_1mst ~ post95:sulfur_mean0,
                   data = main_dat[!is.na(main_dat$nitrates_MR_bin), ],
                   cluster = ~PWSID, warn = FALSE, notes = FALSE)
sample_ids <- names(fixest::fixef(m)$PWSID)
stopifnot(length(sample_ids) == 565, nobs(m) == 10641, is.character(sample_ids))
cat("Sample utilities:", length(sample_ids), "\n")

# ── 2. Intake HUC12s (facilities-join-workbook rule, build_k2_intake_purity.py) ─
intake <- as.data.table(readxl::read_excel(INTAKE_XL, col_types = "text"))[
  , .(huc12 = trimws(HUC_12), PWSID, FACILITY_ID)]
intake <- unique(intake[PWSID %in% sample_ids])
fac <- fread(file.path(SDWA_DIR, "SDWA_FACILITIES.csv"),
             select = c("PWSID", "FACILITY_ID", "FACILITY_DEACTIVATION_DATE"), colClasses = "character")
fac <- merge(unique(fac), intake, by = c("PWSID", "FACILITY_ID"))
# Active at some point in 1985-2005: not deactivated before 1985
fac[, yr_deact := as.integer(substr(FACILITY_DEACTIVATION_DATE, 7, 10))]
fac <- fac[is.na(yr_deact) | yr_deact >= 1985]
intake_hucs <- unique(fac$huc12)
cat("Utilities with an intake HUC12:", uniqueN(fac$PWSID), "of", length(sample_ids),
    "| intake HUC12s:", length(intake_hucs), "\n")
stopifnot(uniqueN(fac$PWSID) == length(sample_ids))

# ── 3. Coal-mine HUC12s within two flow steps upstream of a sample utility ──
coal <- fread(file.path(ROOT, "clean_data/coal_huc_prod.csv"), colClasses = c(huc12 = "character"))
coal[, huc12 := trimws(huc12)]
active_mines <- unique(coal[year >= 1985 & year <= 2005 & production_short_tons_coal > 0, huc12])
links <- as.data.table(read_parquet(file.path(ROOT, "clean_data/cws_data/step_huc_links_k2.parquet")))
stopifnot(is.character(links$PWSID))
mine_hucs <- unique(links[PWSID %in% sample_ids & linked_huc12 %in% active_mines, linked_huc12])
cat("Upstream coal-mine HUC12s:", length(mine_hucs), "\n")

# ── 4. Geometry ─────────────────────────────────────────────────────────────
need <- unique(c(intake_hucs, mine_hucs))
qry <- sprintf("SELECT huc12 FROM \"%s\" WHERE huc12 IN (%s)",
               tools::file_path_sans_ext(basename(HUC_SHP)),
               paste0("'", need, "'", collapse = ","))
huc <- st_read(HUC_SHP, query = qry, quiet = TRUE)
cat("HUC CRS:", st_crs(huc)$input, "\n")
huc <- st_transform(huc, 5070)
huc$huc12 <- trimws(huc$huc12)
states <- st_transform(st_read(STATES_SHP, quiet = TRUE), 5070)
stopifnot(st_crs(huc) == st_crs(states))
cat("HUC12 polygons read:", nrow(huc), "of", length(need), "\n")

mine_geom <- huc[huc$huc12 %in% mine_hucs, ]
# One point per intake watershed, sized by the number of sample utilities in it
n_util <- unique(fac[, .(PWSID, huc12)])[, .(n_util = .N), by = huc12]
pts <- st_point_on_surface(huc[huc$huc12 %in% intake_hucs, ])
pts <- merge(pts, as.data.frame(n_util), by = "huc12")
pts <- pts[order(-pts$n_util), ]  # small points drawn on top
stopifnot(nrow(pts) == length(intake_hucs))

# Crop to the sample with a margin
bb <- st_bbox(rbind(pts["huc12"], mine_geom["huc12"]))
pad <- 100000
xlim <- c(bb["xmin"] - pad, bb["xmax"] + pad)
ylim <- c(bb["ymin"] - pad, bb["ymax"] + pad)

p <- ggplot() +
  geom_sf(data = states, fill = "#e9e9e9", colour = "white", linewidth = 0.4) +
  geom_sf(data = mine_geom, aes(fill = "Coal-mine watershed upstream of a sample utility"),
          colour = NA) +
  geom_sf(data = pts, aes(size = n_util), shape = 21, fill = "#1f5aa6",
          colour = "white", stroke = 0.3, alpha = 0.85) +
  scale_fill_manual(values = c("Coal-mine watershed upstream of a sample utility" = "#d98c2b"),
                    name = NULL) +
  scale_size_area(max_size = 7, breaks = c(1, 5, 20),
                  name = "Sample utilities with an intake in the watershed",
                  guide = guide_legend(order = 1,
                                       override.aes = list(fill = "#1f5aa6", colour = "white"))) +
  coord_sf(xlim = xlim, ylim = ylim, expand = FALSE, datum = NA) +
  theme_void(base_size = 13) +
  theme(legend.position = "bottom", legend.box = "vertical",
        legend.box.just = "left", legend.spacing.y = unit(2, "pt"),
        legend.text = element_text(size = 12), legend.title = element_text(size = 12),
        plot.background = element_rect(fill = "white", colour = NA))

ggsave(out_path, p, width = 9, height = 6, dpi = 200)
stopifnot(file.exists(out_path), suppressWarnings(file.info(out_path)$size) > 10000)
cat("Written:", out_path, "\n=== DONE ===\n")
