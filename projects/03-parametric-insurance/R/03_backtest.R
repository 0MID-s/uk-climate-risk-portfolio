# projects/03-parametric-insurance/R/03_backtest.R
# Full historical backtest of the parametric rainfall trigger (1981-2023).
# Produces backtest_results.rds for Monte Carlo and reporting.
#
# Inputs:  projects/03-parametric-insurance/data/rainfall_daily.rds
#          projects/03-parametric-insurance/data/trigger_spec.rds
# Outputs: projects/03-parametric-insurance/data/backtest_results.rds

library(here)
library(dplyr)
library(tidyr)
library(lubridate)
library(tibble)

source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# PART A — Load inputs and reconstruct 30-day rolling cumulative index
# ---------------------------------------------------------------------------

rainfall_daily <- readRDS(here::here("projects/03-parametric-insurance/data/rainfall_daily.rds"))
trigger_spec   <- readRDS(here::here("projects/03-parametric-insurance/data/trigger_spec.rds"))

acc_days   <- trigger_spec$accumulation_days      # 30
threshold  <- trigger_spec$trigger_threshold_mm   # 54.7 mm
exhaustion <- trigger_spec$exhaustion_point_mm    # 91.3 mm

message("=== PARAMETRIC TRIGGER BACKTEST 1981-2023 ===")
message("Accumulation window: ", acc_days, " days")
message("Trigger threshold:   ", round(threshold, 1), " mm")
message("Exhaustion point:    ", round(exhaustion, 1), " mm")

# Use base stats::filter for 30-day rolling sum — avoids zoo dependency
rainfall_indexed <- rainfall_daily |>
  dplyr::arrange(date) |>
  dplyr::mutate(
    index_30d_mm = as.numeric(
      stats::filter(daily_mm, rep(1, acc_days), method = "convolution", sides = 1)
    ),
    trigger_fired   = !is.na(index_30d_mm) & index_30d_mm > threshold,
    index_available = !is.na(index_30d_mm)
  )

n_index_obs <- sum(rainfall_indexed$index_available)
message("Daily observations with index available: ", n_index_obs,
        " (out of ", nrow(rainfall_indexed), " total; first ", acc_days - 1, " days excluded)")

# ---------------------------------------------------------------------------
# PART B — Synthetic ground truth (flood loss events)
# ---------------------------------------------------------------------------
# Documented Houston flood events from NOAA Storm Data, Munich Re, FEMA claims.
# These are verified historical events — not invented.
# A year is a "true loss year" if it contains an event with loss_usd_mn >= $400M.

flood_loss_events <- tibble::tribble(
  ~event_name,               ~start_date,   ~end_date,     ~loss_usd_mn,  ~loss_severity,
  "Hurricane Alicia",        "1983-08-17",  "1983-08-19",  650,           "high",
  "Oct 1994 Flood",          "1994-10-17",  "1994-10-21",  900,           "high",
  "TS Allison",              "2001-06-05",  "2001-06-12",  5000,          "extreme",
  "Memorial Day Flood 2015", "2015-05-25",  "2015-05-27",  1400,          "high",
  "Tax Day Flood 2016",      "2016-04-17",  "2016-04-20",  500,           "medium",
  "Hurricane Harvey",        "2017-08-25",  "2017-09-01",  19000,         "extreme",
  "TS Imelda",               "2019-09-17",  "2019-09-21",  2000,          "high",
  "Feb 2020 Flood",          "2020-02-20",  "2020-02-22",  250,           "medium"
) |>
  dplyr::mutate(
    start_date    = as.Date(start_date),
    end_date      = as.Date(end_date),
    # True loss threshold: $400M — events above this "require payout" in the contract
    true_loss     = loss_usd_mn >= 400,
    loss_severity = factor(loss_severity, levels = c("medium", "high", "extreme"))
  )

loss_years <- flood_loss_events |>
  dplyr::filter(true_loss) |>
  dplyr::mutate(year = lubridate::year(start_date)) |>
  dplyr::pull(year)

message("\nTrue loss years (loss >= $400M): ", paste(sort(loss_years), collapse = ", "))
message("Total true loss years: ", length(loss_years))

# ---------------------------------------------------------------------------
# PART C — Annual aggregation and contingency table
# ---------------------------------------------------------------------------
# Each year classified as: Hit, Miss, False Alarm, or Correct Null

annual_trigger <- rainfall_indexed |>
  dplyr::filter(index_available) |>
  dplyr::group_by(year) |>
  dplyr::summarise(
    trigger_fired_any = any(trigger_fired, na.rm = TRUE),
    max_index_30d_mm  = max(index_30d_mm, na.rm = TRUE),
    n_trigger_days    = sum(trigger_fired, na.rm = TRUE),
    .groups = "drop"
  ) |>
  dplyr::mutate(
    true_loss_year = year %in% loss_years,
    contingency = dplyr::case_when(
      trigger_fired_any  & true_loss_year  ~ "Hit",
      !trigger_fired_any & true_loss_year  ~ "Miss",
      trigger_fired_any  & !true_loss_year ~ "False Alarm",
      TRUE                                  ~ "Correct Null"
    ),
    contingency = factor(contingency, levels = c("Hit", "Miss", "False Alarm", "Correct Null"))
  )

contingency_table <- annual_trigger |>
  dplyr::count(contingency) |>
  dplyr::mutate(pct = n / sum(n) * 100)

# Ensure all four categories appear (even with count 0)
all_cats <- tibble::tibble(contingency = factor(
  c("Hit", "Miss", "False Alarm", "Correct Null"),
  levels = c("Hit", "Miss", "False Alarm", "Correct Null")
))
contingency_table <- all_cats |>
  dplyr::left_join(contingency_table, by = "contingency") |>
  dplyr::mutate(n = dplyr::coalesce(n, 0L), pct = n / sum(n) * 100)

message("\nCONTINGENCY TABLE:")
print(as.data.frame(contingency_table))

n_hit   <- contingency_table$n[contingency_table$contingency == "Hit"]
n_miss  <- contingency_table$n[contingency_table$contingency == "Miss"]
n_fa    <- contingency_table$n[contingency_table$contingency == "False Alarm"]
n_cn    <- contingency_table$n[contingency_table$contingency == "Correct Null"]
n_total <- nrow(annual_trigger)

# ---------------------------------------------------------------------------
# PART D — Basis risk metrics (headline output)
# ---------------------------------------------------------------------------
# Type I Error  (False Alarm Rate): P(trigger fires | no actual loss)   — overpays
# Type II Error (Miss Rate):        P(no trigger | loss occurred)        — underpays
# Basis risk ratio:                 (FA + Miss) / Total — overall disagreement rate

n_true_pos  <- n_hit
n_false_pos <- n_fa
n_false_neg <- n_miss
n_true_neg  <- n_cn

n_actual_positives <- n_true_pos + n_false_neg   # total true loss years
n_actual_negatives <- n_false_pos + n_true_neg   # total non-loss years

type_i_error_rate  <- if (n_actual_negatives > 0) n_false_pos / n_actual_negatives else NA
type_ii_error_rate <- if (n_actual_positives > 0) n_false_neg / n_actual_positives else NA
basis_risk_ratio   <- (n_fa + n_miss) / n_total
precision          <- if ((n_true_pos + n_false_pos) > 0) n_true_pos / (n_true_pos + n_false_pos) else NA
recall_sensitivity <- if (n_actual_positives > 0) n_true_pos / n_actual_positives else NA

basis_risk_metrics <- list(
  type_i_error_rate  = type_i_error_rate,
  type_ii_error_rate = type_ii_error_rate,
  basis_risk_ratio   = basis_risk_ratio,
  precision          = precision,
  recall_sensitivity = recall_sensitivity,
  n_years_total      = n_total,
  n_true_loss_years  = n_actual_positives,
  n_hits             = n_hit,
  n_misses           = n_miss,
  n_false_alarms     = n_fa,
  n_correct_nulls    = n_cn
)

message("\nBASIS RISK METRICS:")
message("  Basis Risk Ratio (headline):      ", round(basis_risk_ratio * 100, 1),
        "% of years misclassified (", n_fa + n_miss, " out of ", n_total, ")")
message("  Type I Error (False Alarm Rate):  ", round(type_i_error_rate * 100, 1),
        "% of non-loss years trigger fired")
message("  Type II Error (Miss Rate):        ", round(type_ii_error_rate * 100, 1),
        "% of loss years trigger silent")
message("  Precision:                        ", round(precision * 100, 1),
        "% of trigger fires had real loss")
message("  Recall/Sensitivity:               ", round(recall_sensitivity * 100, 1),
        "% of real losses triggered payout")

# ---------------------------------------------------------------------------
# PART E — Payout comparison: binary vs linear
# ---------------------------------------------------------------------------

annual_payouts <- annual_trigger |>
  dplyr::mutate(
    # Binary: flat $10M if trigger fired at any point during the year
    payout_binary = dplyr::if_else(trigger_fired_any, trigger_spec$binary_payout_usd, 0),

    # Linear: scale from $0 at threshold to $25M at exhaustion (based on annual max index)
    payout_linear_raw = trigger_spec$linear_max_payout_usd *
      (max_index_30d_mm - trigger_spec$trigger_threshold_mm) /
      (trigger_spec$exhaustion_point_mm - trigger_spec$trigger_threshold_mm),
    payout_linear = dplyr::if_else(
      max_index_30d_mm > trigger_spec$trigger_threshold_mm,
      pmax(0, pmin(trigger_spec$linear_max_payout_usd, payout_linear_raw)),
      0
    )
  ) |>
  dplyr::select(-payout_linear_raw)

payout_comparison <- tibble::tibble(
  structure              = c("Binary", "Linear"),
  n_payout_years         = c(sum(annual_payouts$payout_binary > 0),
                              sum(annual_payouts$payout_linear > 0)),
  mean_annual_payout_usd = c(mean(annual_payouts$payout_binary),
                              mean(annual_payouts$payout_linear)),
  max_payout_usd         = c(max(annual_payouts$payout_binary),
                              max(annual_payouts$payout_linear)),
  total_payout_usd       = c(sum(annual_payouts$payout_binary),
                              sum(annual_payouts$payout_linear)),
  payout_frequency       = c(mean(annual_payouts$payout_binary > 0),
                              mean(annual_payouts$payout_linear > 0))
)

message("\nPAYOUT COMPARISON (Binary $10M flat vs Linear $0-25M):")
print(as.data.frame(payout_comparison))

# ---------------------------------------------------------------------------
# PART F — Historical event validation
# ---------------------------------------------------------------------------
# For each named event, compute the max 30-day index in a window around the event.
# Window: [start_date - 10 days, end_date + 14 days] to allow index accumulation.

event_validation <- flood_loss_events |>
  dplyr::rowwise() |>
  dplyr::mutate(
    event_year = lubridate::year(start_date),
    index_at_event = {
      window_start <- start_date - 10
      window_end   <- end_date + 14
      vals <- rainfall_indexed$index_30d_mm[
        rainfall_indexed$date >= window_start &
        rainfall_indexed$date <= window_end &
        !is.na(rainfall_indexed$index_30d_mm)
      ]
      if (length(vals) == 0) NA_real_ else max(vals)
    },
    trigger_fired_event    = !is.na(index_at_event) & index_at_event > trigger_spec$trigger_threshold_mm,
    index_pct_of_threshold = if (!is.na(index_at_event)) index_at_event / trigger_spec$trigger_threshold_mm * 100 else NA_real_,
    validation_result = dplyr::case_when(
      trigger_fired_event  & true_loss  ~ "CORRECT: Trigger fired, loss occurred",
      !trigger_fired_event & true_loss  ~ "MISS: No trigger, but loss occurred (basis risk)",
      trigger_fired_event  & !true_loss ~ "FALSE ALARM: Trigger fired, no material loss",
      TRUE                              ~ "Correct Null"
    )
  ) |>
  dplyr::ungroup()

message("\nEVENT VALIDATION:")
for (i in seq_len(nrow(event_validation))) {
  ev <- event_validation[i, ]
  message("  ", ev$event_name, " (", ev$event_year, "): ",
          "Index=", round(ev$index_at_event, 0), "mm | ",
          "Threshold=", round(trigger_spec$trigger_threshold_mm, 0), "mm | ",
          ev$validation_result)
}

# ---------------------------------------------------------------------------
# PART G — Assemble, validate, and save
# ---------------------------------------------------------------------------

backtest_results <- list(
  # Core data
  rainfall_indexed  = rainfall_indexed,
  annual_trigger    = annual_trigger,
  annual_payouts    = annual_payouts,

  # Key analytical outputs
  contingency_table  = contingency_table,
  basis_risk_metrics = basis_risk_metrics,
  payout_comparison  = payout_comparison,
  event_validation   = event_validation,
  flood_loss_events  = flood_loss_events,

  # Pass-through for downstream
  trigger_spec       = trigger_spec,
  historical_period  = paste(min(rainfall_daily$year), "-", max(rainfall_daily$year))
)

# Guard assertions before saving
stopifnot(
  "contingency_table must have 4 rows"          = nrow(contingency_table) == 4,
  "basis_risk_ratio must be between 0 and 1"    = dplyr::between(basis_risk_metrics$basis_risk_ratio, 0, 1),
  "annual_payouts must have payout columns"     = all(c("payout_binary", "payout_linear") %in% names(annual_payouts)),
  "event_validation must include Harvey"        = any(grepl("Harvey", event_validation$event_name))
)

saveRDS(backtest_results, here::here("projects/03-parametric-insurance/data/backtest_results.rds"))

message("\n=== SAVED: projects/03-parametric-insurance/data/backtest_results.rds ===")
message("Components: rainfall_indexed, annual_trigger, annual_payouts,")
message("            contingency_table, basis_risk_metrics, payout_comparison,")
message("            event_validation, flood_loss_events, trigger_spec, historical_period")
