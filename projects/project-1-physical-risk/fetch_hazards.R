# =============================================================================
# fetch_hazards.R
# Project 1: Physical Risk & the Insurability Frontier
# =============================================================================
# Looks up the published flood, heat and sea level data at the position of each
# asset and stores the answers as small CSV files in data/. The rest of the
# project reads those files and needs no network.
#
# Run it only to refresh the data (about an hour, because the services are slow):
#   cd projects/project-1-physical-risk
#   Rscript fetch_hazards.R
#
# Set HAZARD_RAW_DIR to a folder to keep the raw answers of the services.
# Publisher, version, link and licence of every dataset: data/sources.csv
#
# Written to data/:
#   asset_council.csv        council at each position (ONS)
#   flood_england.csv        planning flood zone and yearly chance (Environment Agency)
#   flood_scotland.csv       river and coastal flood likelihood (SEPA)
#   hot_days.csv             days above 30 C per year (Met Office, UKCP18)
#   sea_level_rise.csv       mean sea level by RCP (Met Office, UKCP18)
#   summer_temperature.csv   regional summer warming by RCP (Met Office, UKCP18)
#   land_outline.geojson     simplified outline of Great Britain for the map (ONS)
# =============================================================================

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(readr)
  library(sf)
  library(httr)
  library(jsonlite)
  library(readxl)
})

RADIUS_M <- 100   # how far around each position the flood maps are also read

EA_BASE  <- "https://environment.data.gov.uk/spatialdata"
SEPA_URL <- "https://map.sepa.org.uk/server/rest/services/Open/Flood_Maps/MapServer"
ONS_URL  <- paste0("https://services1.arcgis.com/ESMARspQHYMw9BZ9/arcgis/rest/services/",
                   "LAD_DEC_2026_UK_BFC/FeatureServer/0/query")
MET_BASE <- "https://services.arcgis.com/Lq3V5RFuTBC9I7kv/arcgis/rest/services"
KEY_RESULTS_URL <- paste0("https://www.metoffice.gov.uk/api/assets/file/",
                          "ukcp18-key-results-2022xlsx?prefix=assets")

RAW_DIR <- Sys.getenv("HAZARD_RAW_DIR", unset = file.path(tempdir(), "hazard_raw"))
dir.create(RAW_DIR, recursive = TRUE, showWarnings = FALSE)

# -----------------------------------------------------------------------------
# Helpers
# -----------------------------------------------------------------------------

# One request, saved under its own name. A saved answer is not asked for again.
# The services limit the request rate, so wait before each call and after errors.
fetch <- function(url, query, name, type = "json", pause = 0.3) {
  path <- file.path(RAW_DIR, name)
  attempt <- 0
  while (!file.exists(path)) {
    attempt <- attempt + 1
    if (attempt > 6) stop("No usable answer for ", name)
    Sys.sleep(pause)
    answer <- tryCatch(
      GET(url, query = query, user_agent("Mozilla/5.0 (compatible; data-check)"), timeout(120)),
      error = function(e) NULL)
    usable <- !is.null(answer) && status_code(answer) == 200 && grepl(type, http_type(answer))
    if (usable && type == "json") {
      usable <- !grepl('^\\s*\\{"error"', content(answer, "text", encoding = "UTF-8"))
    }
    if (usable) {
      writeBin(content(answer, "raw"), path)
    } else {
      Sys.sleep(20 * attempt)
    }
  }
  path
}

# Polygons that a web map service holds within RADIUS_M of a point
polygons_near <- function(service, layer, asset, name) {
  half <- RADIUS_M + 0.5
  px   <- 2 * RADIUS_M + 1
  path <- fetch(
    paste0(EA_BASE, "/", service, "/wms"),
    list(SERVICE = "WMS", VERSION = "1.3.0", REQUEST = "GetFeatureInfo",
         LAYERS = layer, QUERY_LAYERS = layer, STYLES = "", CRS = "EPSG:27700",
         BBOX = paste(asset$e - half, asset$n - half, asset$e + half, asset$n + half, sep = ","),
         WIDTH = px, HEIGHT = px, I = RADIUS_M, J = RADIUS_M,
         INFO_FORMAT = "application/json", FEATURE_COUNT = 200, BUFFER = RADIUS_M),
    paste0(name, "_", asset$asset_id, ".json"), pause = 2)
  if (length(fromJSON(path, simplifyVector = FALSE)$features) == 0) return(NULL)
  polygons <- suppressWarnings(read_sf(path))
  suppressWarnings(st_crs(polygons) <- 27700)
  polygons$metres <- as.numeric(st_distance(polygons, st_sfc(st_point(c(asset$e, asset$n)), crs = 27700)))
  polygons
}

# Highest class at the point itself (within = 0) or within some metres of it
highest <- function(polygons, field, ranking, within = 0) {
  if (is.null(polygons)) return(NA_character_)
  found <- polygons[[field]][polygons$metres <= within]
  unknown <- setdiff(found, ranking)
  if (length(unknown) > 0) stop("Unknown class: ", paste(unknown, collapse = ", "))
  if (length(found) == 0) NA_character_ else ranking[min(match(found, ranking))]
}

for_each_asset <- function(assets, f) {
  bind_rows(lapply(seq_len(nrow(assets)), function(i) f(assets[i, ])))
}

# -----------------------------------------------------------------------------
# Asset positions
# -----------------------------------------------------------------------------
assets <- read_csv("../data/portfolio_assets.csv", show_col_types = FALSE)
grid   <- st_coordinates(st_transform(st_as_sf(assets, coords = c("lon", "lat"), crs = 4326), 27700))
assets <- assets %>%
  transmute(asset_id, lat, lon, e = round(grid[, 1], 1), n = round(grid[, 2], 1),
            nation = if_else(region == "Coastal Scotland", "Scotland", "England"))

# -----------------------------------------------------------------------------
# Council at each position
# -----------------------------------------------------------------------------
council <- for_each_asset(assets, function(a) {
  path <- fetch(ONS_URL, list(f = "json", geometry = paste0(a$lon, ",", a$lat),
                              geometryType = "esriGeometryPoint", inSR = 4326,
                              spatialRel = "esriSpatialRelIntersects",
                              outFields = "LAD26CD,LAD26NM", returnGeometry = "false"),
                paste0("council_", a$asset_id, ".json"))
  found <- fromJSON(path)$features$attributes
  tibble(asset_id = a$asset_id,
         council_code = if (is.null(found)) NA_character_ else found$LAD26CD[1],
         council_name = if (is.null(found)) NA_character_ else found$LAD26NM[1])
})
write_csv(council, "data/asset_council.csv")

# -----------------------------------------------------------------------------
# England: planning flood zone (without defences) and yearly chance (with them)
# -----------------------------------------------------------------------------
zones  <- c("FZ3", "FZ2")
bands  <- c("High", "Medium", "Low", "Very low")

flood_england <- for_each_asset(filter(assets, nation == "England"), function(a) {
  zone_map  <- polygons_near("flood-map-for-planning-flood-zones",
                             "Flood_Zones_2_3_Rivers_and_Sea", a, "zone")
  now_map   <- polygons_near("nafra2-risk-of-flooding-from-rivers-and-sea",
                             "rofrs_4band", a, "chance_now")
  later_map <- polygons_near("nafra2-risk-of-flooding-from-rivers-and-sea-climate-change",
                             "rofrs_cc01_4band", a, "chance_2050s")
  here <- if (is.null(zone_map)) NULL else zone_map$flood_source[zone_map$metres == 0]
  tibble(
    asset_id          = a$asset_id,
    zone              = highest(zone_map, "flood_zone", zones),
    zone_source       = if (length(here) == 0) NA_character_ else paste(sort(unique(here)), collapse = "; "),
    chance_now        = highest(now_map, "risk_band", bands),
    chance_2050s      = highest(later_map, "risk_band", bands),
    zone_100m         = highest(zone_map, "flood_zone", zones, RADIUS_M),
    chance_now_100m   = highest(now_map, "risk_band", bands, RADIUS_M),
    chance_2050s_100m = highest(later_map, "risk_band", bands, RADIUS_M)
  )
})
write_csv(flood_england, "data/flood_england.csv")

# -----------------------------------------------------------------------------
# Scotland: likelihood of river and coastal flooding
# -----------------------------------------------------------------------------
sepa_layers <- tribble(
  ~id, ~source, ~band,
  0,   "river", "High",
  1,   "river", "Medium",
  2,   "river", "Low",
  6,   "coast", "High",
  7,   "coast", "Medium",
  8,   "coast", "Low",
  9,   "river", "Medium, 2080s",
  10,  "coast", "Medium, 2080s"
)

sepa_hit <- function(a, layer, within) {
  path <- fetch(paste0(SEPA_URL, "/", layer, "/query"),
                list(f = "json", geometry = paste0(a$e, ",", a$n),
                     geometryType = "esriGeometryPoint", inSR = 27700,
                     spatialRel = "esriSpatialRelIntersects",
                     distance = within, units = "esriSRUnit_Meter", returnCountOnly = "true"),
                sprintf("sepa_%02d_%sm_%s.json", layer, within, a$asset_id))
  fromJSON(path)$count > 0
}

flood_scotland <- for_each_asset(filter(assets, nation == "Scotland"), function(a) {
  hits <- sepa_layers %>%
    rowwise() %>%
    mutate(point = sepa_hit(a, id, 0), near = sepa_hit(a, id, RADIUS_M)) %>%
    ungroup()
  top <- function(which_source, column) {
    found <- hits$band[hits$source == which_source & hits[[column]] & hits$band %in% bands]
    if (length(found) == 0) NA_character_ else bands[min(match(found, bands))]
  }
  future <- function(which_source) {
    hits$point[hits$source == which_source & hits$band == "Medium, 2080s"]
  }
  tibble(
    asset_id = a$asset_id,
    river_now = top("river", "point"), coast_now = top("coast", "point"),
    river_now_100m = top("river", "near"), coast_now_100m = top("coast", "near"),
    river_medium_2080s = future("river"), coast_medium_2080s = future("coast")
  )
})
write_csv(flood_scotland, "data/flood_scotland.csv")

# -----------------------------------------------------------------------------
# Heat: days above 30 C per year, 12 km grid, by level of global warming
# -----------------------------------------------------------------------------
hot_days <- for_each_asset(assets, function(a) {
  path <- fetch(paste0(MET_BASE, "/Annual_Count_of_Hot_Days___Projections__12km_grid_/FeatureServer/310/query"),
                list(f = "json", geometry = paste0(a$lon, ",", a$lat),
                     geometryType = "esriGeometryPoint", inSR = 4326,
                     spatialRel = "esriSpatialRelIntersects", outFields = "*",
                     returnGeometry = "false"),
                paste0("hot_days_", a$asset_id, ".json"))
  cell <- fromJSON(path)$features$attributes
  if (is.null(cell)) return(tibble(asset_id = a$asset_id))
  cell[1, ] %>%
    transmute(asset_id = a$asset_id, cell_lat = round(Latitude, 4), cell_lon = round(Longitude, 4),
              days_1981_2000 = HSD_baseline_81_00_median, days_2001_2020 = HSD_baseline_01_20_median,
              across(matches("^HSD_(20|25)_(lower|median|upper)$"),
                     .names = "{sub('HSD_20', 'days_2_0c', sub('HSD_25', 'days_2_5c', .col))}")) %>%
    mutate(across(starts_with("days"), ~ round(.x, 2)))
})
write_csv(hot_days, "data/hot_days.csv")

# -----------------------------------------------------------------------------
# Sea: rise in mean sea level by RCP, at the nearest coastal cell
# -----------------------------------------------------------------------------
as_points <- function(d) st_transform(st_as_sf(d, coords = c("lon", "lat"), crs = 4326, remove = FALSE), 27700)
here <- as_points(assets)

pages <- list()
repeat {
  page <- length(pages)
  path <- fetch(paste0(MET_BASE, "/Sea_Level_2010_2100/FeatureServer/1/query"),
                list(f = "json", outFields = "*", returnGeometry = "false",
                     where = paste0("rcp_percentile IN ('rcp45_5','rcp45_50','rcp45_95',",
                                    "'rcp85_5','rcp85_50','rcp85_95')"),
                     orderByFields = "OBJECTID", resultOffset = 2000 * page, resultRecordCount = 2000),
                paste0("sea_level_page_", page, ".json"))
  answer <- fromJSON(path)
  pages[[page + 1]] <- answer$features$attributes
  if (!isTRUE(answer$exceededTransferLimit)) break
}
rise <- bind_rows(pages) %>%
  transmute(cell_lat = Y, cell_lon = X, rcp_percentile,
            cm_2010 = seaLevelAnom_2010, cm_2020 = seaLevelAnom_2020,
            cm_2030 = seaLevelAnom_2030, cm_2050 = seaLevelAnom_2050) %>%
  separate(rcp_percentile, c("rcp", "percentile"), sep = "_", convert = TRUE) %>%
  mutate(rcp = recode(rcp, rcp45 = "RCP4.5", rcp85 = "RCP8.5"))

cells <- as_points(distinct(rise, lat = cell_lat, lon = cell_lon))
near  <- st_nearest_feature(here, cells)
sea_level_rise <- tibble(asset_id = assets$asset_id, cell_lat = cells$lat[near], cell_lon = cells$lon[near],
                         cell_km = round(as.numeric(st_distance(here, cells[near, ], by_element = TRUE)) / 1000, 1)) %>%
  left_join(rise, by = c("cell_lat", "cell_lon"), relationship = "many-to-many") %>%
  arrange(asset_id, rcp, percentile) %>%
  mutate(across(starts_with("cm_"), ~ round(.x, 1)), across(c(cell_lat, cell_lon), ~ round(.x, 4)))
write_csv(sea_level_rise, "data/sea_level_rise.csv")

# -----------------------------------------------------------------------------
# Regional summer warming by RCP: UKCP18 key results, probabilistic projections
# -----------------------------------------------------------------------------
areas <- tribble(
  ~region,            ~ukcp18_area,         ~area_type,
  "Thames Estuary",   "Thames",             "River basin",
  "Humber",           "Humber",             "River basin",
  "Somerset Levels",  "South West England", "Administrative region",
  "Coastal Scotland", "Scotland",           "Country",
  "Other England",    "England",            "Country"
)

workbook <- fetch(KEY_RESULTS_URL, NULL, "ukcp18-key-results-2022.xlsx", type = "spreadsheet")
sheet    <- suppressMessages(read_excel(workbook, sheet = "Probabilistic Projections v2022",
                                        col_names = FALSE, col_types = "text"))
names(sheet) <- c("area_type", "ukcp18_area", "variable", "period", "scenario",
                  "p05", "p10", "p50", "p90", "p95")
summer_temperature <- areas %>%
  left_join(sheet, by = c("ukcp18_area", "area_type")) %>%
  filter(grepl("^mean summer temperature", variable), period %in% c("2020-2039", "2040-2059"),
         scenario %in% c("RCP4.5", "RCP8.5")) %>%
  mutate(across(p05:p95, ~ round(as.numeric(.x), 1)), variable = NULL)
stopifnot(nrow(summer_temperature) == nrow(areas) * 4)
write_csv(summer_temperature, "data/summer_temperature.csv")

# -----------------------------------------------------------------------------
# Land outline for the map, so that the report needs no map server
# -----------------------------------------------------------------------------
outline <- fetch(paste0("https://services1.arcgis.com/ESMARspQHYMw9BZ9/arcgis/rest/services/",
                        "Countries_December_2025_Boundaries_UK_BUC/FeatureServer/0/query"),
                 list(f = "geojson", where = "CTRY25NM IN ('England','Scotland','Wales')",
                      outFields = "CTRY25NM", outSR = 27700), "land_outline.json")
land <- read_sf(outline) %>% st_make_valid()
suppressWarnings(st_crs(land) <- 27700)
land <- land %>%
  transmute(country = CTRY25NM) %>%
  st_cast("MULTIPOLYGON") %>%
  st_cast("POLYGON", warn = FALSE) %>%           # one row per piece of land
  filter(as.numeric(st_area(geometry)) > 2e6) %>% # islets below 2 km2 are left out
  st_simplify(preserveTopology = TRUE, dTolerance = 300) %>%
  st_transform(4326)
stopifnot(all(st_geometry_type(land) == "POLYGON"), all(st_is_valid(land)))
unlink("data/land_outline.geojson")
write_sf(land, "data/land_outline.geojson")

cat("Hazard data written to data/ on", format(Sys.Date(), "%d %B %Y"), "\n")
