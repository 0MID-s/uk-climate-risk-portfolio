# projects/02-tcfd-screener/R/01_scenario_scores.R
# SSP Scenario Physical Risk Engine — Phase 2 TCFD Screener
#
# Purpose:
#   Loads Phase 1's 30-asset scored portfolio, applies IPCC AR6-calibrated
#   scalar multipliers per hazard per scenario and horizon, and produces a
#   180-row long-format dataset of forward-looking physical risk scores.
#
# Methodology:
#   Forward scores:  H_flood_fwd = pmin(H_flood * m["flood"], 1.0)  per scenario × horizon
#   Composite:       0.50 * H_score_fwd + 0.25 * E_score + 0.25 * V_score (Phase 1 weights)
#   Delta:           composite_fwd - composite_score (always >= 0; multipliers are all >= 1.0)
#
# References:
#   IPCC AR6 WGI SPM Table SPM.1 — Global surface temperature change projections
#   IPCC AR6 WGII — Regional physical risk amplification under SSP scenarios
#   Phase 1 weights: DEFAULT_WEIGHTS = c(H=0.50, E=0.25, V=0.25) from 03_score_hev.R

library(here)
library(dplyr)
library(purrr)
library(tidyr)

source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

# SSP_MULTIPLIERS — calibrated to IPCC AR6 WGI SPM Table SPM.1
#
# Temperature basis:
#   Baseline:    +1.1C (1850–1900 to 1995–2014 observed warming)
#   SSP2-4.5 2030: +1.5C  (+0.4C from baseline)
#   SSP2-4.5 2050: +2.0C  (+0.9C from baseline)
#   SSP2-4.5 2080: +2.7C  (+1.6C from baseline)
#   SSP5-8.5 2030: +1.6C  (+0.5C from baseline)
#   SSP5-8.5 2050: +2.4C  (+1.3C from baseline)
#   SSP5-8.5 2080: +4.4C  (+3.3C from baseline)
#
# Multiplier rationale (per-hazard, per-scenario, per-horizon):
#   Flood:  Scales with precipitation intensification (Clausius–Clapeyron ~7%/°C)
#           and storm surge amplification from sea level rise
#   Heat:   Scales near-linearly with GMST (heat wave frequency/intensity per AR6 Box SPM.1)
#           SSP5-8.5 2080 at +4.4C produces ~2.0× heat stress relative to baseline
#   Wind:   Moderate scaling — tropical cyclone intensification (AR6 Ch.11) but not linear with T
#
# ANTI-PATTERN: Do NOT apply multipliers to composite_score — apply to H_flood/H_heat/H_wind only.
#              Do NOT re-normalise H sub-scores after multiplying (causes negative deltas).
SSP_MULTIPLIERS <- list(
  SSP245 = list(
    "2030" = c(flood = 1.10, heat = 1.15, wind = 1.05),  # +1.5C; moderate intensification
    "2050" = c(flood = 1.25, heat = 1.40, wind = 1.10),  # +2.0C; stronger precipitation / heat wave
    "2080" = c(flood = 1.40, heat = 1.65, wind = 1.15)   # +2.7C; stabilising trajectory
  ),
  SSP585 = list(
    "2030" = c(flood = 1.15, heat = 1.20, wind = 1.07),  # +1.6C; near-term high-end
    "2050" = c(flood = 1.45, heat = 1.65, wind = 1.15),  # +2.4C; accelerating warming
    "2080" = c(flood = 1.80, heat = 2.00, wind = 1.25)   # +4.4C; extreme trajectory
  )
)

# TIER_THRESHOLDS — must match Phase 1 exactly (03_score_hev.R)
# Low:      [0.00, 0.30)
# Medium:   [0.30, 0.55)
# High:     [0.55, 0.75)
# Critical: [0.75, 1.00]
TIER_THRESHOLDS <- c(critical = 0.75, high = 0.55, medium = 0.30, low = 0.00)

# ---------------------------------------------------------------------------
# Load Phase 1 data (no copy — reference via Phase 1 path only)
# ---------------------------------------------------------------------------
portfolio_scored <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

stopifnot(
  "portfolio_scored must have 30 rows"                = nrow(portfolio_scored) == 30L,
  "H_flood column required"                          = "H_flood"         %in% names(portfolio_scored),
  "H_heat column required"                           = "H_heat"          %in% names(portfolio_scored),
  "H_wind column required"                           = "H_wind"          %in% names(portfolio_scored),
  "H_score column required"                          = "H_score"         %in% names(portfolio_scored),
  "E_score column required"                          = "E_score"         %in% names(portfolio_scored),
  "V_score column required"                          = "V_score"         %in% names(portfolio_scored),
  "composite_score column required"                  = "composite_score" %in% names(portfolio_scored),
  "sector column required"                           = "sector"          %in% names(portfolio_scored)
)

message("Loaded portfolio_scored: ", nrow(portfolio_scored), " assets")

# ---------------------------------------------------------------------------
# classify_tier helper — identical to Phase 1 pattern in 03_score_hev.R
# CRITICAL: Must be replicated identically in Plans 02 and 03 (per plan spec).
# ---------------------------------------------------------------------------
classify_tier <- function(score) {
  dplyr::case_when(
    score >= TIER_THRESHOLDS["critical"] ~ "critical",
    score >= TIER_THRESHOLDS["high"]     ~ "high",
    score >= TIER_THRESHOLDS["medium"]   ~ "medium",
    TRUE                                  ~ "low"
  ) |> factor(levels = c("low", "medium", "high", "critical"))
}

# ---------------------------------------------------------------------------
# Compute scenario scores — 6 combinations (2 scenarios × 3 horizons)
# Result: 180 rows (30 assets × 6 scenario-horizon combinations)
# ---------------------------------------------------------------------------
message("Computing scenario scores across 6 SSP × horizon combinations...")

portfolio_p2_physical <- purrr::map_dfr(
  names(SSP_MULTIPLIERS),
  function(scenario) {
    purrr::map_dfr(
      names(SSP_MULTIPLIERS[[scenario]]),
      function(horizon) {
        m <- SSP_MULTIPLIERS[[scenario]][[horizon]]

        portfolio_scored |>
          dplyr::mutate(
            scenario = scenario,
            horizon  = horizon,

            # Forward hazard sub-scores — CRITICAL: pmin() applied per sub-score
            # pmin required: SSP5-8.5 × 2080 heat multiplier of 2.0 would push
            # H_heat > 1.0 for high-heat assets (Phoenix, Miami) without capping.
            H_flood_fwd = pmin(H_flood * m["flood"], 1.0),
            H_heat_fwd  = pmin(H_heat  * m["heat"],  1.0),
            H_wind_fwd  = pmin(H_wind  * m["wind"],  1.0),

            # Forward hazard composite (equal sub-weights, Phase 1 pattern)
            H_score_fwd = (H_flood_fwd + H_heat_fwd + H_wind_fwd) / 3,

            # Forward composite score (Phase 1 weights: H=0.50, E=0.25, V=0.25)
            # E_score and V_score unchanged — only H sub-scores amplified by climate
            composite_fwd = 0.50 * H_score_fwd + 0.25 * E_score + 0.25 * V_score,

            # Deltas — always >= 0 because multipliers are all >= 1.0
            H_delta        = H_score_fwd - H_score,
            composite_delta = composite_fwd - composite_score,

            # Forward risk tier (same classification logic as Phase 1)
            risk_tier_fwd = classify_tier(composite_fwd)
          )
      }
    )
  }
)

message("Scenario computation complete: ", nrow(portfolio_p2_physical), " rows generated")

# ---------------------------------------------------------------------------
# Identify worst-case asset under SSP5-8.5 × 2080
# ---------------------------------------------------------------------------
worst_case <- portfolio_p2_physical |>
  dplyr::filter(scenario == "SSP585", horizon == "2080") |>
  dplyr::arrange(dplyr::desc(composite_delta)) |>
  dplyr::slice_head(n = 1)

message(
  "Worst-case asset under SSP5-8.5 x 2080: ",
  worst_case$name,
  " (delta = ", round(worst_case$composite_delta, 3), ")"
)

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
stopifnot(
  "must have 180 rows (30 assets x 6 scenario-horizon combos)" =
    nrow(portfolio_p2_physical) == 180L,

  "composite_fwd must be in [0, 1]" =
    all(portfolio_p2_physical$composite_fwd >= 0 & portfolio_p2_physical$composite_fwd <= 1),

  "H_flood_fwd must be in [0, 1]" =
    all(portfolio_p2_physical$H_flood_fwd >= 0 & portfolio_p2_physical$H_flood_fwd <= 1),

  "H_heat_fwd must be in [0, 1]" =
    all(portfolio_p2_physical$H_heat_fwd >= 0 & portfolio_p2_physical$H_heat_fwd <= 1),

  "H_wind_fwd must be in [0, 1]" =
    all(portfolio_p2_physical$H_wind_fwd >= 0 & portfolio_p2_physical$H_wind_fwd <= 1),

  "composite_delta must be >= 0 (multipliers are all >= 1.0)" =
    all(portfolio_p2_physical$composite_delta >= -1e-10),

  "all required columns must be present" = all(
    c("scenario", "horizon",
      "H_flood_fwd", "H_heat_fwd", "H_wind_fwd", "H_score_fwd",
      "H_delta", "composite_fwd", "composite_delta", "risk_tier_fwd")
    %in% names(portfolio_p2_physical)
  )
)

message("All validation checks passed.")

# ---------------------------------------------------------------------------
# Save output
# ---------------------------------------------------------------------------
saveRDS(
  portfolio_p2_physical,
  here::here("projects/02-tcfd-screener/data/portfolio_p2_physical.rds")
)

message("Saved: projects/02-tcfd-screener/data/portfolio_p2_physical.rds")
message(
  "Output: ", nrow(portfolio_p2_physical), " rows x ", ncol(portfolio_p2_physical), " columns"
)

# Summary: tier distribution under worst-case scenario
tier_fwd_counts <- table(
  portfolio_p2_physical$risk_tier_fwd[portfolio_p2_physical$scenario == "SSP585" &
                                        portfolio_p2_physical$horizon == "2080"]
)
message(
  "SSP5-8.5 x 2080 tier distribution: ",
  paste(names(tier_fwd_counts), tier_fwd_counts, sep = "=", collapse = ", ")
)
