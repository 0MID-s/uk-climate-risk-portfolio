# =============================================================================
# Example Bank (fictional): climate stress test of a synthetic loan book
# =============================================================================
# Purpose: Build synthetic loan book, apply hand-set climate scenarios, cache results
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
  # Works with source(); with Rscript, run it from this folder
  script_file <- tryCatch(sys.frames()[[1]]$ofile, error = function(e) NULL)
  if (!is.null(script_file)) setwd(dirname(normalizePath(script_file)))
}

source("renv/activate.R")

suppressPackageStartupMessages({
  library(dplyr)
  library(tidyr)
  library(purrr)
  library(readr)
  library(scales)
})

cat("== Climate stress test: data engine ==\n")
cat("Working directory:", getwd(), "\n\n")

# ── Section 2: Bank identity ──────────────────────────────────────────────────

BANK_NAME  <- "Example Bank"
CET1_START <- 14.2   # %, set by hand

cat("Bank:", BANK_NAME, "\n")
cat("CET1 starting ratio:", CET1_START, "%\n\n")

# ── Section 3: Loan book construction (70 loans) ─────────────────────────────
# Deliberate concentration in flood/carbon-exposed sectors and regions
# Infrastructure heavy in Thames Estuary and Humber — both high flood risk zones
# CRE concentrated in London and Thames Estuary
# Borrowers are named by activity only. None of them stands for a real company.

set.seed(42)  # reproducibility

loan_book <- tibble::tribble(
  ~loan_id, ~borrower,                                          ~loan_type,  ~sector,           ~uk_region,        ~exposure_gbpm, ~ltv_ratio, ~collateral_type,

  # ── Infrastructure: 23 loans ── Thames Estuary + Humber ──────────
  "INF-001", "Port operator (INF-001)",                        "Corporate", "Infrastructure",  "Thames Estuary",  220.0, 0.58, "Physical Asset",
  "INF-002", "Energy network company (INF-002)",               "Corporate", "Infrastructure",  "Humber",          195.0, 0.60, "Physical Asset",
  "INF-003", "Power distribution company (INF-003)",           "Corporate", "Infrastructure",  "Thames Estuary",  185.0, 0.57, "Physical Asset",
  "INF-004", "Rail infrastructure company (INF-004)",          "Corporate", "Infrastructure",  "Humber",          170.0, 0.62, "Physical Asset",
  "INF-005", "Bridge operator (INF-005)",                      "Corporate", "Infrastructure",  "Humber",          160.0, 0.59, "Physical Asset",
  "INF-006", "Flood barrier contractor (INF-006)",             "Corporate", "Infrastructure",  "Thames Estuary",  195.0, 0.55, "Physical Asset",
  "INF-007", "Substation owner (INF-007)",                     "Corporate", "Infrastructure",  "Humber",          145.0, 0.61, "Physical Asset",
  "INF-008", "Port infrastructure fund (INF-008)",             "Corporate", "Infrastructure",  "Thames Estuary",  180.0, 0.63, "Physical Asset",
  "INF-009", "Renewable energy terminal (INF-009)",            "Corporate", "Infrastructure",  "Humber",          165.0, 0.60, "Physical Asset",
  "INF-010", "Road network company (INF-010)",                 "Corporate", "Infrastructure",  "Thames Estuary",  150.0, 0.57, "Physical Asset",
  "INF-011", "Offshore wind grid connection (INF-011)",        "Corporate", "Infrastructure",  "Humber",          175.0, 0.58, "Physical Asset",
  "INF-012", "Road crossing fund (INF-012)",                   "Corporate", "Infrastructure",  "Thames Estuary",  140.0, 0.64, "Physical Asset",
  "INF-013", "Port logistics company (INF-013)",               "Corporate", "Infrastructure",  "Humber",          155.0, 0.62, "Physical Asset",
  "INF-014", "Water company (INF-014)",                        "Corporate", "Infrastructure",  "Thames Estuary",  135.0, 0.56, "Physical Asset",
  "INF-015", "Energy network holding (INF-015)",               "Corporate", "Infrastructure",  "Humber",          150.0, 0.60, "Physical Asset",
  "INF-016", "Industrial energy grid (INF-016)",               "Corporate", "Infrastructure",  "Thames Estuary",  130.0, 0.59, "Physical Asset",
  "INF-017", "Deep water jetty operator (INF-017)",            "Corporate", "Infrastructure",  "Humber",          145.0, 0.63, "Physical Asset",
  "INF-018", "Road and rail interchange (INF-018)",            "Corporate", "Infrastructure",  "Thames Estuary",  140.0, 0.58, "Physical Asset",
  "INF-019", "Sea wall maintenance company (INF-019)",         "Corporate", "Infrastructure",  "Humber",          135.0, 0.61, "Physical Asset",
  "INF-020", "Flood defence contractor (INF-020)",             "Corporate", "Infrastructure",  "Thames Estuary",  125.0, 0.59, "Physical Asset",
  "INF-021", "Electricity network holding (INF-021)",          "Corporate", "Infrastructure",  "Humber",          130.0, 0.62, "Physical Asset",
  "INF-022", "Water treatment company (INF-022)",              "Corporate", "Infrastructure",  "Humber",          120.0, 0.60, "Physical Asset",
  "INF-023", "Drainage systems company (INF-023)",             "Corporate", "Infrastructure",  "Thames Estuary",  115.0, 0.57, "Physical Asset",

  # ── Energy: 14 loans ── North Sea coast, Yorkshire, South East ──
  "ENE-001", "Gas storage terminal (ENE-001)",                 "Corporate", "Energy",          "Humber",          230.0, 0.68, "Physical Asset",
  "ENE-002", "Carbon capture and storage company (ENE-002)",   "Corporate", "Energy",          "North East",      210.0, 0.65, "Physical Asset",
  "ENE-003", "Refinery (ENE-003)",                             "Corporate", "Energy",          "Humber",          200.0, 0.70, "Physical Asset",
  "ENE-004", "Wind terminal (ENE-004)",                        "Corporate", "Energy",          "Humber",          185.0, 0.62, "Physical Asset",
  "ENE-005", "LNG storage company (ENE-005)",                  "Corporate", "Energy",          "Thames Estuary",  225.0, 0.72, "Physical Asset",
  "ENE-006", "Oil pipeline services company (ENE-006)",        "Corporate", "Energy",          "North East",      195.0, 0.67, "Physical Asset",
  "ENE-007", "Biomass power plant (ENE-007)",                  "Corporate", "Energy",          "Humber",          175.0, 0.69, "Physical Asset",
  "ENE-008", "Refinery operator (ENE-008)",                    "Corporate", "Energy",          "South East",      205.0, 0.71, "Physical Asset",
  "ENE-009", "Chemicals and energy park (ENE-009)",            "Corporate", "Energy",          "Humber",          180.0, 0.63, "Physical Asset",
  "ENE-010", "Power generation company (ENE-010)",             "Corporate", "Energy",          "Thames Estuary",  195.0, 0.66, "Physical Asset",
  "ENE-011", "Oil terminal (ENE-011)",                         "Corporate", "Energy",          "Humber",          165.0, 0.70, "Physical Asset",
  "ENE-012", "Gas distribution network (ENE-012)",             "Corporate", "Energy",          "Humber",          155.0, 0.64, "Physical Asset",
  "ENE-013", "Refinery support services (ENE-013)",            "Corporate", "Energy",          "South East",      185.0, 0.73, "Physical Asset",
  "ENE-014", "Gas storage and distribution company (ENE-014)", "Corporate", "Energy",          "North East",      195.0, 0.68, "Physical Asset",

  # ── Industrial: 10 loans ── Midlands, North West ──────────────
  "IND-001", "Automotive manufacturer (IND-001)",              "Corporate", "Industrial",      "Midlands",        175.0, 0.67, "Physical Asset",
  "IND-002", "Industrial estate owner (IND-002)",              "Corporate", "Industrial",      "North West",      185.0, 0.70, "Physical Asset",
  "IND-003", "Warehousing and logistics company (IND-003)",    "Corporate", "Industrial",      "Midlands",        165.0, 0.68, "Physical Asset",
  "IND-004", "Chemical processing company (IND-004)",          "Corporate", "Industrial",      "North West",      155.0, 0.72, "Physical Asset",
  "IND-005", "Metal fabrication company (IND-005)",            "Corporate", "Industrial",      "Midlands",        160.0, 0.65, "Physical Asset",
  "IND-006", "Aerospace components company (IND-006)",         "Corporate", "Industrial",      "North West",      175.0, 0.71, "Physical Asset",
  "IND-007", "Distribution centre fund (IND-007)",             "Corporate", "Industrial",      "Midlands",        145.0, 0.69, "Physical Asset",
  "IND-008", "Manufacturing holding (IND-008)",                "Corporate", "Industrial",      "North West",      195.0, 0.73, "Physical Asset",
  "IND-009", "Advanced manufacturing campus (IND-009)",        "Corporate", "Industrial",      "Midlands",        140.0, 0.66, "Physical Asset",
  "IND-010", "Media and technology industrial park (IND-010)", "Corporate", "Industrial",      "North West",      125.0, 0.74, "Physical Asset",

  # ── CRE: 23 loans ── London, Thames Estuary, South East ─────────
  "CRE-001", "Office park (CRE-001)",                          "CRE",       "CRE",             "London",          175.0, 0.70, "Property",
  "CRE-002", "Logistics park (CRE-002)",                       "CRE",       "CRE",             "Thames Estuary",  145.0, 0.72, "Property",
  "CRE-003", "Business centre (CRE-003)",                      "CRE",       "CRE",             "London",          165.0, 0.68, "Property",
  "CRE-004", "Retail park fund (CRE-004)",                     "CRE",       "CRE",             "Thames Estuary",  130.0, 0.75, "Property",
  "CRE-005", "Commercial estate (CRE-005)",                    "CRE",       "CRE",             "Thames Estuary",  125.0, 0.76, "Property",
  "CRE-006", "Office complex (CRE-006)",                       "CRE",       "CRE",             "London",          155.0, 0.71, "Property",
  "CRE-007", "Commercial park (CRE-007)",                      "CRE",       "CRE",             "Thames Estuary",  120.0, 0.73, "Property",
  "CRE-008", "Retail logistics hub (CRE-008)",                 "CRE",       "CRE",             "South East",      135.0, 0.74, "Property",
  "CRE-009", "Business park (CRE-009)",                        "CRE",       "CRE",             "London",          145.0, 0.69, "Property",
  "CRE-010", "Commercial centre (CRE-010)",                    "CRE",       "CRE",             "Thames Estuary",  115.0, 0.77, "Property",
  "CRE-011", "Office fund (CRE-011)",                          "CRE",       "CRE",             "South East",      125.0, 0.75, "Property",
  "CRE-012", "Commercial estate holding (CRE-012)",            "CRE",       "CRE",             "Thames Estuary",  110.0, 0.78, "Property",
  "CRE-013", "Logistics hub fund (CRE-013)",                   "CRE",       "CRE",             "London",          140.0, 0.72, "Property",
  "CRE-014", "Industrial and trade estate (CRE-014)",          "CRE",       "CRE",             "South East",      120.0, 0.76, "Property",
  "CRE-015", "Dockside commercial park (CRE-015)",             "CRE",       "CRE",             "Thames Estuary",  105.0, 0.79, "Property",
  "CRE-016", "Riverside office complex (CRE-016)",             "CRE",       "CRE",             "London",          130.0, 0.73, "Property",
  "CRE-017", "Waterfront business park (CRE-017)",             "CRE",       "CRE",             "South East",      115.0, 0.77, "Property",
  "CRE-018", "Commercial estate company (CRE-018)",            "CRE",       "CRE",             "Thames Estuary",  100.0, 0.80, "Property",
  "CRE-019", "Mixed business park (CRE-019)",                  "CRE",       "CRE",             "London",           95.0, 0.78, "Property",
  "CRE-020", "Commercial and logistics estate (CRE-020)",      "CRE",       "CRE",             "Thames Estuary",   90.0, 0.79, "Property",
  "CRE-021", "Waterfront office development (CRE-021)",        "CRE",       "CRE",             "South East",       85.0, 0.77, "Property",
  "CRE-022", "Riverside business park (CRE-022)",              "CRE",       "CRE",             "Thames Estuary",   80.0, 0.80, "Property",
  "CRE-023", "Riverside mixed-use estate (CRE-023)",           "CRE",       "CRE",             "Thames Estuary",   75.0, 0.79, "Property"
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
# Stylised parameters set by hand; not taken from BoE or NGFS tables
# pd_base: illustrative sector-level baseline PD (not traced to a published source)
# phys_sensitivity: % collateral value loss per 1% increase in physical hazard multiplier
# transition_pd_mult: PD uplift sensitivity to carbon price (per $100/tCO2)
# rwa_weight: relative risk weight, set by hand

SECTOR_PARAMS <- tibble(
  sector             = c("Infrastructure", "Energy", "Industrial", "CRE"),
  pd_base            = c(0.012, 0.018, 0.020, 0.025),
  lgd                = c(0.30,  0.40,  0.35,  0.45),
  # phys_sensitivity: collateral value loss fraction per unit excess hazard intensity
  phys_sensitivity   = c(0.08,  0.10,  0.07,  0.12),
  # phys_pd_coeff: PD amplification factor — physical hazard multiplier to PD sensitivity
  # Set by hand. The values were first picked so that Hot House 2050 gave a CET1 fall of 3–5pp,
  # so the size of the result reflects that choice and is not a finding.
  # Higher for energy/CRE (more stranded/flood-exposed); lower for infrastructure (resilient assets)
  phys_pd_coeff      = c(5.50,  7.00,  6.00,  8.50),
  # transition_pd_mult: PD sensitivity to carbon price (per $100/tCO2 normalised)
  transition_pd_mult = c(0.10,  0.35,  0.25,  0.15),
  rwa_weight         = c(0.75,  1.00,  0.85,  1.00)
)

# Join sector params onto loan book
loan_book <- loan_book %>%
  left_join(SECTOR_PARAMS, by = "sector")

# Risk-weighted assets follow from the loans and their weights
RWA_TOTAL <- sum(loan_book$exposure_gbpm * loan_book$rwa_weight)   # £m
cat("Total RWA: £", round(RWA_TOTAL), "m\n", sep = "")

cat("Sector parameters joined. Sectors:\n")
print(SECTOR_PARAMS %>% select(sector, pd_base, lgd, phys_sensitivity))
cat("\n")

# ── Section 5: NGFS scenario parameters (9 rows: 3 scenarios × 3 horizons) ───
# Stylised values set by hand, informed by NGFS scenarios; not NGFS outputs
# carbon_price_usd: central carbon price estimate (USD/tCO2)
# phys_hazard_mult: multiplicative increase in physical hazard intensity vs 2024 baseline
#   — set by hand

ngfs_params <- tibble(
  scenario         = rep(c("Orderly", "Disorderly", "Hot House"), each = 3),
  horizon          = rep(c(2030L, 2040L, 2050L), 3),
  carbon_price_usd = c(80,  180,  350,    30,  80,  500,    15,  20,  25),
  phys_hazard_mult = c(1.05, 1.10, 1.15,  1.08, 1.18, 1.30,  1.15, 1.35, 1.55)
)

dir.create("data", showWarnings = FALSE)
write_csv(ngfs_params, "data/ngfs_params.csv")
cat("NGFS parameters (9 rows):\n")
print(ngfs_params)
cat("\n")

# ── Section 6: Transmission chain — 70 loans × 3 scenarios × 3 horizons ──────
# Two PD channels: carbon price and physical hazard -> PD -> ECL -> CET1
# Collateral impairment and stressed LTV are a separate indicator; they do not feed into PD or LGD
# ECL is a ONE-YEAR expected loss under the conditions of the horizon year, not a sum of the years to it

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
    #   phys_pd_coeff is set by hand (see Section 4)
    carbon_price_norm = carbon_price_usd / 100,
    pd_transition     = pd_base * transition_pd_mult * carbon_price_norm,
    pd_physical       = pd_base * phys_pd_coeff * (phys_hazard_mult - 1),
    pd_stressed       = pmin(pd_base + pd_transition + pd_physical, 0.50),
    pd_uplift         = pd_stressed - pd_base,

    # ── Step 4: ECL calculation ───────────────────────────────────────────
    # ECL = one-year PD × LGD × EAD (no maturity adjustment)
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

stopifnot(
  "No Inf in ltv_stressed" = !any(is.infinite(scenario_grid$ltv_stressed)),
  "Row count check: 70 × 3 × 3 = 630" = nrow(scenario_grid) == nrow(loan_book) * 3 * 3
)

# ── Section 7: Transmission waterfall data ────────────────────────────────────
# CET1 change by PD channel. The two channels add up to the CET1 drawdown.

step_summary <- scenario_grid %>%
  group_by(scenario, horizon) %>%
  summarise(
    step_transition = -sum(pd_transition * lgd * ead_gbpm) / RWA_TOTAL * 100,
    step_physical   = -sum(pd_physical   * lgd * ead_gbpm) / RWA_TOTAL * 100,
    .groups         = "drop"
  )

transmission <- cet1_results %>%
  left_join(step_summary, by = c("scenario", "horizon"))

stopifnot("The two channels must add up to the CET1 drawdown" =
  isTRUE(all.equal(transmission$step_transition + transmission$step_physical, -transmission$cet1_drawdown_pp)))

cat("Transmission waterfall data: ", nrow(transmission), " rows\n\n", sep = "")

# ── Section 8: Sensitivity sweep ─────────────────────────────────────────────
# Vary four parameters by 15–50% from central; hold others at central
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
# Two measures for which the Bank published a figure. Its figures are cumulative over 30 years;
# these are one-year figures at the 2050 horizon, so only the direction can be compared.

boe_comparison <- list(
  # Late-action vs Early-action: Disorderly 2050 vs Orderly 2050 ECL difference
  la_vs_ea_pct       = {
    ecl_dis <- cet1_results %>% filter(scenario == "Disorderly", horizon == 2050) %>% pull(total_ecl_increase_gbpm)
    ecl_ord <- cet1_results %>% filter(scenario == "Orderly",    horizon == 2050) %>% pull(total_ecl_increase_gbpm)
    (ecl_dis - ecl_ord) / ecl_ord * 100
  },

  # Hot House 2050 (closest to No Additional Action): average PD, % above base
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
cat("  Late vs Early action ECL uplift: ", round(boe_comparison$la_vs_ea_pct, 1), "%\n", sep = "")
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
