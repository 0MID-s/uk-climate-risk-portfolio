# Runs the checks for project 1. They need no network.
# Usage, from projects/project-1-physical-risk:  Rscript tests/run_tests.R

library(testthat)

tests <- if (dir.exists("tests")) "tests" else "."
test_dir(tests, reporter = "summary", stop_on_failure = TRUE)
