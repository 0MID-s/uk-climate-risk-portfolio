# projects/03-parametric-insurance/R/04_monte_carlo.R
# Monte Carlo simulation: 10,000 iterations of annual payout distribution.
# Produces: monte_carlo_results.rds with AEP curve and pricing indication.

library(here)
library(dplyr)
library(tibble)

source(here::here("shared/R/utils.R"))

backtest_results <- readRDS(here::here("projects/03-parametric-insurance/data/backtest_results.rds"))
trigger_spec     <- backtest_results$trigger_spec
annual_payouts   <- backtest_results$annual_payouts

# --- Monte Carlo approach ---
# Method: Bootstrap resampling of historical annual payouts.
# Each iteration: sample N annual payouts with replacement (empirical bootstrap).
# This preserves the actual historical payout distribution (including zeros in non-trigger years)
# without assuming a parametric distribution — appropriate for a short 43-year record.

N_SIMS  <- 10000L
N_YEARS <- nrow(annual_payouts)
set.seed(2024)

# Bootstrap: 10,000 simulated "years" drawn from historical annual payout distribution
sim_binary <- replicate(N_SIMS, {
  sample(annual_payouts$payout_binary, size = N_YEARS, replace = TRUE)
})  # Matrix: N_YEARS x N_SIMS

sim_linear <- replicate(N_SIMS, {
  sample(annual_payouts$payout_linear, size = N_YEARS, replace = TRUE)
})

# Annual mean payout per simulation
mean_annual_binary <- colMeans(sim_binary)   # Length N_SIMS
mean_annual_linear <- colMeans(sim_linear)

# --- Loss Exceedance Probability (AEP) curve ---
# AEP: probability that annual payout EXCEEDS a given level
# Compute empirically from the N_SIMS simulated annual means

aep_probs    <- seq(0.01, 0.99, by = 0.01)
aep_binary   <- quantile(mean_annual_binary, probs = 1 - aep_probs)
aep_linear   <- quantile(mean_annual_linear, probs = 1 - aep_probs)

aep_curve <- tibble::tibble(
  exceedance_prob = aep_probs,
  return_period_yrs = 1 / aep_probs,
  payout_binary_usd = as.numeric(aep_binary),
  payout_linear_usd = as.numeric(aep_linear)
)

# --- Pricing indication ---
# Pure premium = expected annual payout (mean of simulated means)
# With loading: add risk load (25% margin) and expense load (10%)
# These are illustrative loads — realistic for a simple parametric trigger

RISK_LOAD_PCT    <- 0.25
EXPENSE_LOAD_PCT <- 0.10
TOTAL_LOAD_PCT   <- RISK_LOAD_PCT + EXPENSE_LOAD_PCT  # 35%

pricing <- tibble::tibble(
  structure            = c("Binary", "Linear"),
  pure_premium_usd     = c(mean(mean_annual_binary), mean(mean_annual_linear)),
  risk_load_usd        = c(mean(mean_annual_binary), mean(mean_annual_linear)) * RISK_LOAD_PCT,
  expense_load_usd     = c(mean(mean_annual_binary), mean(mean_annual_linear)) * EXPENSE_LOAD_PCT,
  gross_premium_usd    = c(mean(mean_annual_binary), mean(mean_annual_linear)) * (1 + TOTAL_LOAD_PCT),
  premium_as_pct_tiv   = c(
    mean(mean_annual_binary) * (1 + TOTAL_LOAD_PCT) / trigger_spec$binary_payout_usd * 100,
    mean(mean_annual_linear) * (1 + TOTAL_LOAD_PCT) / trigger_spec$linear_max_payout_usd * 100
  ),
  var_95_usd           = c(quantile(mean_annual_binary, 0.95),
                            quantile(mean_annual_linear, 0.95)),
  var_99_usd           = c(quantile(mean_annual_binary, 0.99),
                            quantile(mean_annual_linear, 0.99))
)

message("MONTE CARLO PRICING INDICATION (10,000 iterations):")
message("  Binary: Pure premium $", format(round(pricing$pure_premium_usd[1]/1e3), big.mark=","), "K | ",
        "Gross premium $", format(round(pricing$gross_premium_usd[1]/1e3), big.mark=","), "K | ",
        "Rate on line: ", round(pricing$premium_as_pct_tiv[1], 2), "%")
message("  Linear: Pure premium $", format(round(pricing$pure_premium_usd[2]/1e3), big.mark=","), "K | ",
        "Gross premium $", format(round(pricing$gross_premium_usd[2]/1e3), big.mark=","), "K | ",
        "Rate on line: ", round(pricing$premium_as_pct_tiv[2], 2), "%")

monte_carlo_results <- list(
  n_sims             = N_SIMS,
  mean_annual_binary = mean_annual_binary,
  mean_annual_linear = mean_annual_linear,
  aep_curve          = aep_curve,
  pricing            = pricing,
  methodology        = "Bootstrap resampling of 43-year historical annual payout distribution (10,000 iterations). Pure premium = mean simulated annual payout. Risk load 25%, expense load 10%."
)

stopifnot(
  "N_SIMS must be 10000"     = length(mean_annual_binary) == N_SIMS,
  "aep_curve must have 99 rows" = nrow(aep_curve) == 99,
  "pricing must have 2 rows" = nrow(pricing) == 2,
  "pure_premium must be > 0" = all(pricing$pure_premium_usd > 0)
)

saveRDS(monte_carlo_results, here::here("projects/03-parametric-insurance/data/monte_carlo_results.rds"))
message("Saved: projects/03-parametric-insurance/data/monte_carlo_results.rds")
