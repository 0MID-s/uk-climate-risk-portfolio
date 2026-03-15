# =============================================================================
# Meridian Bank plc — CBES Climate Stress Test: Analytical Engine
# =============================================================================
# Purpose: Build synthetic loan book, apply NGFS transmission chain, cache results
# Pattern: All computation here; report.qmd reads only from data/loan_book.rds
# Run via: Rscript loan_book_data.R
# =============================================================================

# ── Section 1: Working directory and libraries ────────────────────────────────

if (interactive()) {
  tryCatch(
    setwd(dirname(rstudioapi::getActiveDocumentContext()$path)),
    error = function(e) message("rstudioapi unavailable — using current wd")
  )
} else {
  script_dir <- "C:/Users/Admin/Desktop/Claude Codes/projects/project-2-stress-test"
  if (dir.exists(script_dir)) setwd(script_dir)
}

source("renv/activate.R")

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(purrr)
  library(readr)
  library(scales)
})

cat("== Meridian Bank CBES Stress Test: Data Engine ==\n")
cat("Working directory:", getwd(), "\n\n")

# ── Section 2: Bank identity ──────────────────────────────────────────────────

BANK_NAME  <- "Meridian Bank plc"
CET1_START <- 14.2   # % — mid-tier UK bank (PRA effective minimum ~8–10%)
RWA_TOTAL  <- 8500   # £m total risk-weighted assets

cat("Bank:", BANK_NAME, "\n")
cat("CET1 starting ratio:", CET1_START, "%\n")
cat("Total RWA: £", RWA_TOTAL, "m\n\n")

# ── Section 3: Loan book construction (70 loans) ─────────────────────────────
# Deliberate concentration in flood/carbon-exposed sectors and regions
# Infrastructure heavy in Thames Estuary and Humber — both high flood risk zones
# CRE concentrated in London and Thames Estuary — UKCP18 coastal/pluvial exposure

set.seed(42)  # reproducibility

loan_book <- tibble::tribble(
  ~loan_id, ~borrower,                                          ~loan_type,  ~sector,           ~uk_region,        ~exposure_gbpm, ~ltv_ratio, ~collateral_type,

  # ── Infrastructure: 18 loans ── ~£3,240m ── Thames Estuary + Humber ──────────
  "INF-001", "Thames Estuary Port Authority",                   "Corporate", "Infrastructure",  "Thames Estuary",  220.0, 0.58, "Physical Asset",
  "INF-002", "Humber Energy Network plc",                       "Corporate", "Infrastructure",  "Humber",          195.0, 0.60, "Physical Asset",
  "INF-003", "Thames Gateway Power Distribution Ltd",           "Corporate", "Infrastructure",  "Thames Estuary",  185.0, 0.57, "Physical Asset",
  "INF-004", "Northern Estuary Rail Infrastructure Ltd",        "Corporate", "Infrastructure",  "Humber",          170.0, 0.62, "Physical Asset",
  "INF-005", "Humber Bridge Maintenance & Operations Ltd",      "Corporate", "Infrastructure",  "Humber",          160.0, 0.59, "Physical Asset",
  "INF-006", "Thames Tidal Barrier Consortium",                 "Corporate", "Infrastructure",  "Thames Estuary",  195.0, 0.55, "Physical Asset",
  "INF-007", "East Yorkshire Energy Substation Holdings Ltd",   "Corporate", "Infrastructure",  "Humber",          145.0, 0.61, "Physical Asset",
  "INF-008", "Port of Tilbury Infrastructure Fund",             "Corporate", "Infrastructure",  "Thames Estuary",  180.0, 0.63, "Physical Asset",
  "INF-009", "Grimsby Renewable Energy Terminal Ltd",           "Corporate", "Infrastructure",  "Humber",          165.0, 0.60, "Physical Asset",
  "INF-010", "South Essex Road Network Holdings plc",           "Corporate", "Infrastructure",  "Thames Estuary",  150.0, 0.57, "Physical Asset",
  "INF-011", "Humber Offshore Wind Grid Connection Ltd",        "Corporate", "Infrastructure",  "Humber",          175.0, 0.58, "Physical Asset",
  "INF-012", "Dartford Crossing Infrastructure Fund",           "Corporate", "Infrastructure",  "Thames Estuary",  140.0, 0.64, "Physical Asset",
  "INF-013", "Hull Port Logistics Infrastructure plc",          "Corporate", "Infrastructure",  "Humber",          155.0, 0.62, "Physical Asset",
  "INF-014", "Thames Estuary Water Authority",                  "Corporate", "Infrastructure",  "Thames Estuary",  135.0, 0.56, "Physical Asset",
  "INF-015", "Yorkshire Energy Networks Holdings Ltd",          "Corporate", "Infrastructure",  "Humber",          150.0, 0.60, "Physical Asset",
  "INF-016", "Canvey Island Industrial Energy Grid",            "Corporate", "Infrastructure",  "Thames Estuary",  130.0, 0.59, "Physical Asset",
  "INF-017", "Humber Deep Water Jetty Ltd",                     "Corporate", "Infrastructure",  "Humber",          145.0, 0.63, "Physical Asset",
  "INF-018", "Gravesend Road & Rail Interchange Ltd",           "Corporate", "Infrastructure",  "Thames Estuary",  140.0, 0.58, "Physical Asset",
  "INF-019", "Humber Estuary Sea Wall Maintenance Ltd",         "Corporate", "Infrastructure",  "Humber",          135.0, 0.61, "Physical Asset",
  "INF-020", "Thames Estuary Flood Defence Operations Ltd",     "Corporate", "Infrastructure",  "Thames Estuary",  125.0, 0.59, "Physical Asset",
  "INF-021", "South Yorkshire Electricity Network Holdings",    "Corporate", "Infrastructure",  "Humber",          130.0, 0.62, "Physical Asset",
  "INF-022", "East Riding Water Treatment Infrastructure Ltd",  "Corporate", "Infrastructure",  "Humber",          120.0, 0.60, "Physical Asset",
  "INF-023", "Canvey Island Seawall & Drainage Systems Ltd",    "Corporate", "Infrastructure",  "Thames Estuary",  115.0, 0.57, "Physical Asset",

  # ── Energy: 14 loans ── ~£2,700m ── North Sea coast, Yorkshire, South East ──
  "ENE-001", "Humber Gas Storage Terminal plc",                 "Corporate", "Energy",          "Humber",          230.0, 0.68, "Physical Asset",
  "ENE-002", "Teesside Carbon Capture & Storage Ltd",           "Corporate", "Energy",          "North East",      210.0, 0.65, "Physical Asset",
  "ENE-003", "Yorkshire Refinery Complex Ltd",                  "Corporate", "Energy",          "Humber",          200.0, 0.70, "Physical Asset",
  "ENE-004", "South Humber Wind Terminal Ltd",                  "Corporate", "Energy",          "Humber",          185.0, 0.62, "Physical Asset",
  "ENE-005", "Canvey Island LNG Storage Holdings",              "Corporate", "Energy",          "Thames Estuary",  225.0, 0.72, "Physical Asset",
  "ENE-006", "North Sea Oil Pipeline Services Ltd",             "Corporate", "Energy",          "North East",      195.0, 0.67, "Physical Asset",
  "ENE-007", "East Riding Biomass Energy Plant Ltd",            "Corporate", "Energy",          "Humber",          175.0, 0.69, "Physical Asset",
  "ENE-008", "Medway Refinery Operations plc",                  "Corporate", "Energy",          "South East",      205.0, 0.71, "Physical Asset",
  "ENE-009", "Saltend Chemicals & Energy Park Ltd",             "Corporate", "Energy",          "Humber",          180.0, 0.63, "Physical Asset",
  "ENE-010", "Thames Estuary Power Generation plc",             "Corporate", "Energy",          "Thames Estuary",  195.0, 0.66, "Physical Asset",
  "ENE-011", "Immingham Oil Terminal Holdings Ltd",             "Corporate", "Energy",          "Humber",          165.0, 0.70, "Physical Asset",
  "ENE-012", "Yorkshire Gas Distribution Network Ltd",          "Corporate", "Energy",          "Humber",          155.0, 0.64, "Physical Asset",
  "ENE-013", "Fawley Refinery Support Services Ltd",            "Corporate", "Energy",          "South East",      185.0, 0.73, "Physical Asset",
  "ENE-014", "North East Gas Storage & Distribution plc",      "Corporate", "Energy",          "North East",      195.0, 0.68, "Physical Asset",

  # ── Industrial: 10 loans ── ~£1,620m ── Midlands, North West ──────────────
  "IND-001", "Coventry Automotive Manufacturing Holdings Ltd",  "Corporate", "Industrial",      "Midlands",        175.0, 0.67, "Physical Asset",
  "IND-002", "Manchester Industrial Estate Holdings plc",       "Corporate", "Industrial",      "North West",      185.0, 0.70, "Physical Asset",
  "IND-003", "West Midlands Warehousing & Logistics Ltd",       "Corporate", "Industrial",      "Midlands",        165.0, 0.68, "Physical Asset",
  "IND-004", "Merseyside Chemical Processing Ltd",              "Corporate", "Industrial",      "North West",      155.0, 0.72, "Physical Asset",
  "IND-005", "Birmingham Metal Fabrication Group plc",          "Corporate", "Industrial",      "Midlands",        160.0, 0.65, "Physical Asset",
  "IND-006", "Lancashire Aerospace Components Ltd",             "Corporate", "Industrial",      "North West",      175.0, 0.71, "Physical Asset",
  "IND-007", "East Midlands Distribution Centre Fund",          "Corporate", "Industrial",      "Midlands",        145.0, 0.69, "Physical Asset",
  "IND-008", "Trafford Park Manufacturing Holdings Ltd",        "Corporate", "Industrial",      "North West",      195.0, 0.73, "Physical Asset",
  "IND-009", "Solihull Advanced Manufacturing Campus Ltd",      "Corporate", "Industrial",      "Midlands",        140.0, 0.66, "Physical Asset",
  "IND-010", "Salford Media & Technology Industrial Park",      "Corporate", "Industrial",      "North West",      125.0, 0.74, "Physical Asset",

  # ── CRE: 18 loans ── ~£2,160m ── London, Thames Estuary, South East ─────────
  "CRE-001", "Canary Wharf Office Park Holdings Ltd",           "CRE",       "CRE",             "London",          175.0, 0.70, "Property",
  "CRE-002", "Meridian Logistics Park — Dartford",              "CRE",       "CRE",             "Thames Estuary",  145.0, 0.72, "Property",
  "CRE-003", "Stratford International Business Centre Ltd",     "CRE",       "CRE",             "London",          165.0, 0.68, "Property",
  "CRE-004", "Thames Gateway Retail Park Fund",                 "CRE",       "CRE",             "Thames Estuary",  130.0, 0.75, "Property",
  "CRE-005", "Ebbsfleet Valley Commercial Estate Ltd",          "CRE",       "CRE",             "Thames Estuary",  125.0, 0.76, "Property",
  "CRE-006", "Docklands South Office Complex Holdings",         "CRE",       "CRE",             "London",          155.0, 0.71, "Property",
  "CRE-007", "Basildon Commercial Park Holdings plc",           "CRE",       "CRE",             "Thames Estuary",  120.0, 0.73, "Property",
  "CRE-008", "Bluewater Retail Logistics Hub Ltd",              "CRE",       "CRE",             "South East",      135.0, 0.74, "Property",
  "CRE-009", "Greenwich Peninsula Business Park Ltd",           "CRE",       "CRE",             "London",          145.0, 0.69, "Property",
  "CRE-010", "Lakeside Commercial Centre Holdings Ltd",         "CRE",       "CRE",             "Thames Estuary",  115.0, 0.77, "Property",
  "CRE-011", "Crawley Enterprise Zone Office Fund",             "CRE",       "CRE",             "South East",      125.0, 0.75, "Property",
  "CRE-012", "Thurrock Commercial Estate Holdings Ltd",         "CRE",       "CRE",             "Thames Estuary",  110.0, 0.78, "Property",
  "CRE-013", "East London Logistics Hub Fund",                  "CRE",       "CRE",             "London",          140.0, 0.72, "Property",
  "CRE-014", "Medway City Estate Ltd",                          "CRE",       "CRE",             "South East",      120.0, 0.76, "Property",
  "CRE-015", "Tilbury Docks Commercial Park Ltd",               "CRE",       "CRE",             "Thames Estuary",  105.0, 0.79, "Property",
  "CRE-016", "Newham Riverside Office Complex Ltd",             "CRE",       "CRE",             "London",          130.0, 0.73, "Property",
  "CRE-017", "Chatham Maritime Business Park Ltd",              "CRE",       "CRE",             "South East",      115.0, 0.77, "Property",
  "CRE-018", "Purfleet Commercial Estate Holdings Ltd",         "CRE",       "CRE",             "Thames Estuary",  100.0, 0.80, "Property",
  "CRE-019", "Woolwich Arsenal Quarter Business Park Ltd",     "CRE",       "CRE",             "London",           95.0, 0.78, "Property",
  "CRE-020", "Rainham Commercial & Logistics Estate Ltd",      "CRE",       "CRE",             "Thames Estuary",   90.0, 0.79, "Property",
  "CRE-021", "Rochester Waterfront Office Development Ltd",    "CRE",       "CRE",             "South East",       85.0, 0.77, "Property",
  "CRE-022", "Erith Riverside Business Park Holdings Ltd",     "CRE",       "CRE",             "Thames Estuary",   80.0, 0.80, "Property",
  "CRE-023", "Gravesend Riverside Mixed-Use Estate Ltd",       "CRE",       "CRE",             "Thames Estuary",   75.0, 0.79, "Property"
)

# Validation: row count and total exposure
stopifnot(
  "Loan book must have exactly 70 rows" = nrow(loan_book) == 70,
  "Total exposure must be within range (10,000–11,500 GBPm)" =
    sum(loan_book$exposure_gbpm) >= 10000 & sum(loan_book$exposure_gbpm) <= 11500
)

cat("Loan book: ", nrow(loan_book), " loans, total exposure £",
    round(sum(loan_book$exposure_gbpm), 0), "m\n\n", sep = "")

# ── Section 4: Sector parameter tables ───────────────────────────────────────
# Parameters calibrated to BoE CBES 2022 and NGFS Phase 3 transmission factors
# pd_base: approximate sector-level baseline PD (consistent with IMF GFSR estimates)
# phys_sensitivity: % collateral value loss per 1% increase in physical hazard multiplier
# transition_pd_mult: PD uplift sensitivity to carbon price (per $100/tCO2)
# rwa_weight: relative risk weight (Basel III-inspired, stylised)

SECTOR_PARAMS <- tibble(
  sector             = c("Infrastructure", "Energy", "Industrial", "CRE"),
  pd_base            = c(0.012, 0.018, 0.020, 0.025),
  lgd                = c(0.30,  0.40,  0.35,  0.45),
  # phys_sensitivity: collateral value loss fraction per unit excess hazard intensity
  phys_sensitivity   = c(0.08,  0.10,  0.07,  0.12),
  # phys_pd_coeff: PD amplification factor — physical hazard multiplier to PD sensitivity
  # Calibrated so Hot House 2050 produces 3–5pp CET1 drawdown (BoE CBES 2022 anchor)
  # Higher for energy/CRE (more stranded/flood-exposed); lower for infrastructure (resilient assets)
  phys_pd_coeff      = c(5.50,  7.00,  6.00,  8.50),
  # transition_pd_mult: PD sensitivity to carbon price (per $100/tCO2 normalised)
  transition_pd_mult = c(0.10,  0.35,  0.25,  0.15),
  rwa_weight         = c(0.75,  1.00,  0.85,  1.00)
)

# Join sector params onto loan book
loan_book <- loan_book %>%
  left_join(SECTOR_PARAMS, by = "sector")

cat("Sector parameters joined. Sectors:\n")
print(SECTOR_PARAMS %>% select(sector, pd_base, lgd, phys_sensitivity))
cat("\n")

# ── Section 5: NGFS scenario parameters (9 rows: 3 scenarios × 3 horizons) ───
# Source: NGFS Phase 3 (2022) representative pathways; BoE CBES 2022 scenario design
# carbon_price_usd: central carbon price estimate (USD/tCO2)
# phys_hazard_mult: multiplicative increase in physical hazard intensity vs 2024 baseline
#   — calibrated to UKCP18 RCP8.5 flood frequency for Hot House; RCP4.5 for Orderly
# gdp_drag_pp: cumulative GDP drag in percentage points vs baseline (transition + physical)

ngfs_params <- tibble(
  scenario         = rep(c("Orderly", "Disorderly", "Hot House"), each = 3),
  horizon          = rep(c(2030L, 2040L, 2050L), 3),
  carbon_price_usd = c(80,  180,  350,    30,  80,  500,    15,  20,  25),
  phys_hazard_mult = c(1.05, 1.10, 1.15,  1.08, 1.18, 1.30,  1.15, 1.35, 1.55),
  gdp_drag_pp      = c(0.1,  0.2,  0.3,   0.3,  0.6,  1.0,   0.5,  1.2,  2.5)
)

dir.create("data", showWarnings = FALSE)
write_csv(ngfs_params, "data/ngfs_params.csv")
cat("NGFS parameters (9 rows):\n")
print(ngfs_params)
cat("\n")

# ── Section 6: Transmission chain — 70 loans × 3 scenarios × 3 horizons ──────
# Full CBES transmission chain (BoE 2022 Figure 3.1 structure):
#   Physical hazard → Collateral impairment → Stressed LTV
#   → PD uplift (physical + transition channels) → ECL → CET1 drawdown

scenario_grid <- tidyr::crossing(loan_book, ngfs_params)

stopifnot("scenario_grid must have 630 rows" = nrow(scenario_grid) == 630)
cat("Scenario grid: ", nrow(scenario_grid), " rows (70 loans × 3 scenarios × 3 horizons)\n\n", sep = "")

scenario_grid <- scenario_grid %>%
  mutate(
    # ── Step 1: Physical hazard → Collateral impairment ──────────────────
    # Collateral value loss = sector's physical sensitivity × excess hazard intensity
    # phys_hazard_mult of 1.0 = no change; 1.55 = 55% increase in hazard intensity
    collateral_impairment = phys_sensitivity * (phys_hazard_mult - 1),

    # ── Step 2: Collateral impairment → Stressed LTV ─────────────────────
    # Guard: denominator floored at 0.10 to prevent Inf; LTV capped at 2.0
    ltv_stressed     = pmin(ltv_ratio / pmax(1 - collateral_impairment, 0.10), 2.0),
    ltv_breach       = ltv_stressed > 0.80,
    ltv_stressed_ratio = ltv_stressed / ltv_ratio,  # how much LTV has deteriorated

    # ── Step 3: PD uplift — two channels: transition + physical ──────────
    # Transition channel: carbon price sensitivity (normalised to $100/tCO2)
    # Physical channel: direct PD amplification from physical hazard intensity
    #   phys_pd_coeff captures nonlinear PD response to physical exposure
    #   (BoE CBES: physical hazard raises PD through asset impairment, refinancing stress,
    #   and business interruption; coefficient 5–9 reflects severe exposure sectors)
    carbon_price_norm = carbon_price_usd / 100,
    pd_transition     = pd_base * transition_pd_mult * carbon_price_norm,
    pd_physical       = pd_base * phys_pd_coeff * (phys_hazard_mult - 1),
    pd_stressed       = pmin(pd_base + pd_transition + pd_physical, 0.50),
    pd_uplift         = pd_stressed - pd_base,

    # ── Step 4: ECL calculation ───────────────────────────────────────────
    # ECL = PD × LGD × EAD (simplified, no maturity adjustment)
    ead_gbpm     = exposure_gbpm,
    ecl_base     = pd_base    * lgd * ead_gbpm,
    ecl_stressed = pd_stressed * lgd * ead_gbpm,
    ecl_increase = ecl_stressed - ecl_base
  )

# Safety checks
stopifnot(
  "No Inf in ltv_stressed"  = !any(is.infinite(scenario_grid$ltv_stressed)),
  "No NaN in ltv_stressed"  = !any(is.nan(scenario_grid$ltv_stressed)),
  "No negative ecl_increase" = !any(scenario_grid$ecl_increase < -0.001)
)
cat("Transmission chain computed. LTV stability guard: PASS\n\n")

# ── Step 5: CET1 drawdown (portfolio level per scenario × horizon) ────────────

cet1_results <- scenario_grid %>%
  group_by(scenario, horizon) %>%
  summarise(
    total_ecl_increase_gbpm = sum(ecl_increase),
    total_exposure_gbpm     = sum(exposure_gbpm),
    avg_pd_stressed         = weighted.mean(pd_stressed, exposure_gbpm),
    total_ecl_base_gbpm     = sum(ecl_base),
    .groups = "drop"
  ) %>%
  mutate(
    cet1_drawdown_pp = (total_ecl_increase_gbpm / RWA_TOTAL) * 100,
    cet1_ratio       = CET1_START - cet1_drawdown_pp,
    scenario         = factor(scenario, levels = c("Orderly", "Disorderly", "Hot House"))
  )

cat("CET1 results:\n")
print(cet1_results %>% select(scenario, horizon, cet1_drawdown_pp, cet1_ratio) %>% arrange(scenario, horizon))
cat("\n")

# ── Calibration assertion — BoE CBES 2022 consistency check ──────────────────
# BoE CBES 2022 published aggregate: sector-avg CET1 drawdown ~4pp under Hot House 2050
# Orderly transition is lower cost — 1–2.5pp range consistent with published findings

hh_2050_drawdown  <- cet1_results %>% filter(scenario == "Hot House",  horizon == 2050) %>% pull(cet1_drawdown_pp)
ord_2050_drawdown <- cet1_results %>% filter(scenario == "Orderly",    horizon == 2050) %>% pull(cet1_drawdown_pp)
dis_2050_drawdown <- cet1_results %>% filter(scenario == "Disorderly", horizon == 2050) %>% pull(cet1_drawdown_pp)

cat("Calibration check:\n")
cat("  Hot House 2050 CET1 drawdown:  ", round(hh_2050_drawdown,  2), "pp (target: 3.0–5.5pp)\n")
cat("  Orderly 2050 CET1 drawdown:    ", round(ord_2050_drawdown, 2), "pp (target: 1.0–2.5pp)\n")
cat("  Disorderly 2050 CET1 drawdown: ", round(dis_2050_drawdown, 2), "pp\n\n")

stopifnot(
  "Hot House 2050 CET1 drawdown must be 3.0–5.5pp (BoE CBES consistency)" =
    hh_2050_drawdown >= 3.0 & hh_2050_drawdown <= 5.5,
  "Orderly 2050 CET1 drawdown must be 1.0–2.5pp" =
    ord_2050_drawdown >= 1.0 & ord_2050_drawdown <= 2.5,
  "No Inf in ltv_stressed" = !any(is.infinite(scenario_grid$ltv_stressed)),
  "Row count check: 70 × 3 × 3 = 630" = nrow(scenario_grid) == nrow(loan_book) * 3 * 3
)

cat("Calibration assertions: PASS\n\n")

# ── Section 7: Transmission waterfall data ────────────────────────────────────
# Per-scenario summary for Plotly waterfall chart — shows CET1 change at each step

step_summary <- scenario_grid %>%
  group_by(scenario, horizon) %>%
  summarise(
    step_phys_coll = -mean(collateral_impairment) * 100,
    step_ltv_det   = -mean((ltv_stressed_ratio - 1) * 0.5) * 100,
    step_pd_uplift = -mean(pd_uplift * lgd) * 100,
    step_ecl_incr  = -(sum(ecl_increase) / RWA_TOTAL) * 100,
    .groups        = "drop"
  )

transmission <- cet1_results %>%
  left_join(step_summary, by = c("scenario", "horizon"))

cat("Transmission waterfall data: ", nrow(transmission), " rows\n\n", sep = "")

# ── Section 8: Sensitivity sweep ─────────────────────────────────────────────
# Vary four parameters ±20–50% from central; hold others at central
# Compute CET1 drawdown range under Hot House 2050

# Central NGFS params for Hot House 2050
hh_2050_params <- ngfs_params %>%
  filter(scenario == "Hot House", horizon == 2050)

hh_base_carbon  <- hh_2050_params$carbon_price_usd
hh_base_phys    <- hh_2050_params$phys_hazard_mult

sensitivity_params <- list(
  carbon_price   = c(0.50, 1.00, 1.50),
  phys_mult      = c(0.80, 1.00, 1.20),
  lgd_factor     = c(0.85, 1.00, 1.15),
  pd_base_factor = c(0.75, 1.00, 1.25)
)

compute_hh2050_cet1 <- function(carbon_mult = 1, phys_mult = 1,
                                lgd_factor = 1, pd_base_factor = 1) {
  lb_mod <- loan_book %>%
    mutate(
      pd_base_m = pd_base * pd_base_factor,
      lgd_m     = lgd * lgd_factor
    )

  hh_param_mod <- hh_2050_params %>%
    mutate(
      carbon_price_usd = carbon_price_usd * carbon_mult,
      phys_hazard_mult = phys_hazard_mult * phys_mult
    )

  grid_mod <- tidyr::crossing(lb_mod, hh_param_mod) %>%
    mutate(
      collateral_impairment = phys_sensitivity * (phys_hazard_mult - 1),
      ltv_stressed          = pmin(ltv_ratio / pmax(1 - collateral_impairment, 0.10), 2.0),
      ltv_stressed_ratio    = ltv_stressed / ltv_ratio,
      carbon_price_norm     = carbon_price_usd / 100,
      pd_transition         = pd_base_m * transition_pd_mult * carbon_price_norm,
      pd_physical           = pd_base_m * phys_pd_coeff * (phys_hazard_mult - 1),
      pd_stressed           = pmin(pd_base_m + pd_transition + pd_physical, 0.50),
      ecl_increase          = (pd_stressed - pd_base_m) * lgd_m * exposure_gbpm
    )

  sum(grid_mod$ecl_increase) / RWA_TOTAL * 100
}

# Build sensitivity table
sensitivity_rows <- list()

for (param_name in names(sensitivity_params)) {
  mults <- sensitivity_params[[param_name]]

  # Map param_name to function argument name
  arg_map <- c(carbon_price = "carbon_mult", phys_mult = "phys_mult",
               lgd_factor = "lgd_factor", pd_base_factor = "pd_base_factor")
  fn_arg <- if (param_name %in% names(arg_map)) arg_map[[param_name]] else param_name

  drawdowns <- map_dbl(mults, function(m) {
    args <- list(carbon_mult = 1, phys_mult = 1, lgd_factor = 1, pd_base_factor = 1)
    args[[fn_arg]] <- m
    do.call(compute_hh2050_cet1, args)
  })

  sensitivity_rows[[param_name]] <- tibble(
    parameter          = param_name,
    low_drawdown_pp    = drawdowns[1],
    central_drawdown_pp = drawdowns[2],
    high_drawdown_pp   = drawdowns[3]
  )
}

sensitivity <- bind_rows(sensitivity_rows)

cat("Sensitivity sweep (Hot House 2050 CET1 drawdown range):\n")
print(sensitivity)
cat("\n")

# ── Section 9: BoE CBES comparison metrics ────────────────────────────────────
# Comparison statistics for formal table in Metrics & Targets section

# Annual profit drag (simplified as ECL increase / total exposure)
ecl_by_scenario <- cet1_results %>%
  mutate(annual_profit_drag_pct = (total_ecl_increase_gbpm / total_exposure_gbpm) * 100)

boe_comparison <- list(
  profit_drag_low    = min(ecl_by_scenario$annual_profit_drag_pct),
  profit_drag_high   = max(ecl_by_scenario$annual_profit_drag_pct),

  # Late-action vs Early-action: Disorderly 2050 vs Orderly 2050 ECL difference
  la_vs_ea_pct       = {
    ecl_dis <- cet1_results %>% filter(scenario == "Disorderly", horizon == 2050) %>% pull(total_ecl_increase_gbpm)
    ecl_ord <- cet1_results %>% filter(scenario == "Orderly",    horizon == 2050) %>% pull(total_ecl_increase_gbpm)
    (ecl_dis - ecl_ord) / ecl_ord * 100
  },

  # High-carbon impairment rate: avg pd_stressed for Energy+Industrial at Hot House 2050
  hc_impairment_rate = {
    scenario_grid %>%
      filter(scenario == "Hot House", horizon == 2050, sector %in% c("Energy", "Industrial")) %>%
      summarise(avg_pd = weighted.mean(pd_stressed, exposure_gbpm)) %>%
      pull(avg_pd) * 100
  },

  # NAA (Non-Aligned Asset) impairment uplift: % above pd_base for Hot House 2050 average
  naa_impairment_uplift = {
    scenario_grid %>%
      filter(scenario == "Hot House", horizon == 2050) %>%
      summarise(
        avg_uplift = weighted.mean(pd_uplift, exposure_gbpm),
        avg_base   = weighted.mean(pd_base, exposure_gbpm)
      ) %>%
      mutate(uplift_pct = avg_uplift / avg_base * 100) %>%
      pull(uplift_pct)
  }
)

cat("BoE CBES comparison metrics:\n")
cat("  Profit drag range:   ", round(boe_comparison$profit_drag_low, 2),
    " – ", round(boe_comparison$profit_drag_high, 2), "%\n", sep = "")
cat("  Late vs Early action ECL uplift: ", round(boe_comparison$la_vs_ea_pct, 1), "%\n", sep = "")
cat("  High-carbon impairment rate:     ", round(boe_comparison$hc_impairment_rate, 2), "%\n", sep = "")
cat("  NAA PD uplift vs baseline:       ", round(boe_comparison$naa_impairment_uplift, 1), "%\n\n", sep = "")

# ── Section 10: Save results cache ───────────────────────────────────────────

dir.create("data", showWarnings = FALSE)

saveRDS(list(
  loan_book      = loan_book,
  transmission   = transmission,
  scenarios      = scenario_grid,
  sensitivity    = sensitivity,
  ngfs_params    = ngfs_params,
  cet1_results   = cet1_results,
  boe_comparison = boe_comparison,
  BANK_NAME      = BANK_NAME,
  CET1_START     = CET1_START,
  RWA_TOTAL      = RWA_TOTAL
), "data/loan_book.rds")

message("loan_book.rds written successfully")
cat("\nFinal summary:\n")
cat("  loan_book rows:    ", nrow(loan_book), "\n")
cat("  scenario_grid rows:", nrow(scenario_grid), "\n")
cat("  transmission rows: ", nrow(transmission), "\n")
cat("  sensitivity rows:  ", nrow(sensitivity), "\n")
cat("  ngfs_params rows:  ", nrow(ngfs_params), "\n")
cat("\n== COMPLETE ==\n")
