# projects/01-multi-hazard/R/05_sensitivity.R
# Weight sensitivity analysis for tornado diagram.
#
# Varies each H/E/V weight ±10 percentage points while scaling others proportionally.
# Produces sensitivity_df (180 rows = 30 assets × 6 scenarios) and sensitivity_summary
# (6 rows, mean delta per scenario — used for y-axis ordering in tornado diagram).
#
# Default weights: H=0.50, E=0.25, V=0.25
# Perturbation: ±10pp on each weight; remaining weights scaled proportionally to sum to 1.

library(here)
library(dplyr)
library(purrr)

# ---------------------------------------------------------------------------
# Load EAL-enriched scored portfolio (output of 04_compute_eal.R)
# ---------------------------------------------------------------------------
portfolio_eal <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

required_cols <- c("asset_id", "H_score", "E_score", "V_score", "composite_score")
missing_cols  <- setdiff(required_cols, names(portfolio_eal))
if (length(missing_cols) > 0) {
  stop("portfolio_eal is missing required columns: ", paste(missing_cols, collapse = ", "),
       "\n  Re-run 03_score_hev.R and 04_compute_eal.R to regenerate portfolio_scored.rds")
}

message("Loaded portfolio_eal: ", nrow(portfolio_eal), " assets")

# ---------------------------------------------------------------------------
# Weight scenarios — ±10pp on each weight, others scaled proportionally
# ---------------------------------------------------------------------------
# Default weights: H=0.50, E=0.25, V=0.25 (must sum to 1.0)
w_default <- c(H = 0.50, E = 0.25, V = 0.25)

# Each scenario shifts one weight by ±10pp; the other two are scaled proportionally
# so that all three weights still sum to 1.0.
# Scaling formula for "others": w_other_scaled = w_other * (1 - w_shifted_new) / (1 - w_shifted_default)
weight_scenarios <- list(
  "H +10%" = c(H = 0.60, E = 0.225, V = 0.175),  # E and V scaled: 0.25 * (0.40/0.50) = 0.20; but 0.60+0.225+0.175=1.0
  "H -10%" = c(H = 0.40, E = 0.300, V = 0.300),  # E and V: 0.25 * (0.60/0.50) = 0.30
  "E +10%" = c(H = 0.450, E = 0.35, V = 0.200),  # H and V scaled: proportional to remaining 0.65 from 0.75
  "E -10%" = c(H = 0.550, E = 0.15, V = 0.300),  # H and V scaled: proportional to remaining 0.85 from 0.75
  "V +10%" = c(H = 0.450, E = 0.200, V = 0.35),  # H and E scaled: proportional to remaining 0.65 from 0.75
  "V -10%" = c(H = 0.550, E = 0.300, V = 0.15)   # H and E scaled: proportional to remaining 0.85 from 0.75
)

# Validate all scenarios sum to 1.0
scenario_sums <- vapply(weight_scenarios, sum, numeric(1))
bad_scenarios <- names(scenario_sums)[abs(scenario_sums - 1) > 0.001]
if (length(bad_scenarios) > 0) {
  stop("Weight scenarios don't sum to 1.0: ", paste(bad_scenarios, collapse = ", "))
}
message("All ", length(weight_scenarios), " weight scenarios validated (sum to 1.0)")

# ---------------------------------------------------------------------------
# Compute sensitivity — recompute composite score under each weight scenario
# ---------------------------------------------------------------------------
sensitivity_df <- purrr::map_dfr(names(weight_scenarios), function(scenario_name) {
  w <- weight_scenarios[[scenario_name]]

  new_composite <- w["H"] * portfolio_eal$H_score +
                   w["E"] * portfolio_eal$E_score +
                   w["V"] * portfolio_eal$V_score

  tibble::tibble(
    weight_scenario   = scenario_name,
    asset_id          = portfolio_eal$asset_id,
    composite_default = portfolio_eal$composite_score,
    composite_shifted = as.numeric(new_composite),
    delta_score       = as.numeric(new_composite) - portfolio_eal$composite_score
  )
})

# ---------------------------------------------------------------------------
# Portfolio-mean delta per scenario (for tornado diagram y-axis ordering)
# ---------------------------------------------------------------------------
sensitivity_summary <- sensitivity_df |>
  dplyr::group_by(weight_scenario) |>
  dplyr::summarise(mean_delta = mean(delta_score), .groups = "drop") |>
  dplyr::arrange(abs(mean_delta))

# ---------------------------------------------------------------------------
# Validation
# ---------------------------------------------------------------------------
stopifnot(
  "sensitivity_df must have 180 rows"           = nrow(sensitivity_df) == 30L * 6L,
  "all 6 scenarios present in sensitivity_df"   = all(names(weight_scenarios) %in% sensitivity_df$weight_scenario),
  "sensitivity_summary must have 6 rows"        = nrow(sensitivity_summary) == 6L,
  "no NA in composite_shifted"                  = all(!is.na(sensitivity_df$composite_shifted)),
  "no NA in delta_score"                        = all(!is.na(sensitivity_df$delta_score)),
  "composite_shifted in [0,1]"                  = all(sensitivity_df$composite_shifted >= 0 &
                                                       sensitivity_df$composite_shifted <= 1)
)

# ---------------------------------------------------------------------------
# Save output
# ---------------------------------------------------------------------------
saveRDS(
  list(sensitivity_df = sensitivity_df, sensitivity_summary = sensitivity_summary),
  here::here("projects/01-multi-hazard/data/sensitivity.rds")
)

message("Sensitivity analysis complete: ",
        nrow(sensitivity_df), " rows across ",
        length(weight_scenarios), " weight scenarios")
message("Mean delta range: [",
        round(min(sensitivity_summary$mean_delta), 4), ", ",
        round(max(sensitivity_summary$mean_delta), 4), "]")
message("Scenario ordering by |mean_delta| (tornado diagram order):")
for (i in seq_len(nrow(sensitivity_summary))) {
  message("  ", i, ". ", sensitivity_summary$weight_scenario[i],
          " : mean_delta = ", round(sensitivity_summary$mean_delta[i], 4))
}
message("Saved: ", here::here("projects/01-multi-hazard/data/sensitivity.rds"))
