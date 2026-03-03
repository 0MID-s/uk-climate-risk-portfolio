# projects/01-multi-hazard/R/04_compute_eal.R
# Expected Annual Loss (EAL) computation with ±40% uncertainty range.
#
# Formula:
#   EAL_mid  = AEP × asset_value_usd × V_coeff × damage_fraction(H_score)
#   EAL_low  = EAL_mid × 0.60   (-40% uncertainty band)
#   EAL_high = EAL_mid × 1.40   (+40% uncertainty band)
#
# Where:
#   AEP             = 0.01 (1% annual exceedance probability = 100-year return period)
#   V_coeff         = sector-specific HAZUS-MH fragility coefficient (from 03_score_hev.R)
#   damage_fraction = pmin(H_score * 1.2, 1.0) — linear function; slope 1.2 allows full
#                     damage before H_score reaches 1.0; capped at 1.0
#
# Uncertainty band: ±40% on EAL_mid (per CONTEXT.md locked decision — reflects simplified
# linear damage function and parameter uncertainty in AEP and fragility estimates).
#
# DISCLAIMER: EAL values are indicative only. Based on simplified linear damage functions
# and a single 100-yr AEP assumption. Not for regulatory, insurance pricing, or
# investment decision-making without further calibration.

library(here)
library(dplyr)
library(scales)

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

#' Annual Exceedance Probability — 1% (100-year return period)
AEP <- 0.01

#' Damage function slope — linear with cap at 1.0
#' Slope > 1.0 means full damage reached before H_score = 1, reflecting the
#' non-linear nature of real damage curves in a linearised approximation.
DAMAGE_SLOPE <- 1.2

#' EAL uncertainty band: ±40% on mid-point estimate
EAL_UNCERTAINTY_LOW  <- 0.60   # EAL_low  = EAL_mid * 0.60
EAL_UNCERTAINTY_HIGH <- 1.40   # EAL_high = EAL_mid * 1.40

# ---------------------------------------------------------------------------
# Load scored portfolio (output of 03_score_hev.R)
# ---------------------------------------------------------------------------
portfolio_scored <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

required_cols <- c("asset_id", "asset_value_usd", "V_coeff", "H_score", "composite_score")
missing_cols  <- setdiff(required_cols, names(portfolio_scored))
if (length(missing_cols) > 0) {
  stop("portfolio_scored is missing required columns: ", paste(missing_cols, collapse = ", "),
       "\n  Re-run 03_score_hev.R to regenerate portfolio_scored.rds")
}

message("Loaded portfolio_scored: ", nrow(portfolio_scored), " assets")

# ---------------------------------------------------------------------------
# Compute EAL
# ---------------------------------------------------------------------------
portfolio_eal <- portfolio_scored |>
  dplyr::mutate(
    # Damage fraction: linear function of H_score, slope 1.2, capped at 1.0
    damage_fraction = pmin(H_score * DAMAGE_SLOPE, 1.0),

    # Mid-point EAL: AEP × replacement value × vulnerability × damage fraction
    eal_mid_usd  = AEP * asset_value_usd * V_coeff * damage_fraction,

    # Uncertainty range: ±40% band
    eal_low_usd  = eal_mid_usd * EAL_UNCERTAINTY_LOW,
    eal_high_usd = eal_mid_usd * EAL_UNCERTAINTY_HIGH,

    # Formatted label: "$X.XM–$X.XM/yr EAL"
    eal_label = paste0(
      "$", scales::label_number(scale = 1e-6, suffix = "M", accuracy = 0.1)(eal_low_usd),
      "\u2013",   # en-dash (–) per CONTEXT.md locked format
      "$", scales::label_number(scale = 1e-6, suffix = "M", accuracy = 0.1)(eal_high_usd),
      "/yr EAL"
    )
  )

# ---------------------------------------------------------------------------
# Portfolio-level aggregate EAL
# ---------------------------------------------------------------------------
portfolio_eal_total <- list(
  eal_low_usd  = sum(portfolio_eal$eal_low_usd),
  eal_mid_usd  = sum(portfolio_eal$eal_mid_usd),
  eal_high_usd = sum(portfolio_eal$eal_high_usd),
  label = paste0(
    "$", scales::label_number(scale = 1e-6, suffix = "M", accuracy = 1)(sum(portfolio_eal$eal_low_usd)),
    "\u2013",
    "$", scales::label_number(scale = 1e-6, suffix = "M", accuracy = 1)(sum(portfolio_eal$eal_high_usd)),
    "/yr"
  )
)

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
stopifnot(
  "EAL columns must be present" = all(c("eal_low_usd","eal_mid_usd","eal_high_usd","eal_label") %in%
                                       names(portfolio_eal)),
  "EAL low < mid for all assets" = all(portfolio_eal$eal_low_usd < portfolio_eal$eal_mid_usd),
  "EAL mid < high for all assets" = all(portfolio_eal$eal_mid_usd < portfolio_eal$eal_high_usd),
  "EAL mid > 0 for all assets"   = all(portfolio_eal$eal_mid_usd > 0),
  "EAL label format correct"     = grepl("^\\$.*\u2013\\$.*\\/yr EAL$", portfolio_eal$eal_label[1]),
  "30 rows in portfolio_eal"     = nrow(portfolio_eal) == 30L
)

# ---------------------------------------------------------------------------
# Save output — overwrites portfolio_scored.rds with EAL columns added
# (canonical scored file for Plan 03 visualisations)
# ---------------------------------------------------------------------------
saveRDS(portfolio_eal, here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

# Disclaimer — required per plan specification
message("EAL DISCLAIMER: Indicative only — based on simplified linear damage functions. Not for regulatory use.")
message("Portfolio aggregate EAL: ", portfolio_eal_total$label)
message("Per-asset EAL range: [$",
        round(min(portfolio_eal$eal_mid_usd) / 1e3, 0), "K – $",
        round(max(portfolio_eal$eal_mid_usd) / 1e6, 2), "M] (mid-point)")
message("Saved: ", here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))
