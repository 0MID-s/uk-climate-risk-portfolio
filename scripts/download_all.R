# scripts/download_all.R
# Master orchestrator: download all climate datasets in sequence.
# Run this script to populate data/raw/ for the entire portfolio.
#
# Usage:
#   Rscript scripts/download_all.R         # downloads all datasets
#
# Individual scripts can also be run independently:
#   Rscript scripts/download_era5.R
#   Rscript scripts/download_chirps.R
#   Rscript scripts/download_jrc_floods.R
#   Rscript scripts/download_gadm.R
#
# Prerequisites:
#   - Set CDSAPI_KEY in .Renviron for ERA5 (see .Renviron.example)
#   - All other datasets require no credentials
#
# Note: Downloads are idempotent — re-running skips already-downloaded files.

library(here)

message("=== Climate Risk Portfolio: Data Download ===")
message("Starting at: ", format(Sys.time()))
message("")

message("--- 1/4: ERA5 Land Reanalysis ---")
source(here::here("scripts/download_era5.R"))
download_era5()

message("--- 2/4: CHIRPS Rainfall ---")
source(here::here("scripts/download_chirps.R"))
download_chirps()

message("--- 3/4: JRC Flood Hazard Maps ---")
source(here::here("scripts/download_jrc_floods.R"))
download_jrc_floods()

message("--- 4/4: GADM Administrative Boundaries ---")
source(here::here("scripts/download_gadm.R"))
download_gadm()

message("")
message("=== Download complete: ", format(Sys.time()), " ===")
message("Data saved to: ", here::here("data/raw/"))
