# scripts/download_chirps.R
# Download CHIRPS v2.0 daily rainfall data from the Climate Hazards Center.
# No authentication required.
#
# Usage:
#   source(here::here("scripts/download_chirps.R"))    # via download_all.R
#   Rscript scripts/download_chirps.R                  # standalone
#
# Output: data/raw/chirps/chirps_{start_date}_{end_date}.tif

library(here)
library(chirps)
library(terra)

download_chirps <- function(
  output_dir   = here::here("data/raw/chirps"),
  # Default bbox: East Africa (Kenya/Tanzania region)
  # lon_range: c(min_lon, max_lon), lat_range: c(min_lat, max_lat)
  lon_range    = c(33.9, 42.0),
  lat_range    = c(-4.7, 5.0),
  start_date   = "2000-01-01",
  end_date     = "2020-12-31"
) {
  fname       <- paste0("chirps_", gsub("-", "", start_date), "_", gsub("-", "", end_date), ".tif")
  target_file <- file.path(output_dir, fname)

  if (file.exists(target_file)) {
    message("CHIRPS already downloaded — skipping: ", target_file)
    return(invisible(target_file))
  }

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  # Build coordinate data frame for chirps::get_chirps()
  lonlat <- data.frame(
    lon = c(lon_range[1], lon_range[2]),
    lat = c(lat_range[1], lat_range[2])
  )
  dates <- c(start_date, end_date)

  message("Downloading CHIRPS data ", start_date, " to ", end_date,
          " (bbox: lon ", lon_range[1], "\u2013", lon_range[2],
          ", lat ", lat_range[1], "\u2013", lat_range[2], ")...")
  message("Note: Large date ranges may take several minutes.")

  r <- chirps::get_chirps(lonlat, dates, server = "CHC", as.raster = TRUE)
  # get_chirps with as.raster=TRUE returns a SpatRaster (via terra)
  terra::writeRaster(r, target_file, overwrite = FALSE)

  message("CHIRPS downloaded: ", target_file)
  invisible(target_file)
}

# Run if this script is the direct entry point (e.g. Rscript scripts/download_chirps.R).
# sys.nframe() == 0L is FALSE when sourced by another script (e.g. download_all.R),
# preventing double-execution when the orchestrator sources and calls explicitly.
if (sys.nframe() == 0L) {
  download_chirps()
}
