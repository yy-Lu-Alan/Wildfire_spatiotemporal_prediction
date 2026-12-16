# =============================================================================
# preprocessing.R
# Build a modeling-ready grid-month panel:
#   one row per (1° x 1° grid cell, month) with binary outcome
#   y_next = 1 if at least one notable fire (>= 300 acres) occurs in month t+1.
# Output object: panel_fire
# Requires: setup.R
# =============================================================================

# ---- Load data --------------------------------------------------------------
# FIRE_YEAR, DISCOVERY_DOY, FIRE_SIZE (acres), LATITUDE, LONGITUDE, STATE
wildfires <- read_csv("Dataset/wildfires_sample_100k.csv.gz", show_col_types = FALSE) %>%
  select(FIRE_YEAR, DISCOVERY_DOY, FIRE_SIZE, LATITUDE, LONGITUDE, STATE) %>%
  mutate(STATE = as.factor(STATE))

# ---- Temporal patterns: FIRE_YEAR + DISCOVERY_DOY -> FIRE_DATE --------------
fires <- wildfires %>%
  mutate(FIRE_DATE = as.Date(paste(FIRE_YEAR, DISCOVERY_DOY, sep = "-"), format = "%Y-%j"),
         YEAR = year(FIRE_DATE),
         MONTH = month(FIRE_DATE))

# ---- Notable fire threshold (>= 300 acres) ----------------------------------
# Consistent with U.S. large-fire reporting standards
# (>= 100 acres in timber, >= 300 acres in grass/brush fuel models).
notable_threshold_acres <- 300
notable_fires <- fires %>%
  filter(FIRE_SIZE >= notable_threshold_acres)
cat("Number of notable fires:", nrow(notable_fires), "\n")

# ---- Spatial patterns: 1° x 1° grid x month summary --------------------------
notable_fires <- notable_fires %>%
  mutate(
    lat_bin = floor(LATITUDE),
    lon_bin = floor(LONGITUDE), # round down
    ym = YEAR * 100 + MONTH     # e.g., 201507
  )
grid_month_fire <- notable_fires %>%
  group_by(lat_bin, lon_bin, ym) %>%
  summarise(n_fires = n(), fire_this_month = 1, .groups = "drop")

# Complete (grid, month) panel with both fire and no-fire observations:
# all grid cells that ever recorded a notable fire x all months in the study period
all_grids <- grid_month_fire %>% distinct(lat_bin, lon_bin)
start_date <- ymd(paste0(min(grid_month_fire$ym) %/% 100, "-", min(grid_month_fire$ym) %% 100, "-01"))
end_date   <- ymd(paste0(max(grid_month_fire$ym) %/% 100, "-", max(grid_month_fire$ym) %% 100, "-01"))
all_months <- tibble(date = seq.Date(start_date, end_date, by = "month")) %>%
  mutate(year = year(date), month = month(date), ym = year * 100 + month) %>%
  select(ym, year, month)
panel <- crossing(all_grids, all_months) %>%
  left_join(grid_month_fire, by = c("lat_bin", "lon_bin", "ym")) %>%
  mutate(n_fires = replace_na(n_fires, 0), fire_this_month = replace_na(fire_this_month, 0))

# ---- Prediction target: y_next ----------------------------------------------
panel_next <- panel %>%
  arrange(lat_bin, lon_bin, ym) %>%
  group_by(lat_bin, lon_bin) %>%
  mutate(
    y_next = lead(fire_this_month, n = 1L)
  ) %>%
  ungroup() %>%
  filter(!is.na(y_next))
print(table(panel_next$y_next))  # ~99% are 0: fires are rare events

# ---- Baseline predictors ----------------------------------------------------
# Administrative information: majority STATE in each grid cell
mode_state <- function(x) {
  as <- unique(x)
  as[which.max(tabulate(match(x, as)))]
}
grid_state <- notable_fires %>%
  group_by(lat_bin, lon_bin) %>%
  summarise(state = mode_state(STATE), .groups = "drop")
panel_state <- panel_next %>%
  left_join(grid_state, by = c("lat_bin", "lon_bin"))

# Seasonality: cyclical month encoding (Dec and Jan are 1 month apart)
panel_sea <- panel_state %>%
  mutate(
    month_sin = sin(2 * pi * month / 12),
    month_cos = cos(2 * pi * month / 12)
  )

# Lagged fire history: fire-count lags, rolling counts, rolling burn area
grid_fire_size <- notable_fires %>%
  group_by(lat_bin, lon_bin, ym) %>%
  summarise(avg_fire_size = mean(FIRE_SIZE), .groups = "drop")

panel_avg <- panel_sea %>%
  left_join(grid_fire_size, by = c("lat_bin", "lon_bin", "ym")) %>%
  mutate(fire_size = coalesce(avg_fire_size, 0))

panel_end <- panel_avg %>%
  arrange(lat_bin, lon_bin, ym) %>%
  group_by(lat_bin, lon_bin) %>%
  mutate(fire_lag12 = lag(n_fires, 12, default = 0),
         fire_roll3 = slide_dbl(n_fires, sum, .before = 2, .complete = F),
         fire_roll12 = slide_dbl(n_fires, sum, .before = 11, .complete = F),
         size_roll3 = slide_dbl(fire_size, sum, .before = 2, .complete = F),
         size_roll12 = slide_dbl(fire_size, sum, .before = 11, .complete = F)) %>%
  ungroup() %>%
  mutate(
    fire_roll3 = coalesce(fire_roll3, 0),
    fire_roll12 = coalesce(fire_roll12, 0),
    size_roll3 = coalesce(size_roll3, 0),
    size_roll12 = coalesce(size_roll12, 0)
  )

# ---- NEW predictors: small vs. medium/large fires in previous 3 months -------
fires_type <- fires %>%
  mutate(
    lat_bin = floor(LATITUDE),
    lon_bin = floor(LONGITUDE),
    ym = YEAR * 100 + MONTH
  )
grid_fire_type <- fires_type %>%
  group_by(lat_bin, lon_bin, ym) %>%
  summarise(
    medlarfire_tm = as.integer(any(FIRE_SIZE >= 300)),
    smallfire_tm  = as.integer(any(FIRE_SIZE < 300)),
    .groups = "drop"
  )
panel_fire <- panel_end %>%
  left_join(grid_fire_type, by = c("lat_bin", "lon_bin", "ym")) %>%
  mutate(
    medlarfire_tm = coalesce(medlarfire_tm, 0L),
    smallfire_tm  = coalesce(smallfire_tm, 0L)
  )
panel_fire <- panel_fire %>%
  arrange(lat_bin, lon_bin, ym) %>%
  group_by(lat_bin, lon_bin) %>%
  mutate(
    medlarfire_p3 = slide_dbl(
      lag(medlarfire_tm, 1, default = 0),
      max,
      .before = 2,
      .complete = FALSE
    ),
    smallfire_p3 = slide_dbl(
      lag(smallfire_tm, 1, default = 0),
      max,
      .before = 2,
      .complete = FALSE
    )
  ) %>%
  ungroup()

# ---- NEW predictor: elevation (geodata, 30 arc-second, USA) ------------------
# Downloads the raster into Dataset/ on first run (git-ignored).
ele_data <- elevation_30s(country = "USA", path = "Dataset")
grid_info <- panel_fire %>%
  distinct(lat_bin, lon_bin)
grid_info <- grid_info %>%
  mutate(lon = lon_bin + 0.5, lat = lat_bin + 0.5) # grid-cell center
co_te <- cbind(grid_info$lon, grid_info$lat)
grid_info$elev <- extract(ele_data, co_te)
grid_info$elev <- grid_info$elev$USA_elv_msk
# NA -> 0: cell center likely falls in the ocean at 1° resolution
grid_info$elev[is.na(grid_info$elev)] <- 0
panel_fire <- panel_fire %>%
  left_join(grid_info %>% select(lat_bin, lon_bin, elev), by = c("lat_bin", "lon_bin"))

cat("Final panel:", nrow(panel_fire), "rows,",
    min(panel_fire$year), "-", max(panel_fire$year), "\n")
