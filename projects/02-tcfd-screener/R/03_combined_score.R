# projects/02-tcfd-screener/R/03_combined_score.R
# Combined Physical + Transition Risk Composite Score — Phase 2 TCFD Screener
#
# Purpose:
#   Merges the worst-case physical risk delta (SSP5-8.5 x 2080) with the
#   transition regulatory cost (NZ2050 mid-point) into a single combined
#   composite score per asset (30 rows, one per asset).
#
#   The combined score drives the TCFD report's "Combined Risk Profile" section —
#   this is the number the CRO reads to prioritise remediation and disclosure.
#
# Methodology:
#   Physical weight 0.60 reflects primary narrative; transition weight 0.40 is
#   additive. See methodology section.
#
#   combined_score = 0.60 * phys_delta_norm + 0.40 * trans_cost_norm
#
#   phys_delta_norm: normalise_to_01(composite_delta_ssp585_2080, method="minmax")
#   trans_cost_norm: normalise_to_01((reg_cost_nz2050_low + reg_cost_nz2050_high)/2, method="minmax")
#
# References:
#   TCFD Recommendations — Physical and Transition Risk categorisation
#   IPCC AR6 WGII — SSP5-8.5 worst-case scenario physical risk endpoint (2080)
#   IEA Net Zero Roadmap 2023 — NZ2050 transition cost pathway

library(here)
library(dplyr)

source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

# TIER_THRESHOLDS — identical to Phase 1 (03_score_hev.R) and Plan 01 (01_scenario_scores.R)
# CRITICAL: Must be replicated identically here (per plan spec for Plans 02 and 03)
# Low:      [0.00, 0.30)
# Medium:   [0.30, 0.55)
# High:     [0.55, 0.75)
# Critical: [0.75, 1.00]
TIER_THRESHOLDS <- c(critical = 0.75, high = 0.55, medium = 0.30, low = 0.00)

# Combined score weights
# Physical weight 0.60 reflects primary narrative; transition weight 0.40 is additive.
# See methodology section.
COMBINED_WEIGHTS <- c(physical = 0.60, transition = 0.40)

# ---------------------------------------------------------------------------
# classify_tier helper — identical to Phase 1 and Plan 01 pattern
# CRITICAL: Replicated here (not sourced from shared/) for self-contained auditability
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
# Load data
# ---------------------------------------------------------------------------
portfolio_p2_physical   <- readRDS(here::here("projects/02-tcfd-screener/data/portfolio_p2_physical.rds"))
portfolio_p2_transition <- readRDS(here::here("projects/02-tcfd-screener/data/portfolio_p2_transition.rds"))

stopifnot(
  "portfolio_p2_physical must have 180 rows (30 assets x 6 scenario-horizon combos)" =
    nrow(portfolio_p2_physical) == 180L,
  "portfolio_p2_transition must have 30 rows" =
    nrow(portfolio_p2_transition) == 30L,
  "portfolio_p2_physical must contain composite_delta" =
    "composite_delta" %in% names(portfolio_p2_physical),
  "portfolio_p2_physical must contain scenario" =
    "scenario" %in% names(portfolio_p2_physical),
  "portfolio_p2_physical must contain horizon" =
    "horizon" %in% names(portfolio_p2_physical),
  "portfolio_p2_physical must contain risk_tier_fwd" =
    "risk_tier_fwd" %in% names(portfolio_p2_physical),
  "portfolio_p2_transition must contain reg_cost_nz2050_low" =
    "reg_cost_nz2050_low" %in% names(portfolio_p2_transition),
  "portfolio_p2_transition must contain reg_cost_nz2050_high" =
    "reg_cost_nz2050_high" %in% names(portfolio_p2_transition)
)

message(
  "Loaded portfolio_p2_physical: ", nrow(portfolio_p2_physical), " rows | ",
  "portfolio_p2_transition: ", nrow(portfolio_p2_transition), " rows"
)

# ---------------------------------------------------------------------------
# Extract worst-case physical delta: SSP5-8.5 x 2080 (one row per asset)
# ---------------------------------------------------------------------------
phys_worst <- portfolio_p2_physical |>
  dplyr::filter(scenario == "SSP585", horizon == "2080") |>
  dplyr::select(
    asset_id,
    composite_delta_ssp585_2080 = composite_delta,
    risk_tier_ssp585_2080       = risk_tier_fwd
  )

stopifnot(
  "SSP585 x 2080 filter must yield exactly 30 rows" = nrow(phys_worst) == 30L
)

message("Extracted worst-case physical delta (SSP5-8.5 x 2080): ", nrow(phys_worst), " assets")

# ---------------------------------------------------------------------------
# Compute combined score
# ---------------------------------------------------------------------------
portfolio_p2_combined <- portfolio_p2_transition |>

  # Join worst-case physical delta onto transition risk base table
  dplyr::left_join(phys_worst, by = "asset_id") |>

  dplyr::mutate(

    # Normalise physical delta to [0, 1] using min-max (minmax method)
    # phys_delta_norm = 0 for lowest-delta asset; 1 for highest-delta asset
    phys_delta_norm = normalise_to_01(composite_delta_ssp585_2080, method = "minmax"),

    # Transition cost mid-point (NZ2050 — most material for TCFD disclosure)
    trans_cost_mid  = (reg_cost_nz2050_low + reg_cost_nz2050_high) / 2,

    # Normalise transition cost mid-point to [0, 1] using min-max
    # trans_cost_norm = 0 for lowest-cost asset; 1 for highest-cost asset
    trans_cost_norm = normalise_to_01(trans_cost_mid, method = "minmax"),

    # Combined composite score — weighted sum (0.60 physical / 0.40 transition)
    # Physical weight 0.60 reflects primary narrative; transition weight 0.40 is additive. See methodology section.
    combined_score = COMBINED_WEIGHTS["physical"]   * phys_delta_norm +
                     COMBINED_WEIGHTS["transition"] * trans_cost_norm,

    # Classify combined tier using identical thresholds to Phase 1 and Plan 01
    combined_tier = classify_tier(combined_score)

  ) |>

  # Arrange highest combined risk first — drives TCFD report priority ordering
  dplyr::arrange(dplyr::desc(combined_score))

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
stopifnot(
  "must have 30 rows"                          = nrow(portfolio_p2_combined) == 30L,
  "combined_score must be in [0, 1]"           =
    all(portfolio_p2_combined$combined_score >= 0 & portfolio_p2_combined$combined_score <= 1),
  "combined_tier must have no NAs"             = all(!is.na(portfolio_p2_combined$combined_tier)),
  "combined_tier must have >= 2 distinct tiers" =
    length(unique(as.character(portfolio_p2_combined$combined_tier))) >= 2L
)

message("All validation checks passed.")

# ---------------------------------------------------------------------------
# Save output
# ---------------------------------------------------------------------------
saveRDS(
  portfolio_p2_combined,
  here::here("projects/02-tcfd-screener/data/portfolio_p2_combined.rds")
)

message("Saved: projects/02-tcfd-screener/data/portfolio_p2_combined.rds")

# ---------------------------------------------------------------------------
# Summary log
# ---------------------------------------------------------------------------
tier_counts <- table(as.character(portfolio_p2_combined$combined_tier))
message(
  "Combined tier distribution: ",
  paste(names(tier_counts), tier_counts, sep = "=", collapse = ", ")
)

top_asset <- portfolio_p2_combined[1, ]
message(
  "Highest combined risk: ",
  top_asset$name,
  " (combined_score = ", round(top_asset$combined_score, 3), ", tier = ", as.character(top_asset$combined_tier), ")"
)

message(
  "Output: ", nrow(portfolio_p2_combined), " rows x ", ncol(portfolio_p2_combined), " columns"
)
