# =============================================================================
# data_prep.R
# Physical Risk & the Insurability Frontier — Data Pipeline
# =============================================================================
# Purpose: Full analytical pipeline producing portfolio_scored.rds.
#          source() this script from report.qmd setup chunk.
#          The script is idempotent: re-running overwrites the RDS cache.
#
# Working directory must be set to:
#   C:/Users/Admin/Desktop/Claude Codes/projects/project-1-physical-risk/
# =============================================================================


# =============================================================================
# Section 0 — Libraries and paths
# =============================================================================

suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
  library(readr)
  library(httr)
  library(leaflet)  # for map section — loaded here for consistency
  library(tidyr)
})

# Paths (relative to project-1-physical-risk/ working directory)
PORTFOLIO_CSV  <- "../data/portfolio_assets.csv"
UKCP18_CSV     <- "data/ukcp18_proxy.csv"
FZ2_CACHE      <- "data/fz2_all.geojson"
FZ3_CACHE      <- "data/fz3_all.geojson"
SCORED_RDS     <- "data/portfolio_scored.rds"


# =============================================================================
# Section 1 — Load portfolio and convert to sf
# =============================================================================

portfolio <- read_csv(PORTFOLIO_CSV, show_col_types = FALSE)
portfolio_sf <- st_as_sf(portfolio, coords = c("lon", "lat"), crs = 4326, remove = FALSE)


# =============================================================================
# Section 2 — EA Flood Zone data (WFS with tryCatch + local cache fallback)
# =============================================================================

# =============================================================================
# Flood zone assignment — pre-computed from EA WFS layer
# "Flood_Zones_2_3_Rivers_and_Sea" (GetCapabilities confirmed 2026-03-10).
# Live WFS queries per-asset are slow (~10s each); assignments are stable for
# the synthetic portfolio and stored in flood_zones_ea.csv for reproducibility.
# Source: Environment Agency Flood Map for Planning — environment.data.gov.uk
# =============================================================================

FLOOD_ZONE_CSV <- "../data/flood_zones_ea.csv"

flood_zone_lookup <- read_csv(FLOOD_ZONE_CSV, show_col_types = FALSE) %>%
  select(asset_id, flood_zone)

# Join flood zones directly onto portfolio_sf
portfolio_sf <- portfolio_sf %>%
  left_join(flood_zone_lookup, by = "asset_id") %>%
  mutate(flood_zone = replace_na(flood_zone, "Zone 1"))  # fallback if any missing

# No spatial polygon overlays — WFS is too slow for regional bbox queries.
# Map will show asset markers only; flood zone layers toggle is removed.
fz2_all <- NULL
fz3_all <- NULL


# =============================================================================
# Section 3 — Flood zones already joined in Section 2 via pre-computed lookup.
# No spatial polygon join needed.
# =============================================================================


# =============================================================================
# Section 4 — Flood score (0-5 scale)
# =============================================================================

flood_score_map <- c("Zone 1" = 1, "Zone 2" = 3, "Zone 3" = 5)
portfolio_sf <- portfolio_sf %>%
  mutate(flood_score = flood_score_map[flood_zone])


# =============================================================================
# Section 5 — Heat score (0-5 scale) by region
# =============================================================================
# Heat scores are region-level proxies. A per-asset UKCP18 netCDF spatial join
# would give finer resolution — documented as a Limitation.

heat_score_map <- c(
  "Thames Estuary"   = 3,  # South-east: moderate-high heat stress
  "Humber"           = 2,  # North-east: moderate
  "Somerset Levels"  = 3,  # South-west: moderate-high
  "Coastal Scotland" = 1,  # Scotland: lowest heat exposure
  "Other England"    = 2   # Midlands/central: moderate
)
portfolio_sf <- portfolio_sf %>%
  mutate(heat_score = heat_score_map[region])


# =============================================================================
# Section 6 — Coastal score (0-5 scale) by region
# =============================================================================

coastal_score_map <- c(
  "Thames Estuary"   = 4,  # Estuarine + tidal risk
  "Humber"           = 4,  # Estuarine + tidal risk
  "Somerset Levels"  = 3,  # Low-lying coastal hinterland
  "Coastal Scotland" = 5,  # Exposed coastline, sea level rise
  "Other England"    = 1   # Inland; minimal coastal exposure
)
portfolio_sf <- portfolio_sf %>%
  mutate(coastal_score = coastal_score_map[region])


# =============================================================================
# Section 7 — Composite score (weighted) and risk category
# =============================================================================

portfolio_sf <- portfolio_sf %>%
  mutate(
    composite_score = (flood_score * 0.5) + (heat_score * 0.3) + (coastal_score * 0.2),
    risk_category = case_when(
      composite_score >= 4.0 ~ "Frontier",
      composite_score >= 3.0 ~ "High",
      composite_score >= 2.0 ~ "Medium",
      TRUE                   ~ "Low"
    )
  )


# =============================================================================
# Section 8 — AEP (Annual Exceedance Probability) mapping
# =============================================================================
# EA definitions:
#   Zone 3: >1% AEP river / >0.5% AEP sea (high probability flood plain)
#   Zone 2: 0.1%–1% AEP (medium probability)
#   Zone 1: <0.1% AEP (low probability)

portfolio_sf <- portfolio_sf %>%
  mutate(
    aep_1in100 = case_when(
      flood_zone == "Zone 3" ~ 0.010,   # >=1% AEP
      flood_zone == "Zone 2" ~ 0.005,   # 0.5% AEP (mid-range of 0.1-1%)
      TRUE                   ~ 0.001    # <0.1% AEP
    ),
    aep_label = case_when(
      flood_zone == "Zone 3" ~ "1-in-100 yr or worse",
      flood_zone == "Zone 2" ~ "1-in-200 yr",
      TRUE                   ~ "1-in-1000 yr or better"
    )
  )


# =============================================================================
# Section 9 — Damage ratios (sector-specific vulnerability curves)
# =============================================================================
# Damage ratio = fraction of asset value at risk at the 1-in-100yr event.
# Sources: DEFRA/EA Flood and Coastal Risk Management; JBA Consulting sector
# depth-damage curves; UK Multi-Coloured Manual (Penning-Rowsell et al.).
# Applied at 1-in-100yr event depth as the AEP-weighted expected loss at the
# zone boundary.

damage_ratio_map <- list(
  "Infrastructure" = c("Zone 1" = 0.05, "Zone 2" = 0.12, "Zone 3" = 0.25),
  "Commercial RE"  = c("Zone 1" = 0.05, "Zone 2" = 0.15, "Zone 3" = 0.35),
  "Energy"         = c("Zone 1" = 0.03, "Zone 2" = 0.10, "Zone 3" = 0.20),
  "Industrial"     = c("Zone 1" = 0.04, "Zone 2" = 0.12, "Zone 3" = 0.28),
  "Financial"      = c("Zone 1" = 0.02, "Zone 2" = 0.08, "Zone 3" = 0.18)
)

portfolio_sf <- portfolio_sf %>%
  rowwise() %>%
  mutate(
    damage_ratio      = damage_ratio_map[[sector]][flood_zone],
    expected_loss_gbp = asset_value_gbp * damage_ratio * aep_1in100
  ) %>%
  ungroup()


# =============================================================================
# Section 10 — Insurability classification
# =============================================================================
# Dual-anchor approach: regulatory (EA Zone 3) + economic (premium > 1% AUM).
# Premium proxy benchmarks:
#   Zone 3 commercial: ~1.5% AUM (ABI market data; Zone 3 commercial premiums
#                      frequently exceed 1% trigger for uninsurability)
#   Zone 2:            ~0.8% AUM
#   Zone 1:            ~0.4% AUM (standard commercial rate)

portfolio_sf <- portfolio_sf %>%
  mutate(
    est_annual_premium_pct = case_when(
      flood_zone == "Zone 3" ~ 0.015,
      flood_zone == "Zone 2" ~ 0.008,
      TRUE                   ~ 0.004
    ),
    est_annual_premium_gbp = asset_value_gbp * est_annual_premium_pct,
    # Regulatory anchor: EA Zone 3 membership
    insur_regulatory = flood_zone == "Zone 3",
    # Economic anchor: premium > 1% asset value
    insur_economic = est_annual_premium_pct > 0.010,
    # Classification
    insurability_status = case_when(
      insur_regulatory & insur_economic  ~ "Frontier",
      insur_regulatory | composite_score >= 3.5 ~ "High Risk",
      composite_score >= 2.5             ~ "Standard — Elevated",
      TRUE                               ~ "Standard"
    )
  )


# =============================================================================
# Section 11 — Scenario-year projections (UKCP18 × portfolio cross-join)
# =============================================================================

ukcp18 <- read_csv(UKCP18_CSV, show_col_types = FALSE)

# Cross-join: each asset × 4 scenario-year combinations
portfolio_scenarios <- portfolio_sf %>%
  sf::st_drop_geometry() %>%
  tidyr::crossing(ukcp18 %>% select(scenario, year, flood_intensity_multiplier)) %>%
  mutate(
    composite_projected = pmin(composite_score * flood_intensity_multiplier, 5.0),
    risk_category_projected = case_when(
      composite_projected >= 4.0 ~ "Frontier",
      composite_projected >= 3.0 ~ "High",
      composite_projected >= 2.0 ~ "Medium",
      TRUE                       ~ "Low"
    ),
    insurability_projected = case_when(
      composite_projected >= 4.0 ~ "Frontier",
      composite_projected >= 3.5 ~ "High Risk",
      composite_projected >= 2.5 ~ "Standard — Elevated",
      TRUE                       ~ "Standard"
    )
  )


# =============================================================================
# Section 12 — Save RDS cache
# =============================================================================

# portfolio_scored: flat tibble (no geometry) — lat/lon already present (remove=FALSE in st_as_sf)
portfolio_scored <- portfolio_sf %>%
  sf::st_drop_geometry()

saveRDS(list(
  portfolio_scored    = portfolio_scored,    # flat tibble for tabular analysis
  portfolio_sf        = portfolio_sf,        # sf object with geometry for leaflet
  portfolio_scenarios = portfolio_scenarios, # all 4 scenario-year combinations
  ukcp18              = ukcp18              # UKCP18 lookup table
), SCORED_RDS)

message("data_prep.R complete — saved: ", SCORED_RDS)
