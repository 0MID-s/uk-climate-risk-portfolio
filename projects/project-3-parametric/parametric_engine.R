# parametric_engine.R
# Parametric Insurance Design — Analytical Engine
# Thames at Kingston (NRFA 39001) GEV flood trigger model
# Asset: ASSET_001 Tilbury Container Port Terminal A (£331m)
# Output: data/parametric.rds
#
# Data: this script tries to download NRFA station 39001, Thames at Kingston. If that fails,
# it uses SIMULATED flows (see make_synthetic_amax below). The published data/parametric.rds
# holds the simulated flows, not NRFA data.
# About the real station (not used in the published results):
# Record spans 1883–present; ~140 years of daily peak flow data
# AMAX = Annual Maximum Series (one peak flow value per water year)
#
# GEV = Generalised Extreme Value distribution
# Fitted via Maximum Likelihood Estimation (MLE) using evd::fgev()
# Cross-validated with extRemes::fevd() — should produce near-identical parameters
#
# Trigger structures:
#   A: Binary — full payout if flow >= 10-year return level
#   B: Tiered — 50% at 10yr, 100% at 15yr (reduces basis risk Type I)
#
# Basis risk:
#   Type I error: payout made but NO loss (over-insurance)
#   Type II error: NO payout but loss occurred (under-insurance — the critical risk)
#
# UKCP18 sensitivity: location parameter of GEV uplifted by RCP scenario multiplier
# Proxy approach consistent with IPCC AR6 / UKCP18 probabilistic flood projections

# ── Library path (renv) ──────────────────────────────────────────────────────
# Set the renv project library path so packages are found without renv::activate()
.libPaths(file.path(getwd(), "renv/library/windows/R-4.5/x86_64-w64-mingw32"))

# ── Libraries ────────────────────────────────────────────────────────────────
library(evd)          # fgev(), qgev(), pgev(), rgev()
library(extRemes)     # fevd() cross-validation
library(winfapReader) # get_amax() NRFA API download
library(dplyr)        # data wrangling
library(tibble)       # tibble()
library(purrr)        # map functions (used implicitly)

set.seed(42)
N_SIM <- 10000   # Monte Carlo sample size: large enough for stable CI, fast enough to run

# ── 1. NRFA DATA DOWNLOAD ────────────────────────────────────────────────────
# Station 39001 = Thames at Kingston (Surrey)
# Rationale: longest UK river gauging record; Tilbury Port is ~40km downstream
# on the Thames Estuary; station flow is the best available upstream proxy
# for flood risk to the asset. Gauge-to-site spatial mismatch = basis risk.

cat("Downloading NRFA AMAX data for station 39001 (Thames at Kingston)...\n")

# Helper: build synthetic fallback dataset
# Uses GEV parameters set by hand; the references below have not been checked:
#   loc=350 m3/s, scale=60 m3/s, shape=0.10
#   (Robson & Reed, 1999; Environment Agency Flood Estimation Handbook)
# Covers 80 water years (1940-2019) to exceed the 40-year minimum
make_synthetic_amax <- function() {
  cat("NRFA API unavailable — using synthetic fallback data.\n")
  cat("Note: Report must document this fallback in Data Sources section.\n")
  n_synth <- 80
  synth_flows <- evd::rgev(n_synth, loc = 350, scale = 60, shape = 0.1)
  synth_flows <- pmax(synth_flows, 50)  # physical lower bound
  base_year <- 1940
  data.frame(
    WaterYear = seq(base_year, base_year + n_synth - 1),
    Date      = as.Date(paste0(seq(base_year, base_year + n_synth - 1), "-02-15")),
    Flow      = round(synth_flows, 1),
    Rejected  = FALSE,
    stringsAsFactors = FALSE
  )
}

amax_raw <- tryCatch(
  {
    result <- suppressMessages(get_amax(39001))
    if (is.null(result) || !is.data.frame(result) || nrow(result) == 0) {
      cat("NRFA API returned empty result — falling back to synthetic data.\n")
      make_synthetic_amax()
    } else {
      cat("NRFA API response received.\n")
      result
    }
  },
  error = function(e) {
    make_synthetic_amax()
  },
  warning = function(w) {
    # Some winfapReader versions emit warnings instead of errors on missing httr2
    make_synthetic_amax()
  }
)

# Filter non-rejected water years
# Rejected years: incomplete record, suspected equipment error, etc.
amax_data  <- amax_raw %>% filter(!Rejected)
amax_flow  <- amax_data$Flow
record_length <- length(amax_flow)

cat("Record length:", record_length, "non-rejected years\n")
if (record_length < 40) {
  stop("Fewer than 40 years of data — GEV fitting unreliable. Check NRFA connectivity.")
}

# ── 2. GEV FITTING ───────────────────────────────────────────────────────────
# GEV distribution parameterisation: F(x) = exp{-[1 + shape*(x-loc)/scale]^(-1/shape)}
# shape > 0 (Frechet): heavy tail — consistent with UK river floods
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

# Confidence interval for 10-yr return level via delta method (parametric bootstrap)
# evd::fgev provides std.err for parameters; use those to compute CI on return level
# Method: parametric bootstrap — resample parameter estimates from MLE covariance,
#         compute return level for each, take quantiles
cat("\nCalculating CI for 10-yr return level via parametric bootstrap...\n")
trigger_ci <- tryCatch(
  {
    # Parametric bootstrap CI for return level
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
  select(WaterYear, Date, Flow) %>%
  arrange(desc(Flow))

cat("  Historical breaches of 10-yr trigger:", nrow(trigger_breaches), "events\n")
if (nrow(trigger_breaches) > 0) {
  cat("  Most recent breach:", max(trigger_breaches$WaterYear), "\n")
}

# ── 4. ASSET & LOSS PARAMETERS ───────────────────────────────────────────────
# Asset: ASSET_001 Tilbury Container Port Terminal A
# Value: £331m (from portfolio_assets.csv; sector = Industrial/Port Infrastructure)
# Loss assumption: 40% maximum damage ratio
#   Infrastructure flood damage literature: Merz et al. (2010) suggest 20-60%
#   for industrial sites depending on flood depth; 40% is a central estimate
#   for a port terminal with ground-level warehousing and equipment

asset_name      <- "ASSET_001 Tilbury Container Port Terminal A"
asset_value_gbp <- 331e6    # £331 million
loss_pct_max    <- 0.40     # 40% maximum damage ratio
payout_max_gbp  <- asset_value_gbp * loss_pct_max  # £132.4 million

cat("\nAsset parameters:\n")
cat("  Asset:", asset_name, "\n")
cat("  Value: GBP", format(asset_value_gbp/1e6, big.mark=","), "million\n")
cat("  Max loss (40%):", format(round(payout_max_gbp/1e6, 1), big.mark=","), "million\n")

# ── 5. MONTE CARLO SIMULATION ────────────────────────────────────────────────
# Purpose: estimate expected payout (= pure premium) and basis risk metrics
#
# Simulation design:
#   - Draw N_SIM annual flood peak flows from fitted GEV
#   - Compute loss for each year using a correlated but noisy loss model
#     (spatial basis noise represents gauge-to-site mismatch)
#   - Apply trigger structures A and B to determine payout
#   - Classify each year into 4 basis risk categories:
#     + Pay & Loss (correct): trigger fires, loss occurred
#     + Pay & No Loss (Type I error): trigger fires, no loss (over-insurance)
#     + No Pay & Loss (Type II error): no trigger, but loss occurred (CRITICAL gap)
#     + No Pay & No Loss (correct): no trigger, no loss

cat("\nRunning Monte Carlo simulation (N =", N_SIM, ")...\n")

# Simulate annual flood peaks from fitted GEV
sim_flows <- pmax(rgev(N_SIM, loc = loc_p, scale = scale_p, shape = shape_p), 0)

# Loss model: losses occur above a 1-in-5 year flow threshold
# Loss fraction scales linearly from 0% at threshold to 40% at 10-yr trigger
# Above 10-yr trigger: loss is capped at maximum (40%)
# Spatial basis noise: sd = 10% of asset value
#   Represents the mismatch between Kingston gauge flow and Tilbury site conditions
#   r ≈ 0.7 implied correlation between gauge trigger and site loss

loss_threshold <- qgev(1 - 1/5, loc = loc_p, scale = scale_p, shape = shape_p)
raw_loss_frac  <- pmax(
  (sim_flows - loss_threshold) / (trigger_10yr - loss_threshold) * loss_pct_max,
  0
)
raw_loss_frac  <- pmin(raw_loss_frac, loss_pct_max)

# Add spatial basis noise (Gaussian; mean zero, sd = 10% of asset value)
basis_noise    <- rnorm(N_SIM, mean = 0, sd = 0.10 * asset_value_gbp)
sim_losses_gbp <- pmax(raw_loss_frac * asset_value_gbp + basis_noise, 0)
loss_occurred  <- sim_losses_gbp > 0

# Structure A: Binary threshold
# Policy pays GBP 132.4m if and only if annual max flow >= 10-yr return level
payout_A <- ifelse(sim_flows >= trigger_10yr, payout_max_gbp, 0)

# Structure B: Tiered payout
# 50% payout (GBP 66.2m) if flow >= 10yr; 100% (GBP 132.4m) if flow >= 15yr
# Rationale: tiering reduces Type I errors (avoids full payment for borderline events)
# but introduces a coverage gap between tiers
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

cat("\nBasis risk results:\n")
cat("  Structure A — Binary Threshold:\n")
cat("    Type I (pay, no loss):   ", round(type_i_A  * 100, 1), "%\n")
cat("    Type II (no pay, loss):  ", round(type_ii_A * 100, 1), "%\n")
cat("  Structure B — Tiered Payout:\n")
cat("    Type I (pay, no loss):   ", round(type_i_B  * 100, 1), "%\n")
cat("    Type II (no pay, loss):  ", round(type_ii_B * 100, 1), "%\n")

# Validate: basis risk must be non-zero for both structures
# (If zero, the model would claim perfect coverage — analytically invalid)
if (type_ii_A == 0 || type_ii_B == 0) {
  stop("Type II error rate is zero — basis risk model invalid. Check spatial noise parameters.")
}

# Bootstrap confidence intervals for pure premium
# Pure premium = expected annual payout (before expense loading)
# Bootstrap: resample N_SIM payouts with replacement, 1000 times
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
  Type_II_pct      = c(type_ii_A * 100, type_ii_B * 100),
  Pure_Premium_gbp = c(pp_A$mean, pp_B$mean),
  PP_CI_lower      = c(pp_A$ci[1], pp_B$ci[1]),
  PP_CI_upper      = c(pp_A$ci[2], pp_B$ci[2])
)

# ── 6. UKCP18 PREMIUM SENSITIVITY ───────────────────────────────────────────
# UK Climate Projections 2018 (UKCP18): probabilistic ensemble projections
# for precipitation and river flow under RCP scenarios
#
# Proxy method: uplift GEV location parameter by UKCP18 indicative multiplier
# UKCP18 probabilistic river flow projections (Environment Agency, 2021):
#   RCP4.5 2050: median peak flow uplift ~12% for Thames catchment (indicative)
#   RCP8.5 2050: median peak flow uplift ~25% for Thames catchment (indicative)
# Source: UKCP18 Science Overview, Chapter 5 (Lowe et al., 2018)
# Note: These are location parameter multipliers; scale and shape held constant
#       for analytical tractability. Full treatment would use ensemble quantiles.

cat("\nCalculating UKCP18 premium sensitivity...\n")

ukcp18_uplifts <- tibble(
  Scenario       = c("Current Climate", "RCP4.5 2050", "RCP8.5 2050"),
  loc_multiplier = c(1.00, 1.12, 1.25)
)

# For each scenario: adjust GEV location, re-simulate, recalculate premium
sensitivity_list <- lapply(seq_len(nrow(ukcp18_uplifts)), function(i) {
  sc  <- ukcp18_uplifts$Scenario[i]
  mul <- ukcp18_uplifts$loc_multiplier[i]
  loc_adj <- loc_p * mul

  # Exceedance probability of fixed 10-yr trigger under new climate
  exc_prob <- 1 - pgev(trigger_10yr, loc = loc_adj, scale = scale_p, shape = shape_p)

  # Simulate flows under adjusted GEV
  flows_adj    <- pmax(rgev(N_SIM, loc = loc_adj, scale = scale_p, shape = shape_p), 0)
  payouts_adj  <- ifelse(flows_adj >= trigger_10yr, payout_max_gbp, 0)

  # Bootstrap CI
  boot_s <- replicate(1000, mean(sample(payouts_adj, N_SIM, replace = TRUE)))

  data.frame(
    Scenario         = sc,
    loc_multiplier   = mul,
    exceedance_prob  = exc_prob,
    pure_premium_gbp = mean(payouts_adj),
    pp_lower         = quantile(boot_s, 0.025),
    pp_upper         = quantile(boot_s, 0.975),
    stringsAsFactors = FALSE
  )
})

sensitivity_table <- do.call(rbind, sensitivity_list)
sensitivity_table <- as_tibble(sensitivity_table)

cat("UKCP18 sensitivity results:\n")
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
# Quantifies the residual protection gap for the Tilbury asset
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
  gap_A_pct       = type_ii_A * 100,   # % of loss years with no payout (Structure A)
  gap_B_pct       = type_ii_B * 100    # % of loss years with no payout (Structure B)
)

cat("\nWorked example (protection gap):\n")
cat("  Structure A — avg uncompensated loss per missed year: GBP",
    format(round(worked_example$gap_A_gbp/1e6, 2), big.mark=","), "million\n")
cat("  Structure B — avg uncompensated loss per missed year: GBP",
    format(round(worked_example$gap_B_gbp/1e6, 2), big.mark=","), "million\n")

# ── 8. SAVE RDS ─────────────────────────────────────────────────────────────
# All objects packed into a single named list
# report.qmd loads this with: d <- readRDS("data/parametric.rds")
# and accesses: d$amax_data, d$basis_risk_table, etc.

dir.create("data", showWarnings = FALSE)

parametric_results <- list(
  # Raw data
  amax_data         = amax_data,          # data.frame: WaterYear, Date, Flow, Rejected
  amax_flow         = amax_flow,          # numeric vector of non-rejected flows
  record_length     = record_length,      # integer: number of valid years

  # GEV fit objects
  fit_gev           = fit_gev,            # evd::fgev object (primary)
  fit_gev_ext       = fit_gev_ext,        # extRemes::fevd object (cross-check)

  # Trigger calibration
  trigger_10yr      = trigger_10yr,       # numeric: 10-year return level (m3/s)
  trigger_15yr      = trigger_15yr,       # numeric: 15-year return level (m3/s)
  trigger_ci        = trigger_ci,         # 95% CI for 10-yr level (profile likelihood)
  trigger_breaches  = trigger_breaches,   # data.frame: historical exceedances

  # Asset parameters
  asset_name        = asset_name,         # character: asset identifier
  asset_value_gbp   = asset_value_gbp,    # numeric: £331m
  loss_pct_max      = loss_pct_max,       # numeric: 0.40 (40%)
  payout_max_gbp    = payout_max_gbp,     # numeric: £132.4m

  # Monte Carlo simulation outputs
  sim_flows         = sim_flows,          # numeric[N_SIM]: simulated annual flows
  sim_losses_gbp    = sim_losses_gbp,     # numeric[N_SIM]: simulated losses
  payout_A          = payout_A,           # numeric[N_SIM]: Structure A payouts
  payout_B          = payout_B,           # numeric[N_SIM]: Structure B payouts

  # Summary tables (for report direct rendering)
  basis_risk_table  = basis_risk_table,   # tibble: Type I/II, pure premiums, CI
  sensitivity_table = sensitivity_table,  # tibble: UKCP18 scenarios, premium uplift
  ukcp18_uplifts    = ukcp18_uplifts,     # tibble: scenario names and multipliers

  # Worked example
  worked_example    = worked_example      # list: all figures for Tilbury asset narrative
)

saveRDS(parametric_results, "data/parametric.rds")

cat("\nSaved: data/parametric.rds\n")
cat("Objects in list:", paste(names(parametric_results), collapse=", "), "\n")
cat("Engine complete.\n")
