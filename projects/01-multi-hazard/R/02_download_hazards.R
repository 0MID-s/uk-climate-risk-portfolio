# projects/01-multi-hazard/R/02_download_hazards.R
# Queries FEMA NFHL flood zones and loads heat/wind hazard data for each asset.
# Produces portfolio_hazards.rds with raw hazard values (0-1) attached.
#
# Flood source:  FEMA MSC ArcGIS REST API (no authentication required)
# Heat source:   ERA5-Land 2m temperature raster (fallback: rule-based US climate proxy)
# Wind source:   ERA5 10m wind raster (fallback: rule-based US climate proxy)

library(here)
library(dplyr)
library(httr)
library(jsonlite)
library(terra)
library(sf)
library(readr)

source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# Load portfolio
# ---------------------------------------------------------------------------
portfolio_df <- readr::read_csv(
  here::here("projects/01-multi-hazard/data/portfolio.csv"),
  show_col_types = FALSE
)

message("Loaded portfolio: ", nrow(portfolio_df), " assets")

# ---------------------------------------------------------------------------
# FLOOD — FEMA NFHL via ArcGIS REST API (EPSG:4326 input, no auth required)
# ---------------------------------------------------------------------------
# Endpoint: National Flood Hazard Layer (NFHL) MapServer layer 28 (S_FLD_HAZ_AR)
FEMA_NFHL_URL <- "https://msc.fema.gov/arcgis/rest/services/NFHL/MapServer/28/query"

#' Query FEMA NFHL flood zone for a single point (lon, lat in EPSG:4326).
#' Returns the FLD_ZONE string or NA on failure.
query_fema_flood_zone <- function(lon, lat) {
  # Build geometry parameter as ArcGIS JSON point
  geom_json <- paste0('{"x":', lon, ',"y":', lat, ',"spatialReference":{"wkid":4326}}')

  resp <- tryCatch(
    httr::GET(
      url = FEMA_NFHL_URL,
      query = list(
        geometry        = geom_json,
        geometryType    = "esriGeometryPoint",
        inSR            = "4326",
        spatialRel      = "esriSpatialRelIntersects",
        outFields       = "FLD_ZONE,ZONE_SUBTY,STATIC_BFE",
        returnGeometry  = "false",
        f               = "json"
      ),
      httr::timeout(15)
    ),
    error = function(e) {
      message("  FEMA API request error: ", conditionMessage(e))
      NULL
    }
  )

  if (is.null(resp) || httr::http_error(resp)) {
    return(list(fld_zone = NA_character_, static_bfe = NA_real_))
  }

  content_text <- httr::content(resp, as = "text", encoding = "UTF-8")
  parsed <- tryCatch(
    jsonlite::fromJSON(content_text, simplifyVector = FALSE),
    error = function(e) NULL
  )

  if (is.null(parsed) || is.null(parsed$features) || length(parsed$features) == 0) {
    # Outside NFHL coverage
    return(list(fld_zone = "OUTSIDE", static_bfe = NA_real_))
  }

  attrs <- parsed$features[[1]]$attributes
  fld_zone  <- if (!is.null(attrs$FLD_ZONE))  as.character(attrs$FLD_ZONE)  else NA_character_
  static_bfe <- if (!is.null(attrs$STATIC_BFE)) as.numeric(attrs$STATIC_BFE) else NA_real_

  list(fld_zone = fld_zone, static_bfe = static_bfe)
}

#' Convert FEMA flood zone designation to a numeric hazard score (0-1).
fema_zone_to_score <- function(fld_zone, static_bfe = NA) {
  if (is.na(fld_zone) || fld_zone == "OUTSIDE") return(0.0)

  zone_upper <- toupper(trimws(fld_zone))

  # Coastal high-velocity (highest risk)
  if (zone_upper %in% c("VE", "V")) return(1.0)

  # AE with BFE data (slightly elevated over plain AE)
  if (zone_upper == "AE" && !is.na(static_bfe) && static_bfe > 0) return(0.9)

  # SFHA zones
  if (zone_upper %in% c("A", "AE", "AO", "AH", "AR", "A99")) return(0.8)

  # Moderate flood hazard (0.2% annual chance / 500-year)
  # FEMA encodes shaded X as "X" with ZONE_SUBTY = "0.2 PCT ANNUAL CHANCE FLOOD HAZARD"
  # Unshaded X has no ZONE_SUBTY or blank — both handled here conservatively
  if (zone_upper == "X") return(0.3)

  # Undetermined
  if (zone_upper == "D") return(0.2)

  # Unknown designation — conservative moderate score
  0.1
}

# Query each asset, with rate-limiting
message("Querying FEMA NFHL for ", nrow(portfolio_df), " assets...")
flood_results <- vector("list", nrow(portfolio_df))
fema_api_available <- TRUE

for (i in seq_len(nrow(portfolio_df))) {
  asset <- portfolio_df[i, ]
  message("  [", i, "/", nrow(portfolio_df), "] ",
          asset$name, " (", asset$city, ") lon=", asset$lon, " lat=", asset$lat)

  result <- query_fema_flood_zone(asset$lon, asset$lat)
  flood_results[[i]] <- result

  # Detect if API is consistently unreachable after 3 failures
  if (i <= 3 && is.na(result$fld_zone)) {
    fema_api_available <- FALSE
  }

  if (i < nrow(portfolio_df)) Sys.sleep(0.5)
}

# Extract flood zone and compute raw scores
fld_zones   <- vapply(flood_results, function(r) r$fld_zone,   character(1))
static_bfes <- vapply(flood_results, function(r) r$static_bfe, numeric(1))

flood_scores_raw <- mapply(fema_zone_to_score, fld_zones, static_bfes)

message("FEMA query complete. Zones found: ",
        paste(sort(unique(fld_zones[!is.na(fld_zones)])), collapse = ", "))

# ---------------------------------------------------------------------------
# FLOOD FALLBACK — if API was completely unreachable, use geography-based proxy
# ---------------------------------------------------------------------------
# Check if we got all NAs or all zeros (API unreachable)
api_failed <- all(is.na(fld_zones)) || all(fld_zones == "OUTSIDE" | is.na(fld_zones))

if (api_failed) {
  warning(
    "FEMA NFHL API unreachable — using geography-based flood proxy. ",
    "Re-run with internet access for production use."
  )

  # Coastal/low-elevation proximity-based scores per city
  # Based on FEMA FIRMs and known flood risk: Miami > Houston > New York > Dallas/LA > Chicago > Phoenix
  city_flood_proxy <- c(
    Miami        = 0.85,
    Houston      = 0.70,
    "New York"   = 0.55,
    Dallas       = 0.35,
    "Los Angeles"= 0.30,
    Chicago      = 0.25,
    Phoenix      = 0.10
  )

  flood_scores_raw <- vapply(portfolio_df$city, function(city) {
    score <- city_flood_proxy[city]
    if (is.na(score)) 0.2 else score
  }, numeric(1))

  fld_zones <- rep("PROXY", nrow(portfolio_df))
  message("Flood fallback applied: geography-based proxy scores used")
}

# ---------------------------------------------------------------------------
# HEAT — ERA5-Land 2m temperature OR rule-based US climate proxy
# ---------------------------------------------------------------------------
era5_heat_paths <- c(
  here::here("data/raw/era5/era5_land_temp.nc"),
  here::here("data/raw/era5/era5_2m_temp.nc"),
  here::here("data/raw/era5/download_era5.nc")
)
era5_heat_path <- Filter(file.exists, era5_heat_paths)
era5_heat_path <- if (length(era5_heat_path) > 0) era5_heat_path[1] else NULL

if (!is.null(era5_heat_path)) {
  message("Loading ERA5 heat data from: ", era5_heat_path)

  heat_rast <- tryCatch(terra::rast(era5_heat_path), error = function(e) {
    message("  Failed to load ERA5 heat raster: ", conditionMessage(e))
    NULL
  })

  if (!is.null(heat_rast)) {
    # Compute summer (JJA) maximum temperature if multiple layers
    if (terra::nlyr(heat_rast) > 1) {
      # Assume monthly layers; JJA = layers 6, 7, 8 if 12 monthly layers
      if (terra::nlyr(heat_rast) >= 12) {
        heat_rast <- max(heat_rast[[6:8]])
      } else {
        heat_rast <- max(heat_rast)
      }
    }

    # Reproject to WGS84 if needed
    if (!terra::same.crs(heat_rast, "EPSG:4326")) {
      heat_rast <- reproject_to_wgs84(heat_rast)
    }

    # Extract at asset locations using bilinear interpolation
    pts <- terra::vect(
      data.frame(x = portfolio_df$lon, y = portfolio_df$lat),
      geom = c("x", "y"), crs = "EPSG:4326"
    )
    heat_extracted <- terra::extract(heat_rast, pts, method = "bilinear")[, 2]

    # Normalise to 0-1 using min-max
    heat_scores_raw <- normalise_to_01(heat_extracted, method = "minmax")
    heat_raster_path <- era5_heat_path
    message("ERA5 heat extraction complete")
  } else {
    heat_rast <- NULL
  }
} else {
  heat_rast <- NULL
}

if (is.null(heat_rast)) {
  warning(
    "ERA5 heat data not available — using rule-based heat proxy. ",
    "Download ERA5-Land 2m temperature for production use."
  )

  # Rule-based heat proxy from US climate zones
  # Phoenix = extreme desert heat; Miami/Houston = subtropical; Chicago = continental cold
  city_heat_proxy <- c(
    Phoenix       = 0.95,
    Miami         = 0.85,
    Houston       = 0.80,
    Dallas        = 0.75,
    "Los Angeles" = 0.55,
    "New York"    = 0.45,
    Chicago       = 0.35
  )

  heat_scores_raw <- vapply(portfolio_df$city, function(city) {
    score <- city_heat_proxy[city]
    if (is.na(score)) 0.5 else score
  }, numeric(1))

  heat_raster_path <- NA_character_
  message("Heat fallback applied: rule-based climate proxy scores used")
}

# ---------------------------------------------------------------------------
# WIND — ERA5 10m wind components OR rule-based US climate proxy
# ---------------------------------------------------------------------------
era5_wind_paths <- c(
  here::here("data/raw/era5/era5_wind_u10.nc"),
  here::here("data/raw/era5/era5_wind_v10.nc"),
  here::here("data/raw/era5/era5_10m_wind.nc")
)

# Check for u10/v10 component files
era5_u10 <- if (file.exists(era5_wind_paths[1])) era5_wind_paths[1] else NULL
era5_v10 <- if (file.exists(era5_wind_paths[2])) era5_wind_paths[2] else NULL
era5_wind_combined <- if (file.exists(era5_wind_paths[3])) era5_wind_paths[3] else NULL

wind_rast <- NULL

if (!is.null(era5_u10) && !is.null(era5_v10)) {
  message("Loading ERA5 wind components: u10 and v10")
  u10 <- tryCatch(terra::rast(era5_u10), error = function(e) NULL)
  v10 <- tryCatch(terra::rast(era5_v10), error = function(e) NULL)

  if (!is.null(u10) && !is.null(v10)) {
    # Compute wind speed as sqrt(u^2 + v^2) — annual mean if multiple layers
    if (terra::nlyr(u10) > 1) u10 <- mean(u10)
    if (terra::nlyr(v10) > 1) v10 <- mean(v10)
    wind_rast <- sqrt(u10^2 + v10^2)
    message("Wind speed computed from ERA5 u10/v10 components")
  }
} else if (!is.null(era5_wind_combined)) {
  message("Loading ERA5 combined wind raster: ", era5_wind_combined)
  wind_rast <- tryCatch(terra::rast(era5_wind_combined), error = function(e) NULL)
  if (!is.null(wind_rast) && terra::nlyr(wind_rast) > 1) wind_rast <- mean(wind_rast)
}

if (!is.null(wind_rast)) {
  # Reproject to WGS84 if needed
  if (!terra::same.crs(wind_rast, "EPSG:4326")) {
    wind_rast <- reproject_to_wgs84(wind_rast)
  }

  pts <- terra::vect(
    data.frame(x = portfolio_df$lon, y = portfolio_df$lat),
    geom = c("x", "y"), crs = "EPSG:4326"
  )
  wind_extracted <- terra::extract(wind_rast, pts, method = "bilinear")[, 2]
  wind_scores_raw <- normalise_to_01(wind_extracted, method = "minmax")
  message("ERA5 wind extraction complete")
} else {
  warning(
    "ERA5 wind data not available — using rule-based wind proxy. ",
    "Download ERA5 10m wind components for production use."
  )

  # Rule-based wind proxy from US climate patterns
  # Chicago/Dallas/Houston = high wind exposure; Phoenix/LA = low
  city_wind_proxy <- c(
    Chicago       = 0.80,
    Dallas        = 0.60,
    "New York"    = 0.65,
    Houston       = 0.50,
    Miami         = 0.55,
    "Los Angeles" = 0.35,
    Phoenix       = 0.30
  )

  wind_scores_raw <- vapply(portfolio_df$city, function(city) {
    score <- city_wind_proxy[city]
    if (is.na(score)) 0.4 else score
  }, numeric(1))

  message("Wind fallback applied: rule-based climate proxy scores used")
}

# ---------------------------------------------------------------------------
# Assemble output data frame
# ---------------------------------------------------------------------------
portfolio_hazards <- portfolio_df |>
  dplyr::mutate(
    fld_zone        = fld_zones,
    flood_score_raw = as.numeric(flood_scores_raw),
    heat_score_raw  = as.numeric(heat_scores_raw),
    wind_score_raw  = as.numeric(wind_scores_raw)
  )

# Validate output
stopifnot(
  "Must have 30 rows" = nrow(portfolio_hazards) == 30L,
  "flood_score_raw must be present" = "flood_score_raw" %in% names(portfolio_hazards),
  "heat_score_raw must be present" = "heat_score_raw" %in% names(portfolio_hazards),
  "wind_score_raw must be present" = "wind_score_raw" %in% names(portfolio_hazards),
  "No NA in flood_score_raw" = all(!is.na(portfolio_hazards$flood_score_raw)),
  "No NA in heat_score_raw" = all(!is.na(portfolio_hazards$heat_score_raw)),
  "No NA in wind_score_raw" = all(!is.na(portfolio_hazards$wind_score_raw)),
  "flood_score_raw in [0,1]" = all(portfolio_hazards$flood_score_raw >= 0 & portfolio_hazards$flood_score_raw <= 1),
  "heat_score_raw in [0,1]" = all(portfolio_hazards$heat_score_raw >= 0 & portfolio_hazards$heat_score_raw <= 1),
  "wind_score_raw in [0,1]" = all(portfolio_hazards$wind_score_raw >= 0 & portfolio_hazards$wind_score_raw <= 1)
)

# Save output
saveRDS(portfolio_hazards,
        here::here("projects/01-multi-hazard/data/portfolio_hazards.rds"))

message("Hazard data attached for ", nrow(portfolio_hazards), " assets")
message("Flood zones: ", paste(sort(unique(portfolio_hazards$fld_zone[!is.na(portfolio_hazards$fld_zone)])), collapse = ", "))
message("Score ranges:")
message("  flood: [", round(min(portfolio_hazards$flood_score_raw), 3), ", ",
        round(max(portfolio_hazards$flood_score_raw), 3), "]")
message("  heat:  [", round(min(portfolio_hazards$heat_score_raw), 3), ", ",
        round(max(portfolio_hazards$heat_score_raw), 3), "]")
message("  wind:  [", round(min(portfolio_hazards$wind_score_raw), 3), ", ",
        round(max(portfolio_hazards$wind_score_raw), 3), "]")
message("Saved: ", here::here("projects/01-multi-hazard/data/portfolio_hazards.rds"))

# Export named objects for downstream sourcing (Plan 02 consumption)
flood_zones_df   <- portfolio_hazards |> dplyr::select(asset_id, name, city, fld_zone, flood_score_raw)
heat_raster_path <- heat_raster_path
wind_stations_df <- portfolio_hazards |> dplyr::select(asset_id, name, city, wind_score_raw)
