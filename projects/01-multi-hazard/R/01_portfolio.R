# projects/01-multi-hazard/R/01_portfolio.R
# Creates the 30-asset synthetic US portfolio for Phase 1 physical risk scoring.
# Sector breakdown: Real Estate (10), Energy & Utilities (8), Financial Services (6), Industrials (6)
# Geography: Miami, Houston, New York, Phoenix, Chicago, Los Angeles, Dallas

library(here)
library(tibble)
library(dplyr)
library(readr)
library(scales)

source(here::here("shared/R/utils.R"))

portfolio_df <- tibble(
  asset_id = paste0("A", sprintf("%03d", 1:30)),

  name = c(
    # Real Estate / REITs (10)
    "Brickell Financial Tower",          # Miami waterfront office
    "Edgewater Luxury Condominiums",     # Miami waterfront condo
    "Galleria Office Complex",           # Houston commercial RE
    "Greenway Plaza Tower",              # Houston commercial RE
    "One World Trade Center Annex",      # New York Manhattan office
    "Rockefeller Plaza East",            # New York Manhattan office
    "Wilshire Grand Tower",              # Los Angeles
    "Willis Tower Office Park",          # Chicago
    "CityNorth Corporate Campus",        # Phoenix
    "Uptown Dallas Office Tower",        # Dallas

    # Energy & Utilities (8)
    "Gulf Coast Refinery Complex",       # Houston refinery
    "Baytown Petrochemical Facility",    # Houston chemical plant
    "Port of Miami Power Station",       # Miami power plant
    "Brooklyn Navy Yard Substation",     # New York substation
    "Chicago Gas Storage Terminal",      # Chicago gas storage
    "Sonoran Desert Solar Farm",         # Phoenix solar
    "Los Angeles LNG Terminal",          # LA LNG
    "Oncor Wind Energy Farm",            # Dallas wind

    # Financial Services (6)
    "JPM Chase Manhattan HQ",           # New York HQ bank
    "Chicago Board of Trade Building",  # Chicago exchange
    "Frost Bank Insurance HQ",          # Houston insurance HQ
    "Regions Bank Miami Regional",      # Miami regional bank
    "BlackRock Asset Management LA",    # Los Angeles
    "First National Bank Dallas",       # Dallas bank cluster

    # Industrials / Manufacturing (6)
    "Deer Park Manufacturing Plant",    # Houston
    "O'Hare Logistics Hub",             # Chicago
    "Port of Los Angeles Facility",     # LA port
    "Doral Industrial Park",            # Miami
    "Mesa Data Centre Campus",          # Phoenix
    "DFW Distribution Centre"           # Dallas
  ),

  sector = c(
    # Real Estate (10)
    rep("Real Estate", 10),
    # Energy & Utilities (8)
    rep("Energy & Utilities", 8),
    # Financial Services (6)
    rep("Financial Services", 6),
    # Industrials (6)
    rep("Industrials", 6)
  ),

  asset_type = c(
    # Real Estate (10)
    "Office Building", "Condominium Tower", "Office Building", "Office Building",
    "Office Tower", "Office Tower", "Office Tower", "Office Building",
    "Corporate Campus", "Office Tower",
    # Energy & Utilities (8)
    "Refinery", "Chemical Plant", "Power Plant", "Electrical Substation",
    "Gas Storage Facility", "Solar Farm", "LNG Terminal", "Wind Farm",
    # Financial Services (6)
    "Bank HQ", "Exchange Building", "Insurance HQ", "Regional Bank",
    "Asset Manager Office", "Bank Branch Cluster",
    # Industrials (6)
    "Manufacturing Plant", "Logistics Hub", "Port Facility",
    "Industrial Park", "Data Centre", "Distribution Centre"
  ),

  city = c(
    # Real Estate (10)
    "Miami", "Miami", "Houston", "Houston",
    "New York", "New York", "Los Angeles", "Chicago",
    "Phoenix", "Dallas",
    # Energy & Utilities (8)
    "Houston", "Houston", "Miami", "New York",
    "Chicago", "Phoenix", "Los Angeles", "Dallas",
    # Financial Services (6)
    "New York", "Chicago", "Houston", "Miami",
    "Los Angeles", "Dallas",
    # Industrials (6)
    "Houston", "Chicago", "Los Angeles", "Miami",
    "Phoenix", "Dallas"
  ),

  lat = c(
    # Real Estate (10) — Miami, Houston, New York, LA, Chicago, Phoenix, Dallas
    25.7617, 25.8031,   # Miami (Brickell, Edgewater)
    29.7604, 29.7380,   # Houston (Galleria, Greenway)
    40.7128, 40.7580,   # New York (WTC area, Rockefeller)
    34.0522,            # Los Angeles (Wilshire)
    41.8781,            # Chicago (Willis Tower)
    33.4484,            # Phoenix (CityNorth)
    32.7767,            # Dallas (Uptown)
    # Energy & Utilities (8)
    29.7280, 29.7355,   # Houston (Gulf Coast refinery, Baytown area)
    25.7589,            # Miami (Port of Miami)
    40.6981,            # New York (Brooklyn Navy Yard)
    41.8900,            # Chicago (gas storage)
    33.5722,            # Phoenix (Sonoran solar)
    33.7402,            # Los Angeles (LNG terminal, San Pedro area)
    32.8998,            # Dallas (Oncor wind area)
    # Financial Services (6)
    40.7080,            # New York (Chase Manhattan)
    41.8776,            # Chicago (CBOT)
    29.7502,            # Houston (Frost Bank)
    25.7743,            # Miami (Regions Bank)
    34.0430,            # Los Angeles (BlackRock)
    32.7820,            # Dallas (First National)
    # Industrials (6)
    29.6905,            # Houston (Deer Park)
    41.9742,            # Chicago (O'Hare)
    33.7361,            # Los Angeles (Port of LA)
    25.8154,            # Miami (Doral)
    33.4152,            # Phoenix (Mesa)
    32.8998             # Dallas (DFW area)
  ),

  lon = c(
    # Real Estate (10)
    -80.1918, -80.1905, # Miami
    -95.3698, -95.4355, # Houston
    -74.0059, -73.9780, # New York
    -118.2437,          # Los Angeles
    -87.6298,           # Chicago
    -111.9927,          # Phoenix
    -96.7970,           # Dallas
    # Energy & Utilities (8)
    -95.2150, -94.9774, # Houston area refineries
    -80.1727,           # Miami (Port)
    -73.9742,           # New York (Brooklyn Navy Yard)
    -87.7100,           # Chicago
    -111.8990,          # Phoenix (Sonoran)
    -118.2776,          # Los Angeles (San Pedro)
    -97.0369,           # Dallas
    # Financial Services (6)
    -74.0098,           # New York
    -87.6329,           # Chicago
    -95.3698,           # Houston
    -80.1990,           # Miami
    -118.2610,          # Los Angeles
    -96.8200,           # Dallas
    # Industrials (6)
    -95.1235,           # Houston (Deer Park)
    -87.9073,           # Chicago (O'Hare)
    -118.2620,          # Los Angeles (Port)
    -80.3448,           # Miami (Doral)
    -111.8318,          # Phoenix (Mesa)
    -97.0400            # Dallas (DFW)
  ),

  asset_value_usd = c(
    # Real Estate (10)
    850e6, 1100e6,      # Miami (waterfront offices/condos)
    380e6, 520e6,       # Houston (commercial RE)
    1800e6, 1600e6,     # New York (Manhattan office towers)
    700e6,              # Los Angeles
    400e6,              # Chicago
    200e6,              # Phoenix
    350e6,              # Dallas
    # Energy & Utilities (8)
    1500e6, 1000e6,     # Houston (refinery, chemical plant)
    500e6,              # Miami (power plant)
    300e6,              # New York (substation)
    400e6,              # Chicago (gas storage)
    150e6,              # Phoenix (solar)
    600e6,              # Los Angeles (LNG)
    200e6,              # Dallas (wind)
    # Financial Services (6)
    1000e6,             # New York (bank HQ)
    800e6,              # Chicago (exchange)
    400e6,              # Houston (insurance HQ)
    200e6,              # Miami (regional bank)
    300e6,              # Los Angeles (asset manager)
    150e6,              # Dallas (bank cluster)
    # Industrials (6)
    500e6,              # Houston (manufacturing)
    350e6,              # Chicago (logistics)
    600e6,              # Los Angeles (port)
    250e6,              # Miami (industrial park)
    300e6,              # Phoenix (data centre)
    200e6               # Dallas (distribution)
  )
)

# Validate portfolio dimensions and column completeness
stopifnot(
  "Portfolio must have 30 rows" = nrow(portfolio_df) == 30L,
  "No NA in lat" = all(!is.na(portfolio_df$lat)),
  "No NA in lon" = all(!is.na(portfolio_df$lon)),
  "No NA in asset_value_usd" = all(!is.na(portfolio_df$asset_value_usd)),
  "lat in valid US range" = all(portfolio_df$lat >= 20 & portfolio_df$lat <= 50),
  "lon in valid US range" = all(portfolio_df$lon >= -130 & portfolio_df$lon <= -65)
)

# Validate sector counts
sector_counts <- table(portfolio_df$sector)
stopifnot(
  "Real Estate must have 10 assets" = sector_counts["Real Estate"] == 10L,
  "Energy & Utilities must have 8 assets" = sector_counts["Energy & Utilities"] == 8L,
  "Financial Services must have 6 assets" = sector_counts["Financial Services"] == 6L,
  "Industrials must have 6 assets" = sector_counts["Industrials"] == 6L
)

# Save as reference CSV
readr::write_csv(portfolio_df, here::here("projects/01-multi-hazard/data/portfolio.csv"))

message("Portfolio created: ", nrow(portfolio_df), " assets across ",
        n_distinct(portfolio_df$sector), " sectors")
message("Sector breakdown: ",
        paste(names(sector_counts), sector_counts, sep = "=", collapse = ", "))
message("Asset value range: $",
        scales::label_comma()(min(portfolio_df$asset_value_usd)),
        " - $", scales::label_comma()(max(portfolio_df$asset_value_usd)))
message("CSV saved to: ", here::here("projects/01-multi-hazard/data/portfolio.csv"))
