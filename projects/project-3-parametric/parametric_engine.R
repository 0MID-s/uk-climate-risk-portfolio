# parametric_engine.R
# Parametric Insurance Design — Analytical Engine
# Combined flow of the Parrett, Isle and Yeo above Langport: GEV flood trigger model
# Asset: ASSET_033 Langport Water Treatment Works (£29m)
# Output: data/parametric.rds
#
# Input: data/parrett_annual_max.csv, built by prepare_flows.R from Environment Agency
# daily flows (60 water years, measured). The asset, its value and its losses are illustrative.
#
# GEV = Generalised Extreme Value distribution
# Fitted via Maximum Likelihood Estimation (MLE) using evd::fgev()
# Cross-validated with extRemes::fevd() — should produce near-identical parameters
#
# Trigger structures:
#   A: Binary — full payout if flow >= 10-year return level
#   B: Tiered — 50% at 10yr, 100% at 15yr (pays in the same years as A, so the error rates are equal)
#
# Basis risk:
#   Type I error: payout made but NO loss (over-insurance)
#   Type II error: NO payout but loss occurred (under-insurance — the critical risk)
#
# Climate sensitivity: flows raised by the Environment Agency's peak river flow allowances
# for the South and West Somerset management catchment (2050s, RCP8.5)

# ── Libraries ────────────────────────────────────────────────────────────────
library(evd)          # fgev(), qgev(), pgev(), rgev()
library(extRemes)     # fevd() cross-validation
library(dplyr)        # data wrangling
library(tibble)       # tibble()
library(purrr)        # map functions (used implicitly)

set.seed(42)
N_SIM <- 10000   # Monte Carlo sample size: large enough for stable CI, fast enough to run

# ── 1. ANNUAL MAXIMUM FLOWS ──────────────────────────────────────────────────
# Flow = highest 10-day mean of the daily flows at Chiselborough (Parrett), Ashford Mill (Isle)
# and Pen Mill (Yeo) added together, per water year. The moors around Langport flood in long wet
# spells, so a 10-day mean describes the hazard better than a one-day peak. The window was chosen
# after comparing 1 to 30 days on the same record: all windows from 9 to 15 days select the same six years.

amax_raw <- read.csv("data/parrett_annual_max.csv")
amax_raw$Date <- as.Date(amax_raw$Date)

# Filter non-rejected water years
# Rejected years: incomplete record, suspected equipment error, etc.
amax_data  <- amax_raw %>% filter(!Rejected)
amax_flow  <- amax_data$Flow
record_length <- length(amax_flow)

cat("Record length:", record_length, "non-rejected years\n")
if (record_length < 40) {
  stop("Fewer than 40 years of data — GEV fitting unreliable.")
}

# ── 2. GEV FITTING ───────────────────────────────────────────────────────────
# GEV distribution parameterisation: F(x) = exp{-[1 + shape*(x-loc)/scale]^(-1/shape)}
# shape > 0 (Frechet): heavy tail — unbounded above
# shape = 0 (Gumbel): exponential tail
# shape < 0 (Weibull): bounded upper tail

cat("\nFitting GEV via evd::fgev() (MLE)...\n")
fit_gev <- fgev(amax_flow, std.err = TRUE)
gev_params <- fitted(fit_gev)
cat("GEV parameters:\n")
cat("  Location (mu):   ", round(gev_params["loc"],   2), "m3/s\n")
cat("  Scale (sigma):   ", round(gev_params["scale"], 2), "m3/s\n")
cat("  Shape (xi):      ", round(gev_params["shape"], 4), "\n")
cat("  AIC:             ", round(AIC(fit_gev), 2), "\n")

# Cross-validation with extRemes — different MLE implementation
# Should give near-identical parameters; large divergence would indicate instability
cat("\nCross-validation via extRemes::fevd()...\n")
fit_gev_ext <- fevd(amax_flow, type = "GEV", method = "MLE")
cat("extRemes parameters:\n")
print(fit_gev_ext$results$par)

# Extract fitted parameters for downstream calculations
loc_p   <- gev_params["loc"]
scale_p <- gev_params["scale"]
shape_p <- gev_params["shape"]

# ── 3. TRIGGER CALIBRATION ───────────────────────────────────────────────────
# Return level T: flow exceeded on average once every T years
# Exceedance probability: P(X > x_T) = 1/T
# qgev(p, ...) returns x such that F(x) = p; use p = 1 - 1/T

trigger_10yr <- qgev(1 - 1/10,  loc = loc_p, scale = scale_p, shape = shape_p)
trigger_15yr <- qgev(1 - 1/15,  loc = loc_p, scale = scale_p, shape = shape_p)

# Confidence interval for the 10-yr return level: draws from the large-sample distribution
# of the fitted parameters (not a profile likelihood interval)
# evd::fgev provides std.err for parameters; use those to compute CI on return level
# Method: draw parameter sets from the MLE covariance matrix,
#         compute return level for each, take quantiles
cat("\nCalculating CI for 10-yr return level from the parameter covariance matrix...\n")
trigger_ci <- tryCatch(
  {
    # Uses MLE covariance matrix to simulate parameter uncertainty
    par_cov  <- fit_gev$var.cov
    par_mean <- fitted(fit_gev)  # c(loc, scale, shape)
    if (is.null(par_cov) || any(is.na(par_cov))) {
      stop("Covariance matrix unavailable")
    }
    # Draw 2000 parameter sets from multivariate normal
    boot_pars <- MASS::mvrnorm(2000, mu = par_mean, Sigma = par_cov)
    boot_rl   <- apply(boot_pars, 1, function(p) {
      tryCatch(
        qgev(1 - 1/10, loc = p[1], scale = max(p[2], 1), shape = p[3]),
        error = function(e) NA_real_
      )
    })
    boot_rl <- boot_rl[!is.na(boot_rl)]
    quantile(boot_rl, c(0.025, 0.50, 0.975))
  },
  error = function(e) {
    cat("Bootstrap CI failed:", conditionMessage(e), "— using simple delta approximation\n")
    # Fallback: ±2 SE on return level using evd std errors
    se_loc   <- sqrt(fit_gev$var.cov[1, 1])
    se_scale <- sqrt(fit_gev$var.cov[2, 2])
    rl       <- trigger_10yr
    rl_se    <- sqrt(se_loc^2 + se_scale^2)  # rough approximation
    c(`2.5%` = rl - 2 * rl_se, `50%` = rl, `97.5%` = rl + 2 * rl_se)
  }
)

cat("\nTrigger levels:\n")
cat("  10-year return level:", round(trigger_10yr, 1), "m3/s",
    "(95% CI:", round(trigger_ci[1], 1), "-", round(trigger_ci[3], 1), ")\n")
cat("  15-year return level:", round(trigger_15yr, 1), "m3/s\n")

# Historical exceedances of the 10-year trigger
trigger_breaches <- amax_data %>%
  filter(Flow >= trigger_10yr) %>%
  select(WaterYear, Date, Flow, RecordedFlood) %>%
  arrange(desc(Flow))

cat("  Historical breaches of 10-yr trigger:", nrow(trigger_breaches), "events\n")
if (nrow(trigger_breaches) > 0) {
  cat("  Most recent breach:", max(trigger_breaches$WaterYear), "\n")
}

# ── 4. ASSET & LOSS PARAMETERS ───────────────────────────────────────────────
# Asset: ASSET_033 Langport Water Treatment Works
# Value: £29m (illustrative, from portfolio_assets.csv)
# Loss assumption: 40% maximum damage ratio, set by hand. For scale: the curve for countries
#   without their own in JRC report EUR 28552 EN, Figure F-7 (industry) reads about 0.4 at 1.5 m.

asset_name      <- "ASSET_033 Langport Water Treatment Works"
asset_value_gbp <- 29e6     # £29 million
loss_pct_max    <- 0.40     # 40% maximum damage ratio
payout_max_gbp  <- asset_value_gbp * loss_pct_max  # £11.6 million

cat("\nAsset parameters:\n")
cat("  Asset:", asset_name, "\n")
cat("  Value: GBP", format(asset_value_gbp/1e6, big.mark=","), "million\n")
cat("  Max loss (40%):", format(round(payout_max_gbp/1e6, 1), big.mark=","), "million\n")

# ── 5. MONTE CARLO SIMULATION ────────────────────────────────────────────────
# Purpose: estimate expected payout (= pure premium) and basis risk metrics
#
# Simulation design:
#   - Draw N_SIM annual flood peak flows from fitted GEV
#   - Compute loss for each year using an assumed loss model with random noise on its size
#   - Apply trigger structures A and B to determine payout
#   - Classify each year into 4 basis risk categories:
#     + Pay & Loss (correct): trigger fires, loss occurred
#     + Pay & No Loss (Type I error): trigger fires, no loss (over-insurance)
#     + No Pay & Loss (Type II error): no trigger, but loss occurred (CRITICAL gap)
#     + No Pay & No Loss (correct): no trigger, no loss

cat("\nRunning Monte Carlo simulation (N =", N_SIM, ")...\n")

# Simulate annual flood peaks from fitted GEV
sim_flows <- pmax(rgev(N_SIM, loc = loc_p, scale = scale_p, shape = shape_p), 0)

# Loss model (assumed, not fitted to losses): losses occur above a 1-in-5 year flow threshold
# Loss fraction scales linearly from 0% at threshold to 40% at 10-yr trigger
# Above 10-yr trigger: loss is capped at maximum (40%)
# Noise: sd = 10% of asset value, only in years above the loss threshold.
#   Without a flood there is no loss, so noise alone must not create one.

loss_threshold <- qgev(1 - 1/5, loc = loc_p, scale = scale_p, shape = shape_p)
raw_loss_frac  <- pmax(
  (sim_flows - loss_threshold) / (trigger_10yr - loss_threshold) * loss_pct_max,
  0
)
raw_loss_frac  <- pmin(raw_loss_frac, loss_pct_max)

# Add noise to the size of the loss (Gaussian; mean zero, sd = 10% of asset value)
basis_noise    <- rnorm(N_SIM, mean = 0, sd = 0.10 * asset_value_gbp)
sim_losses_gbp <- ifelse(raw_loss_frac > 0, pmax(raw_loss_frac * asset_value_gbp + basis_noise, 0), 0)
loss_occurred  <- sim_losses_gbp > 0

# Structure A: Binary threshold
# Policy pays the full limit if and only if annual max flow >= 10-yr return level
payout_A <- ifelse(sim_flows >= trigger_10yr, payout_max_gbp, 0)

# Structure B: Tiered payout
# 50% payout if flow >= 10yr; 100% if flow >= 15yr
# Rationale: a smaller payment for borderline events, and so a lower premium.
# It pays in the same years as Structure A, so it does not change the error rates.
payout_B <- dplyr::case_when(
  sim_flows >= trigger_15yr ~ payout_max_gbp,
  sim_flows >= trigger_10yr ~ payout_max_gbp * 0.50,
  TRUE                      ~ 0
)

# Classify basis risk outcomes
payout_A_made <- payout_A > 0
payout_B_made <- payout_B > 0

# Type I: payout made, no loss (wasted premium, counterparty may see as windfall)
type_i_A  <- mean(payout_A_made & !loss_occurred)
type_ii_A <- mean(!payout_A_made & loss_occurred)  # Type II: no payout, but loss

type_i_B  <- mean(payout_B_made & !loss_occurred)
type_ii_B <- mean(!payout_B_made & loss_occurred)

# Share of loss years without a payout
type_ii_share_A <- type_ii_A / mean(loss_occurred)
type_ii_share_B <- type_ii_B / mean(loss_occurred)

cat("\nBasis risk results (% of all simulated years):\n")
cat("  Structure A — Binary Threshold:\n")
cat("    Type I (pay, no loss):   ", round(type_i_A  * 100, 1), "%\n")
cat("    Type II (no pay, loss):  ", round(type_ii_A * 100, 1), "%\n")
cat("  Structure B — Tiered Payout:\n")
cat("    Type I (pay, no loss):   ", round(type_i_B  * 100, 1), "%\n")
cat("    Type II (no pay, loss):  ", round(type_ii_B * 100, 1), "%\n")

# Validate: a loss needs a flood, and both structures miss the same years
stopifnot(
  "Loss in a year without a flood" = all(sim_losses_gbp[sim_flows <= loss_threshold] == 0),
  "Structures A and B must miss the same years" = identical(payout_A_made, payout_B_made)
)

# Validate: basis risk must be non-zero for both structures
# (If zero, the model would claim perfect coverage — analytically invalid)
if (type_ii_A == 0 || type_ii_B == 0) {
  stop("Type II error rate is zero — basis risk model invalid. Check the loss threshold.")
}

# Bootstrap confidence intervals for pure premium
# Pure premium = expected annual payout (before expense loading)
# Bootstrap: resample N_SIM payouts with replacement, 1000 times.
# This interval shows simulation error only, not the uncertainty of the fitted trigger.
# For Structure A the pure premium is about 10% of the limit by construction (a 1-in-10 trigger).
boot_pp <- function(payouts) {
  boot_samples <- replicate(1000, mean(sample(payouts, N_SIM, replace = TRUE)))
  list(
    mean = mean(payouts),
    ci   = quantile(boot_samples, c(0.025, 0.975))
  )
}

pp_A <- boot_pp(payout_A)
pp_B <- boot_pp(payout_B)

cat("\nPure premiums (expected annual payout):\n")
cat("  Structure A: GBP", format(round(pp_A$mean / 1e3, 0), big.mark=","), "k",
    "(95% CI:", format(round(pp_A$ci[1]/1e3, 0), big.mark=","), "-",
    format(round(pp_A$ci[2]/1e3, 0), big.mark=","), "k)\n")
cat("  Structure B: GBP", format(round(pp_B$mean / 1e3, 0), big.mark=","), "k",
    "(95% CI:", format(round(pp_B$ci[1]/1e3, 0), big.mark=","), "-",
    format(round(pp_B$ci[2]/1e3, 0), big.mark=","), "k)\n")

# Summary table for report
basis_risk_table <- tibble(
  Structure        = c("A - Binary Threshold", "B - Tiered Payout"),
  Type_I_pct       = c(type_i_A  * 100, type_i_B  * 100),
  Type_II_pct      = c(type_ii_A * 100, type_ii_B * 100),   # % of all years
  Type_II_share    = c(type_ii_share_A * 100, type_ii_share_B * 100),   # % of loss years
  Pure_Premium_gbp = c(pp_A$mean, pp_B$mean),
  PP_CI_lower      = c(pp_A$ci[1], pp_B$ci[1]),
  PP_CI_upper      = c(pp_A$ci[2], pp_B$ci[2])
)

# ── 6. CLIMATE SENSITIVITY OF THE PREMIUM ────────────────────────────────────
# Environment Agency peak river flow allowances, South and West Somerset management catchment,
# 2050s (2040 to 2069): central 17%, higher central 26%, upper end 45%.
#   https://environment.data.gov.uk/dataset/75026b29-5119-4f87-a3d2-fa218773a005
# All three rest on one emissions scenario, RCP8.5 (Environment Agency report SC150009B/R2, p. 7).
# They describe single flood peaks; applying them to a 10-day mean flow is an approximation.
# Every flow is raised by the same percentage, so location and scale are both multiplied.

cat("\nCalculating climate sensitivity of the premium...\n")

climate_uplifts <- tibble(
  Scenario        = c("Current climate", "2050s central", "2050s higher central", "2050s upper end"),
  flow_multiplier = c(1.00, 1.17, 1.26, 1.45)
)

# For each scenario: scale the GEV, re-simulate, recalculate premium
sensitivity_list <- lapply(seq_len(nrow(climate_uplifts)), function(i) {
  sc  <- climate_uplifts$Scenario[i]
  mul <- climate_uplifts$flow_multiplier[i]
  loc_adj   <- loc_p * mul
  scale_adj <- scale_p * mul

  # Exceedance probability of fixed 10-yr trigger under new climate
  exc_prob <- 1 - pgev(trigger_10yr, loc = loc_adj, scale = scale_adj, shape = shape_p)

  # Simulate flows under adjusted GEV
  flows_adj    <- pmax(rgev(N_SIM, loc = loc_adj, scale = scale_adj, shape = shape_p), 0)
  payouts_adj  <- ifelse(flows_adj >= trigger_10yr, payout_max_gbp, 0)

  # Bootstrap CI
  boot_s <- replicate(1000, mean(sample(payouts_adj, N_SIM, replace = TRUE)))

  data.frame(
    Scenario         = sc,
    flow_multiplier  = mul,
    exceedance_prob  = exc_prob,
    pure_premium_gbp = mean(payouts_adj),
    pp_lower         = quantile(boot_s, 0.025),
    pp_upper         = quantile(boot_s, 0.975),
    stringsAsFactors = FALSE
  )
})

sensitivity_table <- do.call(rbind, sensitivity_list)
sensitivity_table <- as_tibble(sensitivity_table)

cat("Climate sensitivity results:\n")
for (i in seq_len(nrow(sensitivity_table))) {
  cat("  ", sensitivity_table$Scenario[i],
      "— exceedance:", round(sensitivity_table$exceedance_prob[i] * 100, 1), "%",
      "— premium: GBP", format(round(sensitivity_table$pure_premium_gbp[i]/1e3, 0), big.mark=","), "k\n")
}

# Validation: premium should increase monotonically across scenarios
# (higher climate uplift => higher exceedance probability => higher expected payout)
pp_vals <- sensitivity_table$pure_premium_gbp
if (!all(diff(pp_vals) >= 0)) {
  cat("WARNING: Premium sensitivity is non-monotonic — check simulation stability.\n")
}

# ── 7. WORKED EXAMPLE ───────────────────────────────────────────────────────
# Quantifies the residual protection gap for the Langport asset
# Gap = expected loss in years when trigger does NOT fire but loss occurs

avg_loss_when_missed_A <- if (any(!payout_A_made & loss_occurred)) {
  mean(sim_losses_gbp[!payout_A_made & loss_occurred])
} else {
  0
}

avg_loss_when_missed_B <- if (any(!payout_B_made & loss_occurred)) {
  mean(sim_losses_gbp[!payout_B_made & loss_occurred])
} else {
  0
}

worked_example <- list(
  # Asset description
  asset_name      = asset_name,
  asset_value_gbp = asset_value_gbp,
  loss_pct        = loss_pct_max,
  max_loss_gbp    = payout_max_gbp,
  # Trigger
  trigger_flow    = round(trigger_10yr, 1),
  trigger_ci_low  = round(trigger_ci[1], 1),
  trigger_ci_high = round(trigger_ci[3], 1),
  # Payout structure
  payout_A_full   = payout_max_gbp,
  payout_B_tier1  = payout_max_gbp * 0.50,
  payout_B_tier2  = payout_max_gbp,
  # Premiums
  pp_A            = pp_A$mean,
  pp_B            = pp_B$mean,
  pp_A_lower      = pp_A$ci[1],
  pp_A_upper      = pp_A$ci[2],
  pp_B_lower      = pp_B$ci[1],
  pp_B_upper      = pp_B$ci[2],
  # Protection gap
  gap_A_gbp       = avg_loss_when_missed_A,
  gap_B_gbp       = avg_loss_when_missed_B,
  gap_A_pct       = type_ii_share_A * 100,   # % of loss years with no payout (Structure A)
  gap_B_pct       = type_ii_share_B * 100    # % of loss years with no payout (Structure B)
)

cat("\nWorked example (protection gap):\n")
cat("  Structure A — avg uncompensated loss per missed year: GBP",
    format(round(worked_example$gap_A_gbp/1e6, 2), big.mark=","), "million\n")
cat("  Structure B — avg uncompensated loss per missed year: GBP",
    format(round(worked_example$gap_B_gbp/1e6, 2), big.mark=","), "million\n")

# Checks of the fitted distribution: Kolmogorov-Smirnov test with simulated critical values
# (the parameters come from the same data, so the standard p value would be too high), and trend
ks_stat <- function(x, f) max(abs(pgev(sort(x), f["loc"], f["scale"], f["shape"]) - (seq_along(x) - 0.5) / length(x)))
ks_sim <- replicate(1000, tryCatch({
  x <- rgev(record_length, loc_p, scale_p, shape_p)
  ks_stat(x, fitted(fgev(x, std.err = FALSE)))
}, error = function(e) NA_real_))
fit_checks <- list(
  ks_p    = mean(ks_sim >= ks_stat(amax_flow, gev_params), na.rm = TRUE),
  trend_p = cor.test(amax_data$WaterYear, amax_flow, method = "kendall", exact = FALSE)$p.value
)
cat("Fit check p =", round(fit_checks$ks_p, 3), "| trend test p =", round(fit_checks$trend_p, 3), "\n")

# ── 8. SAVE RDS ─────────────────────────────────────────────────────────────
# All objects packed into a single named list
# report.qmd loads this with: d <- readRDS("data/parametric.rds")
# and accesses: d$amax_data, d$basis_risk_table, etc.

dir.create("data", showWarnings = FALSE)

parametric_results <- list(
  # Raw data
  amax_data         = amax_data,          # data.frame: one row per water year
  amax_flow         = amax_flow,          # numeric vector of non-rejected flows
  record_length     = record_length,      # integer: number of valid years

  # GEV fit objects
  fit_gev           = fit_gev,            # evd::fgev object (primary)
  fit_gev_ext       = fit_gev_ext,        # extRemes::fevd object (cross-check)
  fit_checks        = fit_checks,         # list: p values of the fit and trend tests

  # Trigger calibration
  trigger_10yr      = trigger_10yr,       # numeric: 10-year return level (m3/s)
  trigger_15yr      = trigger_15yr,       # numeric: 15-year return level (m3/s)
  trigger_ci        = trigger_ci,         # 95% CI for 10-yr level (parameter draws)
  trigger_breaches  = trigger_breaches,   # data.frame: historical exceedances

  # Asset parameters
  asset_name        = asset_name,         # character: asset identifier
  asset_value_gbp   = asset_value_gbp,    # numeric: £29m
  loss_pct_max      = loss_pct_max,       # numeric: 0.40 (40%)
  payout_max_gbp    = payout_max_gbp,     # numeric: £11.6m

  # Monte Carlo simulation outputs
  sim_flows         = sim_flows,          # numeric[N_SIM]: simulated annual flows
  sim_losses_gbp    = sim_losses_gbp,     # numeric[N_SIM]: simulated losses
  payout_A          = payout_A,           # numeric[N_SIM]: Structure A payouts
  payout_B          = payout_B,           # numeric[N_SIM]: Structure B payouts

  # Summary tables (for report direct rendering)
  basis_risk_table  = basis_risk_table,   # tibble: Type I/II, pure premiums, CI
  sensitivity_table = sensitivity_table,  # tibble: allowances, premium uplift
  climate_uplifts   = climate_uplifts,    # tibble: scenario names and multipliers

  # Worked example
  worked_example    = worked_example      # list: all figures for the Langport narrative
)

saveRDS(parametric_results, "data/parametric.rds")

cat("\nSaved: data/parametric.rds\n")
cat("Objects in list:", paste(names(parametric_results), collapse=", "), "\n")
cat("Engine complete.\n")
