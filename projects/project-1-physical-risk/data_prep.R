# =============================================================================
# data_prep.R
# Project 1: Physical Risk & the Insurability Frontier
# =============================================================================
# Joins the asset register to the stored hazard data, compares every asset with
# one insurability benchmark and writes data/portfolio_scored.rds for report.qmd.
# Needs no network.
#
# Run from projects/project-1-physical-risk:
#   Rscript data_prep.R
# To refresh the hazard data first:
#   Rscript fetch_hazards.R
# =============================================================================

suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
  library(readr)
})

read_data <- function(path) read_csv(path, show_col_types = FALSE)

# Every asset must have exactly one row in a look-up. Gaps stop the script; they
# are never filled in.
join_complete <- function(assets, lookup, name) {
  missing <- setdiff(assets$asset_id, lookup$asset_id)
  if (length(missing) > 0 || anyDuplicated(lookup$asset_id) > 0) {
    stop(name, " does not have one row for each asset: ", paste(missing, collapse = ", "))
  }
  left_join(assets, lookup, by = "asset_id")
}

# =============================================================================
# 1. The insurability benchmark
# =============================================================================
# 1 in 75 a year (1.3%). In the Statement of Principles of July 2008 members of
# the Association of British Insurers committed to keep flood cover available for
# homes and small businesses where the chance of flooding was no worse than this.
# The commitment ended in 2013 and never covered large commercial assets, so it
# serves here only as a yardstick.
BENCHMARK <- 1 / 75

# The flood maps give bands of yearly chance, not exact values. The limits are
# those of the publishers: Environment Agency (Risk of Flooding from Rivers and
# Sea) and SEPA (flood maps).
bands <- tribble(
  ~nation,    ~band,       ~chance_from, ~chance_to,
  "England",  "High",      1 / 30,       1,
  "England",  "Medium",    1 / 100,      1 / 30,
  "England",  "Low",       1 / 1000,     1 / 100,
  "England",  "Very low",  0,            1 / 1000,
  "England",  "Not shown", 0,            1 / 1000,
  "Scotland", "High",      1 / 10,       1,
  "Scotland", "Medium",    1 / 200,      1 / 10,
  "Scotland", "Low",       1 / 1000,     1 / 200,
  "Scotland", "Not shown", 0,            1 / 1000
) %>%
  mutate(status = case_when(
    chance_from >= BENCHMARK ~ "Frontier",     # the whole band is worse than 1 in 75
    chance_to   >  BENCHMARK ~ "Borderline",   # 1 in 75 lies inside the band
    TRUE                     ~ "Standard"      # the whole band is better than 1 in 75
  ))

band_levels   <- c("High", "Medium", "Low", "Very low", "Not shown")
status_levels <- c("Frontier", "Borderline", "Standard")

# The same rule serves today and the 2050s
status_of <- function(nation, band) {
  bands$status[match(paste(nation, band), paste(bands$nation, bands$band))]
}
worse_of <- function(a, b) {
  band_levels[pmin(match(a, band_levels), match(b, band_levels))]
}

# =============================================================================
# 2. Assets and flood maps
# =============================================================================
portfolio <- read_data("../data/portfolio_assets.csv") %>%
  mutate(nation = if_else(region == "Coastal Scotland", "Scotland", "England"))

england <- read_data("data/flood_england.csv") %>%
  transmute(
    asset_id,
    # Planning zones leave flood defences out. The map holds zones 2 and 3 only;
    # land outside both is zone 1.
    flood_zone      = recode(coalesce(zone, "FZ1"), FZ3 = "Zone 3", FZ2 = "Zone 2", FZ1 = "Zone 1"),
    flood_zone_100m = recode(coalesce(zone_100m, "FZ1"), FZ3 = "Zone 3", FZ2 = "Zone 2", FZ1 = "Zone 1"),
    from_sea        = grepl("sea", coalesce(zone_source, "")),
    # The yearly chance counts the presence and condition of flood defences
    across(c(chance_now, chance_2050s, chance_now_100m, chance_2050s_100m), ~ coalesce(.x, "Not shown"))
  )
# "Not shown" counts as below 1 in 1,000. That holds only where the planning map
# also shows nothing, because zone 1 is below 1 in 1,000 even without defences.
stopifnot(all(england$flood_zone[england$chance_now == "Not shown"] == "Zone 1"))

scotland <- read_data("data/flood_scotland.csv") %>%
  mutate(across(c(river_now, coast_now, river_now_100m, coast_now_100m), ~ coalesce(.x, "Not shown"))) %>%
  transmute(
    asset_id,
    from_sea        = coast_now != "Not shown",
    river_now, coast_now, river_medium_2080s, coast_medium_2080s,
    chance_now      = worse_of(river_now, coast_now),
    chance_now_100m = worse_of(river_now_100m, coast_now_100m)
  )

portfolio_scored <- portfolio %>%
  join_complete(bind_rows(england, scotland), "Flood look-up") %>%
  mutate(
    insurability_status = status_of(nation, chance_now),
    insurability_2050s  = if_else(nation == "England", status_of(nation, chance_2050s), NA_character_),
    status_now_100m     = status_of(nation, chance_now_100m),
    status_2050s_100m   = if_else(nation == "England", status_of(nation, chance_2050s_100m), NA_character_)
  )

# =============================================================================
# 3. Sea level rise by RCP at the sites the sea can reach
# =============================================================================
# England: sites where the planning zone names the sea as a source. Scotland: all
# sites, because the register places them in the region Coastal Scotland. Rise in
# mean sea level in cm above the 1981-2000 mean, at the nearest coastal cell.
sea_levels <- read_data("data/sea_level_rise.csv") %>%
  left_join(select(portfolio_scored, asset_id, region, nation, from_sea), by = "asset_id") %>%
  filter(from_sea | nation == "Scotland") %>%
  select(asset_id, region, rcp, percentile, cm_2030, cm_2050)

# =============================================================================
# 4. Heat
# =============================================================================
hot_days <- read_data("data/hot_days.csv")
portfolio_scored <- join_complete(portfolio_scored, hot_days, "Hot days")
stopifnot(!anyNA(select(portfolio_scored, starts_with("days_"))))

summer_temperature <- read_data("data/summer_temperature.csv")

# =============================================================================
# 5. Save
# =============================================================================
# The Environment Agency publishes the yearly chance for one future, "Climate
# Change 1": the 2050s, with allowances that its product description bases on
# UKCP18 and RCP8.5. There is no RCP4.5 version and none for Scotland.
portfolio_scenarios <- portfolio_scored %>%
  filter(nation == "England") %>%
  mutate(scenario = "RCP8.5", year = 2050, insurability_projected = insurability_2050s)

stopifnot(
  nrow(portfolio_scored) == nrow(portfolio),
  all(portfolio_scored$chance_now %in% band_levels),
  !anyNA(portfolio_scored$insurability_status),
  !anyNA(portfolio_scenarios$insurability_projected)
)

saveRDS(list(
  portfolio_scored    = portfolio_scored,
  portfolio_sf        = st_as_sf(portfolio_scored, coords = c("lon", "lat"), crs = 4326, remove = FALSE),
  portfolio_scenarios = portfolio_scenarios,
  sea_levels          = sea_levels,
  summer_temperature  = summer_temperature,
  bands               = bands,
  benchmark           = BENCHMARK
), "data/portfolio_scored.rds")

print(count(portfolio_scored, nation, chance_now, insurability_status, wt = asset_value_gbp / 1e6, name = "value_gbp_m"))
