# scripts/download_era5.R
# Download ERA5-Land reanalysis data from the Copernicus Climate Data Store.
# Authentication: CDS personal access token via CDSAPI_KEY environment variable.
# Register and obtain token at: https://cds.climate.copernicus.eu/how-to-api
#
# Usage:
#   source(here::here("scripts/download_era5.R"))      # via download_all.R
#   Rscript scripts/download_era5.R                    # standalone
#
# Output: data/raw/era5/era5_land_{year}_{month}.nc

library(here)
library(ecmwfr)

# --- Credential guard ---
check_era5_credentials <- function() {
  key <- Sys.getenv("CDSAPI_KEY")
  if (nchar(trimws(key)) == 0) {
    stop(
      "ERA5 download failed: CDS API key not found.\n",
      "  1. Register at https://cds.climate.copernicus.eu/\n",
      "  2. Copy your personal access token from 'How to use the API'\n",
      "  3. Add to .Renviron: CDSAPI_KEY=your-token-here\n",
      "  4. Restart R and retry.\n",
      "  See README.md for full setup instructions.\n",
      call. = FALSE
    )
  }
  invisible(key)
}

# --- Download function ---
download_era5 <- function(
  output_dir = here::here("data/raw/era5"),
  year       = 2020,
  month      = "01",
  variables  = c("2m_temperature", "total_precipitation")
) {
  fname       <- paste0("era5_land_", year, "_", month, ".nc")
  target_file <- file.path(output_dir, fname)

  if (file.exists(target_file)) {
    message("ERA5 already downloaded — skipping: ", target_file)
    return(invisible(target_file))
  }

  # Fail-fast credential check before any I/O
  key <- check_era5_credentials()
  wf_set_key(key = key)

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  request <- list(
    dataset_short_name = "reanalysis-era5-land",
    product_type       = "reanalysis",
    variable           = variables,
    year               = as.character(year),
    month              = sprintf("%02d", as.integer(month)),
    day                = sprintf("%02d", 1:31),
    time               = "12:00",
    format             = "netcdf",
    target             = fname
  )

  message("Requesting ERA5 data for ", year, "-", month, " (this may take several minutes)...")
  wf_request(
    request = request,
    path    = output_dir,
    verbose = TRUE
  )

  message("ERA5 downloaded: ", target_file)
  invisible(target_file)
}

# Run if this script is the direct entry point (e.g. Rscript scripts/download_era5.R).
# sys.nframe() == 0L is FALSE when sourced by another script (e.g. download_all.R),
# preventing double-execution when the orchestrator sources and calls explicitly.
if (sys.nframe() == 0L) {
  download_era5()
}
