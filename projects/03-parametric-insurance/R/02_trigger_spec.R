# projects/03-parametric-insurance/R/02_trigger_spec.R
# Defines the parametric rainfall trigger specification.
# Produces trigger_spec.rds: a named list of all trigger parameters.
#
# TRIGGER DESIGN RATIONALE:
#   Index: 30-day cumulative rainfall (mm) — captures prolonged saturation
#          that drives flood damage, not just single-day peaks. Mirrors real-world
#          parametric flood products (Swiss Re CornerStone, ARC).
#   Location: Houston, TX (lat 29.7604, lon -95.3698) — CHIRPS 0.05 deg pixel.
#             Basis risk: urban flooding at sub-km scale vs 5.5km pixel.
#   Threshold: 85th pct of historical 30-day cumulative distribution (1981-2023).
#   Binary payout: $10M flat when index > trigger threshold.
#   Linear payout: $0 at threshold -> $25M at exhaustion (97.5th pct).

library(here)
library(dplyr)

source(here::here("shared/R/utils.R"))

# --- Load rainfall data ---
rainfall_daily <- readRDS(here::here("projects/03-parametric-insurance/data/rainfall_daily.rds"))

message("Loaded rainfall_daily: ", nrow(rainfall_daily), " rows, ",
        min(rainfall_daily$year), "-", max(rainfall_daily$year))

# --- Construct 30-day rolling cumulative index ---
# Use slider::slide_dbl for clean numeric output with .complete=TRUE to drop
# incomplete leading windows (first 29 days). Falls back to base R rollsum
# if slider is unavailable.
rainfall_indexed <- rainfall_daily |>
  dplyr::arrange(date) |>
  dplyr::mutate(
    index_30d_mm = {
      tryCatch({
        if (requireNamespace("slider", quietly = TRUE)) {
          slider::slide_dbl(daily_mm, sum, .before = 29, .complete = TRUE)
        } else {
          # Base R convolution: sides=1 gives trailing sum
          raw_filter <- stats::filter(daily_mm,
                                      filter = rep(1, 30),
                                      method = "convolution",
                                      sides = 1)
          as.numeric(raw_filter)
        }
      }, error = function(e) {
        # Ultimate fallback: base R stats::filter
        raw_filter <- stats::filter(daily_mm,
                                    filter = rep(1, 30),
                                    method = "convolution",
                                    sides = 1)
        as.numeric(raw_filter)
      })
    }
  )

# Extract non-NA index values (incomplete trailing windows are NA)
index_values <- rainfall_indexed$index_30d_mm[!is.na(rainfall_indexed$index_30d_mm)]

message("30-day rolling index constructed: ",
        length(index_values), " complete windows (of ", nrow(rainfall_indexed), " days)")

# --- Compute trigger thresholds from empirical distribution ---
trigger_threshold <- quantile(index_values, probs = 0.85,  na.rm = TRUE)  # attachment point
exhaustion_point  <- quantile(index_values, probs = 0.975, na.rm = TRUE)  # max payout cap
median_value      <- quantile(index_values, probs = 0.50,  na.rm = TRUE)

message("Index distribution (30-day cumulative rainfall, Houston):")
message("  Median (50th pct):     ", round(median_value, 1),       " mm")
message("  Trigger (85th pct):    ", round(trigger_threshold, 1),  " mm")
message("  Exhaustion (97.5th):   ", round(exhaustion_point, 1),   " mm")

# --- Trigger specification object ---
trigger_spec <- list(
  # Identity
  trigger_name     = "Houston 30-Day Rainfall Trigger",
  version          = "1.0",
  location_name    = "Houston, TX",
  location_lat     = 29.7604,
  location_lon     = -95.3698,

  # Index construction
  index_type        = "30-day cumulative rainfall (mm)",
  data_source       = "CHIRPS v2.0 (0.05 degree resolution) — synthetic fallback used (ClimateSERV server unavailable)",
  measurement_unit  = "mm",
  accumulation_days = 30L,

  # Thresholds (empirical from 1981-2023)
  trigger_threshold_mm  = as.numeric(trigger_threshold),   # 85th pct — attachment point
  exhaustion_point_mm   = as.numeric(exhaustion_point),    # 97.5th pct — max payout
  historical_period     = "1981-2023",
  trigger_percentile    = 0.85,
  exhaustion_percentile = 0.975,

  # Binary payout structure
  binary_payout_usd   = 10e6,  # $10M flat when index > trigger
  binary_description  = "Pay $10M if 30-day cumulative rainfall exceeds the 85th historical percentile",

  # Linear payout structure
  linear_max_payout_usd = 25e6,  # $25M at exhaustion point
  linear_description    = paste0(
    "Pay $0 at trigger threshold, scaling linearly to $25M at exhaustion point. ",
    "Payout = $25M * (index - threshold) / (exhaustion - threshold). Capped at $25M."
  ),

  # Context
  insured_peril       = "Excess rainfall causing urban flood damage, Houston metropolitan area",
  basis_risk_source   = paste0(
    "Spatial: CHIRPS 0.05 degree pixel (~5.5km) vs sub-kilometre urban flood variability. ",
    "Temporal: 30-day accumulation may miss short intense events that still cause damage."
  ),
  attachment_rationale = paste0(
    "85th percentile chosen to balance: (1) affordable premium, ",
    "(2) capturing Named Storm events (Harvey analogue far exceeds threshold), ",
    "(3) excluding routine wet-season rainfall. ",
    "Equivalent to approximately 1-in-7-year return period."
  )
)

# --- Print human-readable summary ---
# Helper: format USD amounts without requiring scales
fmt_usd <- function(x) {
  if (requireNamespace("scales", quietly = TRUE)) {
    scales::label_comma()(x)
  } else {
    format(x, big.mark = ",", scientific = FALSE)
  }
}

message("\n=== PARAMETRIC TRIGGER SPECIFICATION ===")
message("Trigger:  ", trigger_spec$trigger_name, " (v", trigger_spec$version, ")")
message("Index:    ", trigger_spec$index_type)
message("Location: ", trigger_spec$location_name,
        " (lat ", trigger_spec$location_lat, ", lon ", trigger_spec$location_lon, ")")
message("Data:     ", trigger_spec$data_source)
message("Period:   ", trigger_spec$historical_period)
message("")
message("BINARY PAYOUT STRUCTURE:")
message("  Attachment (trigger): ", round(trigger_spec$trigger_threshold_mm, 1),
        " mm  (", trigger_spec$trigger_percentile * 100, "th percentile)")
message("  Payout:               $", fmt_usd(trigger_spec$binary_payout_usd),
        " flat if 30-day rainfall > attachment")
message("")
message("LINEAR PAYOUT STRUCTURE:")
message("  Attachment (trigger): ", round(trigger_spec$trigger_threshold_mm, 1), " mm")
message("  Exhaustion point:     ", round(trigger_spec$exhaustion_point_mm, 1),
        " mm  (", trigger_spec$exhaustion_percentile * 100, "th percentile)")
message("  Max payout:           $", fmt_usd(trigger_spec$linear_max_payout_usd))
message("  Formula:              Payout = $25M * (index - threshold) / (exhaustion - threshold)")
message("")
message("BASIS RISK:   ", trigger_spec$basis_risk_source)
message("RATIONALE:    ", trigger_spec$attachment_rationale)
message("==========================================")

# --- Validation ---
stopifnot(
  "trigger_threshold must be > 0"              = trigger_spec$trigger_threshold_mm > 0,
  "exhaustion must exceed trigger"             = trigger_spec$exhaustion_point_mm > trigger_spec$trigger_threshold_mm,
  "binary_payout must be > 0"                 = trigger_spec$binary_payout_usd > 0,
  "linear_max must exceed binary"             = trigger_spec$linear_max_payout_usd > trigger_spec$binary_payout_usd,
  "trigger_spec must have all required fields" = all(c(
    "trigger_threshold_mm", "exhaustion_point_mm",
    "binary_payout_usd", "linear_max_payout_usd",
    "accumulation_days", "index_type"
  ) %in% names(trigger_spec))
)

# --- Save ---
saveRDS(trigger_spec, here::here("projects/03-parametric-insurance/data/trigger_spec.rds"))
message("Saved: projects/03-parametric-insurance/data/trigger_spec.rds")
message("  Fields: ", length(trigger_spec))
