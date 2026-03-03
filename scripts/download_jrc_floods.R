# scripts/download_jrc_floods.R
# Download JRC Global Flood Hazard Maps from the EU Joint Research Centre.
# Source: https://data.jrc.ec.europa.eu/dataset/jrc-floods-floodmapgl_rp100y-tif
# No authentication required.
#
# Usage:
#   source(here::here("scripts/download_jrc_floods.R"))
#   Rscript scripts/download_jrc_floods.R
#
# Output: data/raw/jrc_floods/jrc_flood_rp{N}y.tif
# Available return periods: 10, 20, 50, 100, 200, 500 (years)

library(here)
library(httr)

download_jrc_floods <- function(
  output_dir     = here::here("data/raw/jrc_floods"),
  return_period  = 100   # years: one of 10, 20, 50, 100, 200, 500
) {
  valid_periods <- c(10, 20, 50, 100, 200, 500)
  if (!return_period %in% valid_periods) {
    stop("return_period must be one of: ", paste(valid_periods, collapse = ", "),
         ". Got: ", return_period, call. = FALSE)
  }

  fname       <- paste0("jrc_flood_rp", return_period, "y.tif")
  target_file <- file.path(output_dir, fname)

  if (file.exists(target_file)) {
    message("JRC flood map already downloaded — skipping: ", target_file)
    return(invisible(target_file))
  }

  # Construct URL
  url <- paste0(
    "https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/FLOODS/",
    "GlobalMaps/floodMapGL_rp", return_period, "y/",
    "floodMapGL_rp", return_period, "y.tif"
  )

  # Verify URL is reachable before attempting download
  message("Checking JRC URL accessibility: ", url)
  response <- tryCatch(
    httr::HEAD(url, timeout(30)),
    error = function(e) NULL
  )

  if (is.null(response) || httr::status_code(response) >= 400) {
    stop(
      "JRC flood map URL not accessible: ", url, "\n",
      "  HTTP status: ", if (!is.null(response)) httr::status_code(response) else "unreachable", "\n",
      "  Alternative: Access via Google Earth Engine at https://developers.google.com/earth-engine/datasets/catalog/JRC_GHSL_P2023A_GHS_BUILT_H\n",
      "  Or download manually from: https://data.jrc.ec.europa.eu/dataset/jrc-floods-floodmapgl_rp100y-tif\n",
      call. = FALSE
    )
  }

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  message("Downloading JRC flood map (return period ", return_period, "y)...")
  message("Note: This file may be several hundred MB. Please wait.")

  httr::GET(
    url,
    httr::write_disk(target_file, overwrite = FALSE),
    httr::progress(),
    httr::timeout(3600)  # 1-hour timeout for large file
  )

  message("JRC flood map downloaded: ", target_file)
  invisible(target_file)
}

# Run if this script is the direct entry point (e.g. Rscript scripts/download_jrc_floods.R).
# sys.nframe() == 0L is FALSE when sourced by another script (e.g. download_all.R),
# preventing double-execution when the orchestrator sources and calls explicitly.
if (sys.nframe() == 0L) {
  download_jrc_floods()
}
