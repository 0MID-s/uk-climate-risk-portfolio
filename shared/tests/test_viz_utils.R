library(testthat)
library(here)
source(here::here("shared/R/viz_utils.R"))
library(ggplot2)

test_that("PORTFOLIO_COLOURS exists and has all required colour names", {
  expect_true(exists("PORTFOLIO_COLOURS"))
  required <- c("navy", "slate", "steel", "light", "accent", "background", "text")
  expect_named(PORTFOLIO_COLOURS, required, ignore.order = TRUE)
})

test_that("PORTFOLIO_COLOURS navy value matches specification", {
  expect_equal(PORTFOLIO_COLOURS$navy, "#1B2A4A")
})

test_that("RISK_PALETTE exists with four named risk tiers", {
  expect_true(exists("RISK_PALETTE"))
  expect_named(RISK_PALETTE, c("low", "medium", "high", "critical"), ignore.order = TRUE)
})

test_that("theme_portfolio returns a ggplot2 theme object", {
  theme_obj <- theme_portfolio()
  expect_s3_class(theme_obj, "theme")
})

test_that("theme_portfolio can be added to a ggplot without error", {
  p <- ggplot(data.frame(x = 1:3, y = 1:3), aes(x, y)) +
    geom_point() +
    theme_portfolio()
  expect_s3_class(p, "ggplot")
  expect_no_error(ggplot2::ggplot_build(p))
})
