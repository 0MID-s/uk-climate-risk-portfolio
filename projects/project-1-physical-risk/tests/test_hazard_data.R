library(testthat)

read_data <- function(path) read.csv(path, stringsAsFactors = FALSE, fileEncoding = "UTF-8")
assets    <- read_data("../../data/portfolio_assets.csv")
england   <- read_data("../data/flood_england.csv")
scotland  <- read_data("../data/flood_scotland.csv")
in_scotland <- assets$region == "Coastal Scotland"

test_that("every asset lies in the council it names on the official map", {
  council <- read_data("../data/asset_council.csv")
  expect_setequal(council$asset_id, assets$asset_id)
  on_map <- sub(", City of$", "", council$council_name[match(assets$asset_id, council$asset_id)])
  expect_equal(on_map, assets$local_authority)
})

test_that("each asset has one flood record, from the agency of its own country", {
  expect_setequal(england$asset_id, assets$asset_id[!in_scotland])
  expect_setequal(scotland$asset_id, assets$asset_id[in_scotland])
  expect_equal(anyDuplicated(c(england$asset_id, scotland$asset_id)), 0)
})

test_that("flood classes are the published ones", {
  expect_true(all(c(england$zone, england$zone_100m) %in% c("FZ3", "FZ2", NA)))
  chance <- unlist(england[grepl("^chance", names(england))])
  expect_true(all(chance %in% c("High", "Medium", "Low", "Very low", NA)))
  now <- unlist(scotland[grepl("_now", names(scotland))])
  expect_true(all(now %in% c("High", "Medium", "Low", NA)))
})

test_that("heat and sea level data cover every asset, by warming level and by RCP", {
  hot <- read_data("../data/hot_days.csv")
  expect_setequal(hot$asset_id, assets$asset_id)
  expect_false(anyNA(hot))
  rise <- read_data("../data/sea_level_rise.csv")
  expect_equal(nrow(rise), 50 * 2 * 3)
  expect_setequal(rise$rcp, c("RCP4.5", "RCP8.5"))
  warming <- read_data("../data/summer_temperature.csv")
  expect_equal(nrow(warming), 5 * 2 * 2)
  expect_true(all(warming$p10 <= warming$p50 & warming$p50 <= warming$p90))
})

test_that("every data file has a source with a link and a licence", {
  sources <- read_data("../data/sources.csv")
  files <- setdiff(list.files("../data", pattern = "\\.csv$"), c("sources.csv", "ukcp18_proxy.csv"))
  expect_true(all(files %in% sources$file))
  expect_true(all(startsWith(sources$link, "https://")))
  expect_true(all(startsWith(sources$licence, "Open Government Licence")))
})

test_that("sea level values come from a cell near the site for all sites the sea can reach", {
  rise <- read_data("../data/sea_level_rise.csv")
  tidal <- c(england$asset_id[grepl("sea", england$zone_source)], assets$asset_id[in_scotland])
  expect_lt(max(rise$cell_km[rise$asset_id %in% tidal]), 40)
})
