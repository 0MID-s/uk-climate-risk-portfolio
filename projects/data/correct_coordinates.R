# =============================================================================
# correct_coordinates.R
# How the positions of 12 assets were corrected (run once, 30 December 2026)
# =============================================================================
# The 50 assets are synthetic, but each one names a council. A check against the
# official boundaries showed that 11 positions were in the sea, a harbour or a
# tidal river, and a check against the water areas on the Ordnance Survey map
# showed that a gas storage site stood in a drainage ditch. This script applies
# one rule to those 12 and changes no others.
#
# Rule, fixed before any flood, heat or sea level value was looked up:
#   1. Three Immingham longitudes had the wrong sign (+0.18 for -0.18). Flip it.
#   2. If the position is still not on land in the named council, move it to the
#      nearest point at least 100 m inside the council's land boundary, ignoring
#      islands smaller than 1 km2.
#   3. If it is in a mapped inland water area, move it to the nearest point 20 m
#      from the water. ASSET_011 is a road bridge over Tilbury Docks and stays.
#
# Boundaries: Local Authority Districts (December 2026) Boundaries UK BFC, clipped
# to the coastline (mean high water). Source: Office for National Statistics
# licensed under the Open Government Licence v.3.0. Contains OS data
# (c) Crown copyright and database right 2026.
# Water areas: OS OpenMap - Local, version 2026-10, tile ST, Open Government
# Licence v.3.0. Contains OS data (c) Crown copyright and database right 2026.
#
# Run from projects/data:  Rscript correct_coordinates.R
# Output: coordinate_corrections.csv, and new lat/lon in portfolio_assets.csv
# =============================================================================

suppressPackageStartupMessages({
  library(sf)
  library(dplyr)
  library(readr)
  library(httr)
})

INLAND_M       <- 100   # distance from the mean high water line
MIN_ISLAND_KM2 <- 1     # smaller pieces of land are ignored
OFF_WATER_M    <- 20    # distance from an inland water area
LAD_URL <- paste0("https://services1.arcgis.com/ESMARspQHYMw9BZ9/arcgis/rest/services/",
                  "LAD_DEC_2026_UK_BFC/FeatureServer/0/query")

# Positions as they were before the correction
old <- tribble(
  ~asset_id,   ~council,                    ~lat_old, ~lon_old, ~wrong_sign,
  "ASSET_003", "Thurrock",                   51.4789,   0.2347, FALSE,
  "ASSET_006", "Medway",                     51.3889,   0.5124, FALSE,
  "ASSET_009", "Thurrock",                   51.4723,   0.3012, FALSE,
  "ASSET_014", "Medway",                     51.4012,   0.6234, FALSE,
  "ASSET_015", "North East Lincolnshire",    53.6289,   0.1824, TRUE,
  "ASSET_016", "North East Lincolnshire",    53.6312,   0.1756, TRUE,
  "ASSET_020", "East Riding of Yorkshire",   53.6834,  -0.2134, FALSE,
  "ASSET_025", "East Riding of Yorkshire",   53.7234,  -0.2478, FALSE,
  "ASSET_026", "North East Lincolnshire",    53.6123,   0.1534, TRUE,
  "ASSET_028", "Somerset",                   51.2378,  -3.0089, FALSE,
  "ASSET_040", "Aberdeen City",              57.1423,  -2.0834, FALSE
)

council_land <- function(name) {
  resp <- GET(LAD_URL, query = list(where = sprintf("LAD26NM='%s'", name),
                                    outFields = "LAD26NM", outSR = 27700, f = "geojson"))
  stop_for_status(resp)
  land <- read_sf(content(resp, "text", encoding = "UTF-8")) %>%
    st_make_valid() %>% st_geometry() %>% st_cast("POLYGON", warn = FALSE)
  st_crs(land) <- 27700
  st_union(land[as.numeric(st_area(land)) > MIN_ISLAND_KM2 * 1e6])
}
to_bng <- function(lon, lat) st_transform(st_sfc(st_point(c(lon, lat)), crs = 4326), 27700)

land <- lapply(setNames(nm = unique(old$council)), council_land)

corrections <- lapply(seq_len(nrow(old)), function(i) {
  r     <- old[i, ]
  lon   <- if (r$wrong_sign) -r$lon_old else r$lon_old
  start <- to_bng(lon, r$lat_old)
  inside <- st_intersects(start, land[[r$council]], sparse = FALSE)[1, 1]
  end   <- if (inside) start else
    st_cast(st_nearest_points(start, st_buffer(land[[r$council]], -INLAND_M)), "POINT")[2]
  ll    <- round(st_coordinates(st_transform(end, 4326)), 4)
  tibble(
    asset_id = r$asset_id, council = r$council,
    lat_old = r$lat_old, lon_old = r$lon_old, lat_new = ll[2], lon_new = ll[1],
    moved_m = round(as.numeric(st_distance(to_bng(r$lon_old, r$lat_old), to_bng(ll[1], ll[2])))),
    reason = paste0(
      if (r$wrong_sign) "Longitude had the wrong sign" else "Position was in tidal water",
      if (r$wrong_sign && !inside) "; with the right sign it was still in tidal water" else "",
      if (!inside) sprintf("; moved to the nearest point %d m inside the council's land boundary", INLAND_M) else "")
  )
}) %>% bind_rows()

# Step 3: ASSET_035. Set OS_TILE_ST to use a copy of the tile that is already here
os_zip <- Sys.getenv("OS_TILE_ST", unset = file.path(tempdir(), "os_openmap_local_st.zip"))
if (!file.exists(os_zip)) {
  download.file(paste0("https://api.os.uk/downloads/v1/products/OpenMapLocal/downloads",
                       "?area=ST&format=ESRI%C2%AE+Shapefile&redirect"), os_zip, mode = "wb")
}
layer <- grep("ST_SurfaceWater_Area\\.", unzip(os_zip, list = TRUE)$Name, value = TRUE)
unzip(os_zip, files = layer, exdir = tempdir(), junkpaths = TRUE)
water <- st_geometry(read_sf(file.path(tempdir(), "ST_SurfaceWater_Area.shp")))
st_crs(water) <- 27700
start  <- to_bng(-2.9756, 51.1178)
near   <- st_union(st_buffer(water[st_is_within_distance(water, start, 500, sparse = FALSE)[, 1]],
                             OFF_WATER_M))
end    <- st_cast(st_nearest_points(start, st_boundary(near)), "POINT")[2]
ll     <- round(st_coordinates(st_transform(end, 4326)), 4)
corrections <- bind_rows(corrections, tibble(
  asset_id = "ASSET_035", council = "Somerset",
  lat_old = 51.1178, lon_old = -2.9756, lat_new = ll[2], lon_new = ll[1],
  moved_m = round(as.numeric(st_distance(start, to_bng(ll[1], ll[2])))),
  reason = sprintf("Position was in a drainage ditch; moved to the nearest point %d m from the water",
                   OFF_WATER_M)
)) %>% arrange(asset_id)

write_csv(corrections, "coordinate_corrections.csv")

# Text columns throughout, so that no other value in the register changes format
register <- read_csv("portfolio_assets.csv", col_types = cols(.default = col_character()))
hit <- match(corrections$asset_id, register$asset_id)
register$lat[hit] <- sprintf("%.4f", corrections$lat_new)
register$lon[hit] <- sprintf("%.4f", corrections$lon_new)

# These districts no longer exist; the December 2026 boundaries show Somerset
register$local_authority[register$local_authority %in%
  c("Sedgemoor", "Mendip", "Somerset West and Taunton")] <- "Somerset"

write_csv(register, "portfolio_assets.csv")
print(corrections, n = Inf, width = Inf)
