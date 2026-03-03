# projects/01-multi-hazard/R/03_score_hev.R
# HEV (Hazard-Exposure-Vulnerability) scoring engine.
# Takes portfolio_hazards.rds and produces a fully decomposed scored portfolio.
#
# Methodology:
#   H (Hazard)       = mean(normalised flood, heat, wind scores)  [percentile normalisation]
#   E (Exposure)     = normalised asset value × sector multiplier [minmax normalisation]
#   V (Vulnerability)= sector-specific HAZUS-MH fragility coefficient
#
# Composite score: W_H * H + W_E * E + W_V * V  (default weights stored in DEFAULT_WEIGHTS)
#
# Reference: HAZUS-MH Technical Manual (FEMA) — occupancy type fragility curves
#            Sector multipliers approximated from HAZUS-MH occupancy classification (RES/COM/IND/GOV)

library(here)
library(dplyr)

source(here::here("shared/R/utils.R"))  # loads hazard_utils.R → normalise_to_01()

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

#' Default composite index weights (must sum to 1.0)
#' H = Hazard intensity component
#' E = Exposure (financial value × sector sensitivity)
#' V = Vulnerability (HAZUS-MH fragility coefficient)
DEFAULT_WEIGHTS <- c(H = 0.50, E = 0.25, V = 0.25)

stopifnot("DEFAULT_WEIGHTS must sum to 1" = abs(sum(DEFAULT_WEIGHTS) - 1) < 1e-10)

# Sector exposure multipliers — how directly financial value translates to physical exposure.
# Source: HAZUS-MH occupancy type logic (RES3=Real Estate, IND=Industrials, COM=Financial Services)
# "Real Estate"        — direct physical asset, full structural replacement exposure
# "Energy & Utilities" — industrial plant; high replacement cost relative to book value
# "Industrials"        — manufacturing; supply-chain disruption costs add to exposure
# "Financial Services" — office occupancy; lower direct physical replacement cost
SECTOR_EXPOSURE_MULTIPLIER <- c(
  "Real Estate"        = 1.00,
  "Energy & Utilities" = 0.90,
  "Industrials"        = 0.75,
  "Financial Services" = 0.60
)

# Sector fragility coefficients — fraction of asset value potentially damaged at full hazard intensity.
# Source: HAZUS-MH Technical Manual — approximate mean damage ratios at high intensity (Dmax)
#   RES/COM (Real Estate):        ~0.65 for residential/commercial at highest SFHA loading
#   IND1 (Energy/Utilities):      ~0.55 for industrial with engineered-to-code construction
#   IND2 (Industrials/Manuf.):    ~0.50 for manufacturing; partial hardening of process equipment
#   COM4/GOV1 (Financial Svcs):   ~0.30 for office buildings; upper-floor assets, lower direct risk
SECTOR_FRAGILITY <- c(
  "Real Estate"        = 0.65,
  "Energy & Utilities" = 0.55,
  "Industrials"        = 0.50,
  "Financial Services" = 0.30
)

# Risk tier thresholds — based on composite score boundaries (portfolio-relative quartile logic)
# Low:      [0.00, 0.30)  — below 30th percentile of a representative portfolio
# Medium:   [0.30, 0.55)  — 30th–55th percentile range
# High:     [0.55, 0.75)  — 55th–75th percentile range
# Critical: [0.75, 1.00]  — above 75th percentile (highest concentration of risk)
TIER_THRESHOLDS <- c(critical = 0.75, high = 0.55, medium = 0.30, low = 0.00)

# ---------------------------------------------------------------------------
# Load input data
# ---------------------------------------------------------------------------
portfolio_hazards <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_hazards.rds"))

stopifnot(
  "portfolio_hazards must have 30 rows"    = nrow(portfolio_hazards) == 30L,
  "flood_score_raw column required"        = "flood_score_raw" %in% names(portfolio_hazards),
  "heat_score_raw column required"         = "heat_score_raw"  %in% names(portfolio_hazards),
  "wind_score_raw column required"         = "wind_score_raw"  %in% names(portfolio_hazards),
  "sector column required"                 = "sector"          %in% names(portfolio_hazards),
  "asset_value_usd column required"        = "asset_value_usd" %in% names(portfolio_hazards)
)

message("Loaded portfolio_hazards: ", nrow(portfolio_hazards), " assets")

# ---------------------------------------------------------------------------
# H (Hazard) Score — percentile normalisation within portfolio
# ---------------------------------------------------------------------------
# Percentile method used: ranks each asset within the portfolio (robust to outliers).
# Each sub-hazard normalised independently, then averaged with equal 1/3 sub-weights.

H_flood <- normalise_to_01(portfolio_hazards$flood_score_raw, method = "percentile")
H_heat  <- normalise_to_01(portfolio_hazards$heat_score_raw,  method = "percentile")
H_wind  <- normalise_to_01(portfolio_hazards$wind_score_raw,  method = "percentile")
H_score <- (H_flood + H_heat + H_wind) / 3

# ---------------------------------------------------------------------------
# E (Exposure) Score — minmax normalised value × sector multiplier
# ---------------------------------------------------------------------------
# Linear (minmax) scale used for financial values — preserves proportionality.
# Sector multiplier adjusts exposure for occupancy-type physical sensitivity.

E_value  <- normalise_to_01(portfolio_hazards$asset_value_usd, method = "minmax")
E_sector <- SECTOR_EXPOSURE_MULTIPLIER[portfolio_hazards$sector]

# Guard against unknown sectors (should not occur with the 4-sector portfolio)
if (any(is.na(E_sector))) {
  unknown_sectors <- unique(portfolio_hazards$sector[is.na(E_sector)])
  stop("Unknown sectors in portfolio — no exposure multiplier defined: ",
       paste(unknown_sectors, collapse = ", "))
}

E_score_raw <- E_value * as.numeric(E_sector)
# Re-normalise to [0,1] after sector multiplication (ensures score stays in valid range)
E_score <- normalise_to_01(E_score_raw, method = "minmax")

# ---------------------------------------------------------------------------
# V (Vulnerability) Score — HAZUS-MH sector fragility coefficients
# ---------------------------------------------------------------------------
# V_coeff is already a 0-1 fraction (damage ratio at full intensity) — no normalisation needed.
# Values documented in SECTOR_FRAGILITY constant above with HAZUS-MH source attribution.

V_coeff <- as.numeric(SECTOR_FRAGILITY[portfolio_hazards$sector])

# Guard against unknown sectors
if (any(is.na(V_coeff))) {
  unknown_sectors <- unique(portfolio_hazards$sector[is.na(V_coeff)])
  stop("Unknown sectors in portfolio — no fragility coefficient defined: ",
       paste(unknown_sectors, collapse = ", "))
}

V_score <- V_coeff  # direct vulnerability score; already in [0,1]

# ---------------------------------------------------------------------------
# Composite Score — weighted linear combination
# ---------------------------------------------------------------------------
# Weights from DEFAULT_WEIGHTS: H=0.50 (hazard dominates), E=0.25, V=0.25
# Note: compute_composite_index() in hazard_utils.R is designed for SpatRaster inputs;
#       for data frame pipeline, weights applied manually here (same mathematical result).

W_H <- DEFAULT_WEIGHTS["H"]
W_E <- DEFAULT_WEIGHTS["E"]
W_V <- DEFAULT_WEIGHTS["V"]

composite_score <- W_H * H_score + W_E * E_score + W_V * V_score

# ---------------------------------------------------------------------------
# Risk Tier Classification
# ---------------------------------------------------------------------------
# Thresholds documented in TIER_THRESHOLDS constant above.
# factor() with explicit levels enforces ordered tier comparison in visualisations.

risk_tier <- dplyr::case_when(
  composite_score >= TIER_THRESHOLDS["critical"] ~ "critical",
  composite_score >= TIER_THRESHOLDS["high"]     ~ "high",
  composite_score >= TIER_THRESHOLDS["medium"]   ~ "medium",
  TRUE                                            ~ "low"
) |> factor(levels = c("low", "medium", "high", "critical"))

# ---------------------------------------------------------------------------
# Assemble scored portfolio
# ---------------------------------------------------------------------------
portfolio_scored <- portfolio_hazards |>
  dplyr::mutate(
    # H sub-scores
    H_flood         = H_flood,
    H_heat          = H_heat,
    H_wind          = H_wind,
    H_score         = H_score,
    # E sub-scores
    E_value         = E_value,
    E_sector        = as.numeric(SECTOR_EXPOSURE_MULTIPLIER[sector]),
    E_score         = E_score,
    # V sub-scores
    V_coeff         = V_coeff,
    V_score         = V_score,
    # Composite
    composite_score = as.numeric(composite_score),
    risk_tier       = risk_tier
  )

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
stopifnot(
  "portfolio_scored must have 30 rows"          = nrow(portfolio_scored) == 30L,
  "H_score must be in [0,1]"                    = all(portfolio_scored$H_score >= 0 & portfolio_scored$H_score <= 1),
  "E_score must be in [0,1]"                    = all(portfolio_scored$E_score >= 0 & portfolio_scored$E_score <= 1),
  "V_score must be in [0,1]"                    = all(portfolio_scored$V_score >= 0 & portfolio_scored$V_score <= 1),
  "composite_score must be in [0,1]"            = all(portfolio_scored$composite_score >= 0 & portfolio_scored$composite_score <= 1),
  "risk_tier must be a factor"                  = is.factor(portfolio_scored$risk_tier),
  "risk_tier levels must match specification"   = identical(levels(portfolio_scored$risk_tier), c("low", "medium", "high", "critical")),
  "weights must sum to 1"                       = abs(sum(DEFAULT_WEIGHTS) - 1) < 1e-10,
  "composite decomposition identity"            = all(abs(
    (DEFAULT_WEIGHTS["H"] * portfolio_scored$H_score +
     DEFAULT_WEIGHTS["E"] * portfolio_scored$E_score +
     DEFAULT_WEIGHTS["V"] * portfolio_scored$V_score) -
     portfolio_scored$composite_score
  ) < 1e-10),
  "at least 3 risk tiers populated"             = length(unique(as.character(portfolio_scored$risk_tier))) >= 3L
)

# ---------------------------------------------------------------------------
# Save output
# ---------------------------------------------------------------------------
saveRDS(portfolio_scored, here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

# Summary message
tier_counts <- table(portfolio_scored$risk_tier)
message(
  "Scoring complete. Risk tier distribution: ",
  paste(names(tier_counts), tier_counts, sep = "=", collapse = ", ")
)
message("Composite score range: [",
        round(min(portfolio_scored$composite_score), 3), ", ",
        round(max(portfolio_scored$composite_score), 3), "]")
message("Saved: ", here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))
