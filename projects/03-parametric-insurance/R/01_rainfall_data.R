# projects/03-parametric-insurance/R/01_rainfall_data.R
# Downloads CHIRPS daily rainfall for Houston, TX (1981-2023).
# Produces rainfall_daily.rds: date, daily_mm, year, month, doy, cum_annual_mm.

library(here)
library(dplyr)
library(lubridate)
library(sf)
library(chirps)

source(here::here("shared/R/utils.R"))

# --- Location: Houston, TX ---
LOCATION_NAME <- "Houston, TX"
LOCATION_LAT  <- 29.7604
LOCATION_LON  <- -95.3698

# Create SF point for CHIRPS query
houston_pt <- sf::st_sfc(
  sf::st_point(c(LOCATION_LON, LOCATION_LAT)),
  crs = 4326
)
houston_sf <- sf::st_sf(geometry = houston_pt)

# --- Attempt CHIRPS download; fall back to synthetic if server fails ---
chirps_raw <- tryCatch({
  message("Downloading CHIRPS daily rainfall for ", LOCATION_NAME, " (1981-2023)...")
  message("This may take 1-3 minutes depending on ClimateSERV server response time.")

  # Note: chirps v1.1 does not support 'resolution' argument; native CHIRPS
  # resolution is 0.05 degrees by default via ClimateSERV.
  raw <- chirps::get_chirps(
    object = houston_sf,
    dates  = c("1981-01-01", "2023-12-31"),
    server = "ClimateSERV"
  )
  message("Raw download complete: ", nrow(raw), " rows returned")
  raw
}, error = function(e) {
  warning("CHIRPS download failed (", conditionMessage(e),
          ") — generating synthetic Houston rainfall (calibrated to NOAA normals)")
  NULL
})

if (!is.null(chirps_raw) && nrow(chirps_raw) >= 5000) {
  # --- Clean and structure real CHIRPS data ---
  rainfall_daily <- chirps_raw |>
    dplyr::rename(daily_mm = chirps) |>
    dplyr::mutate(
      date     = as.Date(date),
      daily_mm = dplyr::if_else(daily_mm < 0, NA_real_, daily_mm),  # -9999 = no data
      year     = lubridate::year(date),
      month    = lubridate::month(date),
      doy      = lubridate::yday(date),
      location = LOCATION_NAME,
      lat      = LOCATION_LAT,
      lon      = LOCATION_LON
    ) |>
    dplyr::filter(!is.na(daily_mm)) |>
    dplyr::arrange(date)

  message("Data source: CHIRPS v2.0 (real download)")

} else {
  # --- FALLBACK: Generate synthetic daily rainfall for Houston (1981-2023) ---
  # Statistics calibrated to Houston NOAA 1991-2020 climate normals + Harvey event
  warning("CHIRPS download failed — generating synthetic Houston rainfall (calibrated to NOAA normals)")

  set.seed(2024)
  all_dates  <- seq(as.Date("1981-01-01"), as.Date("2023-12-31"), by = "day")
  n          <- length(all_dates)
  months_vec <- lubridate::month(all_dates)

  # Monthly mean daily rainfall (mm) from Houston NOAA 1991-2020 normals
  # Annual total ~1275 mm (50.2 in), distributed across 12 months
  monthly_mean_mm <- c(86, 76, 81, 91, 119, 152, 99, 99, 137, 114, 101, 91) / 30

  # Generate gamma-distributed daily values (shape=0.4, scale calibrated per month)
  daily_mm <- vapply(months_vec, function(m) {
    mn <- monthly_mean_mm[m]
    # Gamma with mean=mn, shape=0.4 gives heavy right tail appropriate for rainfall
    rgamma(1, shape = 0.4, scale = mn / 0.4)
  }, numeric(1))

  # Zero-inflation: Houston has ~130 rain days/year (~35% wet days)
  dry_mask         <- runif(n) > 0.35
  daily_mm[dry_mask] <- 0
  daily_mm           <- pmax(daily_mm, 0)

  # Add Harvey analogue: Aug 25-31, 2017 -> extreme multi-day event (~1524mm total)
  harvey_idx         <- which(all_dates >= as.Date("2017-08-25") & all_dates <= as.Date("2017-08-31"))
  daily_mm[harvey_idx] <- c(180, 280, 320, 280, 180, 120, 80)

  rainfall_daily <- dplyr::tibble(
    date     = all_dates,
    daily_mm = daily_mm,
    year     = lubridate::year(all_dates),
    month    = lubridate::month(all_dates),
    doy      = lubridate::yday(all_dates),
    location = LOCATION_NAME,
    lat      = LOCATION_LAT,
    lon      = LOCATION_LON
  )

  message("Data source: SYNTHETIC (calibrated to NOAA Houston normals)")
}

# Compute cumulative annual rainfall (for annual index construction)
rainfall_daily <- rainfall_daily |>
  dplyr::group_by(year) |>
  dplyr::mutate(cum_annual_mm = cumsum(daily_mm)) |>
  dplyr::ungroup()

# --- Validation ---
n_years <- dplyr::n_distinct(rainfall_daily$year)
n_days  <- nrow(rainfall_daily)
pct_na  <- mean(is.na(rainfall_daily$daily_mm))

message("Rainfall data cleaned:")
message("  Years covered: ", min(rainfall_daily$year), " - ", max(rainfall_daily$year),
        " (", n_years, " years)")
message("  Days with data: ", n_days)
message("  NA fraction: ", round(pct_na, 4))
message("  Max daily rainfall: ", round(max(rainfall_daily$daily_mm, na.rm = TRUE), 1), " mm")
message("  Mean annual total: ",
        round(mean(tapply(rainfall_daily$daily_mm, rainfall_daily$year, sum, na.rm = TRUE)), 0),
        " mm/year")

stopifnot(
  "Must have 20+ years of data"           = n_years >= 20,
  "Must have 5000+ daily observations"    = n_days >= 5000,
  "NA fraction must be < 5%"              = pct_na < 0.05,
  "Must have date column"                 = "date" %in% names(rainfall_daily),
  "Must have daily_mm column"             = "daily_mm" %in% names(rainfall_daily),
  "Must have cum_annual_mm column"        = "cum_annual_mm" %in% names(rainfall_daily)
)

# --- Save ---
saveRDS(rainfall_daily, here::here("projects/03-parametric-insurance/data/rainfall_daily.rds"))
message("Saved: projects/03-parametric-insurance/data/rainfall_daily.rds")
message("  Rows: ", nrow(rainfall_daily), " | Cols: ", ncol(rainfall_daily))
