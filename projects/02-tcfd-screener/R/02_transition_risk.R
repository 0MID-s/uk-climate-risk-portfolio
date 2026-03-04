# projects/02-tcfd-screener/R/02_transition_risk.R
# Transition Risk Module — Phase 2 TCFD Screener
#
# Purpose:
#   Applies sector-level carbon intensity proxies and IEA/NGFS carbon price
#   pathways to compute indicative regulatory cost ranges per asset under two
#   climate policy scenarios:
#     - Net Zero 2050 (NZ2050): IEA Net Zero Roadmap 2023, advanced economies
#     - Current Policies (CP):  Indicative regulatory baseline
#
#   Outputs a binary stranded asset flag for Energy & Utilities assets with
#   elevated physical risk (H_score > 0.60).
#
# References:
#   IEA World Energy Outlook 2023 — Net Zero by 2050 carbon price trajectory
#   NGFS Phase IV scenarios — Current Policies baseline pricing
#   IPCC AR6 WGIII Ch.13 — Sector CO2 intensity proxies (tCO2e / $M asset value)

library(here)
library(dplyr)
library(scales)

source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# Constants
# ---------------------------------------------------------------------------

# SECTOR_CO2_INTENSITY — tCO2e per $M asset value per year (sector-level proxies)
#
# Source: IPCC AR6 WGIII, IEA Energy Technology Perspectives 2023,
#         GHG Protocol Scope 1+2 intensity benchmarks by sector
#
# Energy & Utilities:  Direct combustion, refinery operations (Scope 1 dominant)
# Industrials:         Manufacturing, distribution (Scope 1+2 mixed)
# Real Estate:         Operational energy, embodied carbon (Scope 2 dominant)
# Financial Services:  Office operations, data centres (Scope 2 dominant)
SECTOR_CO2_INTENSITY <- c(
  "Energy & Utilities" = 85,   # tCO2e / $M asset value / yr
  "Industrials"        = 45,   # tCO2e / $M asset value / yr
  "Real Estate"        = 15,   # tCO2e / $M asset value / yr
  "Financial Services" = 8     # tCO2e / $M asset value / yr
)

# CARBON_PRICES — USD/tCO2 by pathway and horizon
#
# NZ2050: IEA Net Zero Roadmap 2023, advanced economies
#   2030 = $130/tCO2 (near-term policy ramp-up)
#   2050 = $250/tCO2 (full decarbonisation premium)
#
# CP: Current Policies — indicative regulatory baseline (no significant new policy)
#   2030 = $35/tCO2  (continuation of existing mechanisms)
#   2050 = $50/tCO2  (modest tightening under status quo)
CARBON_PRICES <- list(
  NZ2050 = c("2030" = 130, "2050" = 250),
  CP     = c("2030" = 35,  "2050" = 50)
)

# STRANDED ASSET criteria — Energy & Utilities with high physical risk
STRANDED_THRESHOLD_SECTOR  <- "Energy & Utilities"
STRANDED_THRESHOLD_H_SCORE <- 0.60

# ---------------------------------------------------------------------------
# Load Phase 1 data — H_score and sector for 30 assets
# ---------------------------------------------------------------------------
portfolio_scored <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

stopifnot(
  "portfolio_scored must have 30 rows"          = nrow(portfolio_scored) == 30L,
  "H_score column required"                     = "H_score"         %in% names(portfolio_scored),
  "sector column required"                      = "sector"          %in% names(portfolio_scored),
  "asset_id column required"                    = "asset_id"        %in% names(portfolio_scored),
  "asset_value_usd column required"             = "asset_value_usd" %in% names(portfolio_scored)
)

message("Loaded portfolio_scored: ", nrow(portfolio_scored), " assets")

# ---------------------------------------------------------------------------
# Compute transition risk
# ---------------------------------------------------------------------------
portfolio_p2_transition <- portfolio_scored |>
  dplyr::mutate(

    # Sector CO2 intensity (tCO2e / $M asset value / year)
    co2_intensity = as.numeric(SECTOR_CO2_INTENSITY[sector])

  )

# Guard: fail fast if any sector has no CO2 intensity mapping
if (any(is.na(portfolio_p2_transition$co2_intensity))) {
  unknown_sectors <- unique(portfolio_p2_transition$sector[is.na(portfolio_p2_transition$co2_intensity)])
  stop("Unknown sectors with no CO2 intensity defined: ", paste(unknown_sectors, collapse = ", "))
}

portfolio_p2_transition <- portfolio_p2_transition |>
  dplyr::mutate(

    # Annual CO2 emissions proxy (tonnes CO2e per year)
    annual_co2_tonnes = co2_intensity * (asset_value_usd / 1e6),

    # --- NZ2050 pathway regulatory cost range ---
    # Low:  2030 price * 0.8  (downside — policy lag, exemptions)
    # High: 2050 price * 1.2  (upside  — full policy implementation)
    reg_cost_nz2050_low  = annual_co2_tonnes * CARBON_PRICES$NZ2050["2030"] * 0.8,
    reg_cost_nz2050_high = annual_co2_tonnes * CARBON_PRICES$NZ2050["2050"] * 1.2,

    # --- Current Policies pathway regulatory cost range ---
    reg_cost_cp_low  = annual_co2_tonnes * CARBON_PRICES$CP["2030"] * 0.8,
    reg_cost_cp_high = annual_co2_tonnes * CARBON_PRICES$CP["2050"] * 1.2,

    # Stranded asset flag: Energy & Utilities + high physical risk
    # Rationale: Assets facing both physical and transition risk are most exposed
    #            to stranded asset risk under accelerated decarbonisation
    stranded_flag = (sector == STRANDED_THRESHOLD_SECTOR) & (H_score > STRANDED_THRESHOLD_H_SCORE),

    # Transition cost label — NZ2050 pathway (most material for TCFD disclosure)
    # Format: "$X.XM \u2013 $Y.YM additional annual cost"
    # Uses en-dash (\u2013) per ISO/TCFD formatting conventions (NOT hyphen)
    transition_cost_label = paste0(
      scales::label_number(scale = 1e-6, suffix = "M", accuracy = 0.1)(reg_cost_nz2050_low),
      " \u2013 ",
      scales::label_number(scale = 1e-6, suffix = "M", accuracy = 0.1)(reg_cost_nz2050_high),
      " additional annual cost"
    )

  )

# ---------------------------------------------------------------------------
# Cost ceiling check (warning — not error)
# TCFD framing: any estimate > $100M/yr should be noted as sector-level indicative
# ---------------------------------------------------------------------------
high_cost_assets <- dplyr::filter(portfolio_p2_transition, reg_cost_nz2050_high > 100e6)
if (nrow(high_cost_assets) > 0) {
  warning(
    "Assets exceeding $100M/yr NZ2050 regulatory cost: ",
    paste(high_cost_assets$name, collapse = ", "),
    " \u2014 framed as indicative, sector-level estimates in report"
  )
}

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
stopifnot(
  "must have 30 rows"                           = nrow(portfolio_p2_transition) == 30L,
  "co2_intensity must not have NAs"             = all(!is.na(portfolio_p2_transition$co2_intensity)),
  "reg_cost_nz2050_low must be > 0"             = all(portfolio_p2_transition$reg_cost_nz2050_low > 0),
  "low < high (NZ2050 range must be ordered)"   =
    all(portfolio_p2_transition$reg_cost_nz2050_low < portfolio_p2_transition$reg_cost_nz2050_high),
  "at least 1 stranded asset"                   = sum(portfolio_p2_transition$stranded_flag) >= 1L,
  "cost labels must be non-trivial (>5 chars)"  = all(nchar(portfolio_p2_transition$transition_cost_label) > 5)
)

message("All validation checks passed.")

# ---------------------------------------------------------------------------
# Save output
# ---------------------------------------------------------------------------
saveRDS(
  portfolio_p2_transition,
  here::here("projects/02-tcfd-screener/data/portfolio_p2_transition.rds")
)

message("Saved: projects/02-tcfd-screener/data/portfolio_p2_transition.rds")

# ---------------------------------------------------------------------------
# Summary log
# ---------------------------------------------------------------------------
message(
  "Transition risk complete: ",
  sum(portfolio_p2_transition$stranded_flag),
  " stranded assets flagged"
)
message(
  "NZ2050 cost range: $",
  round(min(portfolio_p2_transition$reg_cost_nz2050_low)  / 1e6, 1),
  "M to $",
  round(max(portfolio_p2_transition$reg_cost_nz2050_high) / 1e6, 1),
  "M per asset"
)

# Distribution of stranded assets by name (for TCFD narrative)
if (sum(portfolio_p2_transition$stranded_flag) > 0) {
  stranded_names <- portfolio_p2_transition$name[portfolio_p2_transition$stranded_flag]
  message("Stranded assets: ", paste(stranded_names, collapse = ", "))
}
