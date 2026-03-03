# shared/tests/run_tests.R
# Run all shared utility smoke tests.
# Usage: Rscript shared/tests/run_tests.R   (from repo root)

library(testthat)
library(here)

results <- testthat::test_dir(here::here("shared/tests"), reporter = "progress")
# testthat::test_dir returns invisibly; will stop on failure in non-interactive mode
