# scripts/download_gadm.R
# Download GADM administrative boundary polygons via the geodata package.
# No authentication required. geodata caches downloads automatically.
#
# Usage:
#   source(here::here("scripts/download_gadm.R"))
#   Rscript scripts/download_gadm.R
#
# Output: data/raw/gadm/gadm_{country}_{level}.gpkg (converted from SpatVector)
#
# Default: Kenya at admin level 1 (counties).
# Change country/level arguments for other regions.
# GADM country codes: https://gadm.org/

library(here)
library(geodata)
library(terra)

download_gadm <- function(
  output_dir = here::here("data/raw/gadm"),
  country    = "KEN",    # ISO 3-letter country code
  level      = 1         # 0 = country, 1 = province, 2 = district
) {
  fname       <- paste0("gadm_", country, "_", level, ".gpkg")
  target_file <- file.path(output_dir, fname)

  if (file.exists(target_file)) {
    message("GADM already downloaded — skipping: ", target_file)
    return(invisible(target_file))
  }

  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

  message("Downloading GADM boundaries for ", country, " (level ", level, ")...")

  gadm_sv <- geodata::gadm(
    country = country,
    level   = level,
    path    = output_dir,   # geodata saves its own cache here
    version = "latest"
  )

  # Save as GeoPackage for use with sf in downstream projects
  terra::writeVector(gadm_sv, target_file, filetype = "GPKG", overwrite = FALSE)

  message("GADM downloaded and saved: ", target_file)
  invisible(target_file)
}

# Run if this script is the direct entry point (e.g. Rscript scripts/download_gadm.R).
# sys.nframe() == 0L is FALSE when sourced by another script (e.g. download_all.R),
# preventing double-execution when the orchestrator sources and calls explicitly.
if (sys.nframe() == 0L) {
  download_gadm()
}
