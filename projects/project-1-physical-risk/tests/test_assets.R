library(testthat)

text_csv <- function(path) read.csv(path, colClasses = "character", fileEncoding = "UTF-8")
assets      <- text_csv("../../data/portfolio_assets.csv")
corrections <- text_csv("../../data/coordinate_corrections.csv")

test_that("the register holds 50 assets worth GBP 5bn", {
  expect_equal(nrow(assets), 50)
  expect_equal(anyDuplicated(assets$asset_id), 0)
  expect_equal(sum(as.numeric(assets$asset_value_gbp)), 5e9)
  expect_equal(as.numeric(assets$portfolio_weight), as.numeric(assets$asset_value_gbp) / 5e9)
})

test_that("the register uses the corrected positions, not the old ones", {
  hit <- match(corrections$asset_id, assets$asset_id)
  expect_false(anyNA(hit))
  expect_equal(as.numeric(assets$lat[hit]), as.numeric(corrections$lat_new))
  expect_equal(as.numeric(assets$lon[hit]), as.numeric(corrections$lon_new))
  still_old <- corrections$lat_old == assets$lat[hit] & corrections$lon_old == assets$lon[hit]
  expect_false(any(still_old))
})

test_that("councils that no longer exist are not named", {
  expect_false(any(assets$local_authority %in%
                     c("Sedgemoor", "Mendip", "Somerset West and Taunton", "South Somerset")))
})
