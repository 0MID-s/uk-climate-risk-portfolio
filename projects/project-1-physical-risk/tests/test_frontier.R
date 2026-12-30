library(testthat)

# Rebuild the results from the stored tables, then compare with the saved file
project <- normalizePath("..")
fresh <- new.env()
old <- setwd(project)
saved <- readRDS("data/portfolio_scored.rds")
capture.output(suppressMessages(source("data_prep.R", local = fresh)))
setwd(old)

scored    <- fresh$portfolio_scored
scenarios <- fresh$portfolio_scenarios
bands     <- fresh$bands

test_that("the saved results match the data in the repository", {
  expect_equal(as.data.frame(saved$portfolio_scored), as.data.frame(scored))
  expect_equal(as.data.frame(saved$portfolio_scenarios), as.data.frame(scenarios))
})

test_that("a band is Frontier only if all of it is above 1 in 75 a year", {
  expect_equal(fresh$BENCHMARK, 1 / 75)
  expect_true(all(bands$chance_from[bands$status == "Frontier"] >= 1 / 75))
  expect_true(all(bands$chance_to[bands$status == "Standard"] <= 1 / 75))
  between <- bands[bands$status == "Borderline", ]
  expect_true(all(between$chance_from < 1 / 75 & between$chance_to > 1 / 75))
  expect_equal(bands$band[bands$status == "Frontier"], c("High", "High"))
})

test_that("today and the 2050s use the same rule", {
  england <- scored[scored$nation == "England", ]
  rule <- bands[bands$nation == "England", ]
  expect_equal(england$insurability_status, rule$status[match(england$chance_now, rule$band)])
  expect_equal(england$insurability_2050s, rule$status[match(england$chance_2050s, rule$band)])
})

test_that("no future result is given where no map is published", {
  expect_equal(unique(scenarios$scenario), "RCP8.5")
  expect_equal(unique(scenarios$nation), "England")
  expect_equal(nrow(scenarios), 42)
  expect_true(all(is.na(scored$insurability_2050s[scored$nation == "Scotland"])))
})

test_that("'Not shown' in England means planning Flood Zone 1", {
  hidden <- scored$nation == "England" & scored$chance_now == "Not shown"
  expect_true(all(scored$flood_zone[hidden] == "Zone 1"))
})

test_that("the results carry no loss, premium or composite score", {
  expect_false(any(grepl("loss|premium|damage|composite", names(scored))))
})

test_that("headline results", {
  count_of <- function(d, column, value) {
    c(sum(d[[column]] == value), sum(d$asset_value_gbp[d[[column]] == value]) / 1e6)
  }
  expect_equal(count_of(scored, "insurability_status", "Frontier"), c(2, 162))
  expect_equal(count_of(scored, "insurability_status", "Borderline"), c(3, 280))
  expect_equal(count_of(scenarios, "insurability_projected", "Frontier"), c(10, 644))
  england <- scored[scored$nation == "England", ]
  expect_equal(count_of(england, "flood_zone", "Zone 3")[1], 20)
  expect_equal(count_of(england, "chance_now", "Not shown"), c(19, 1505))
})
