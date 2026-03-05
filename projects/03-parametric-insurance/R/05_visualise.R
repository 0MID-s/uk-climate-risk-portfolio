# projects/03-parametric-insurance/R/05_visualise.R
# All chart objects for Quarto report embedding.
# Exports: chart_rainfall_ts, chart_contingency, chart_basis_risk,
#          chart_payout_comparison, chart_aep_curve, chart_event_validation

library(here)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)
library(kableExtra)

source(here::here("shared/R/utils.R"))

backtest_results    <- readRDS(here::here("projects/03-parametric-insurance/data/backtest_results.rds"))
monte_carlo_results <- readRDS(here::here("projects/03-parametric-insurance/data/monte_carlo_results.rds"))
rainfall_daily      <- readRDS(here::here("projects/03-parametric-insurance/data/rainfall_daily.rds"))
trigger_spec        <- backtest_results$trigger_spec

# ---------------------------------------------------------------------------
# OBJECT 1 — chart_rainfall_ts (rainfall time series)
# Annual total rainfall bar chart, 1981-2023. Highlight trigger-fired years.
# ---------------------------------------------------------------------------

annual_totals <- rainfall_daily |>
  dplyr::group_by(year) |>
  dplyr::summarise(annual_mm = sum(daily_mm, na.rm = TRUE), .groups = "drop") |>
  dplyr::left_join(
    backtest_results$annual_trigger |> dplyr::select(year, trigger_fired_any, contingency),
    by = "year"
  ) |>
  dplyr::mutate(trigger_fired_any = as.character(trigger_fired_any))

chart_rainfall_ts <- ggplot(annual_totals, aes(x = year, y = annual_mm, fill = trigger_fired_any)) +
  geom_col() +
  scale_fill_manual(
    values = c("FALSE" = PORTFOLIO_COLOURS$steel, "TRUE" = PORTFOLIO_COLOURS$accent),
    labels = c("FALSE" = "No trigger", "TRUE" = "Trigger fired"),
    name = NULL
  ) +
  labs(
    title    = "Annual Rainfall — Houston, TX (CHIRPS 1981-2023)",
    subtitle = "Years highlighted in orange are years when the 30-day index exceeded the trigger threshold",
    x = NULL, y = "Annual Total Rainfall (mm)"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# OBJECT 2 — chart_contingency (contingency table bar)
# ---------------------------------------------------------------------------

cont_df <- backtest_results$contingency_table
cont_df$contingency <- factor(cont_df$contingency,
                               levels = c("Hit", "Miss", "False Alarm", "Correct Null"))

chart_contingency <- ggplot(cont_df, aes(x = contingency, y = n, fill = contingency)) +
  geom_col() +
  geom_text(aes(label = paste0(n, " yrs\n(", round(pct, 0), "%)")), vjust = -0.3, size = 3.5) +
  scale_fill_manual(
    values = c(
      "Hit"          = "darkgreen",
      "Miss"         = PORTFOLIO_COLOURS$accent,
      "False Alarm"  = "#F4B942",
      "Correct Null" = PORTFOLIO_COLOURS$steel
    ),
    guide = "none"
  ) +
  labs(
    title    = "Trigger Performance: Contingency Table (1981-2023)",
    subtitle = "Hit = trigger fired AND real loss | Miss = real loss, no trigger (basis risk Type II)",
    x = NULL, y = "Number of Years"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# OBJECT 3 — chart_basis_risk (basis risk decomposition)
# ---------------------------------------------------------------------------

basis_m  <- backtest_results$basis_risk_metrics
basis_df <- tibble::tibble(
  metric = c("Basis Risk\nRatio", "Type I Error\n(False Alarm)", "Type II Error\n(Miss Rate)"),
  value  = c(basis_m$basis_risk_ratio, basis_m$type_i_error_rate, basis_m$type_ii_error_rate) * 100,
  label  = paste0(
    round(c(basis_m$basis_risk_ratio, basis_m$type_i_error_rate, basis_m$type_ii_error_rate) * 100, 1),
    "%"
  )
)

chart_basis_risk <- ggplot(basis_df, aes(x = metric, y = value, fill = metric)) +
  geom_col(width = 0.6) +
  geom_text(aes(label = label), vjust = -0.4, size = 4.5, fontface = "bold") +
  scale_fill_manual(
    values = c(
      "Basis Risk\nRatio"         = PORTFOLIO_COLOURS$navy,
      "Type I Error\n(False Alarm)" = "#F4B942",
      "Type II Error\n(Miss Rate)"  = PORTFOLIO_COLOURS$accent
    ),
    guide = "none"
  ) +
  scale_y_continuous(limits = c(0, 115), labels = scales::label_percent(scale = 1)) +
  labs(
    title    = "Basis Risk Decomposition",
    subtitle = "Basis Risk Ratio = (False Alarms + Misses) / Total Years — the headline metric",
    x = NULL, y = "Rate (%)"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# OBJECT 4 — chart_payout_comparison (binary vs linear annual payouts)
# ---------------------------------------------------------------------------

payout_long <- backtest_results$annual_payouts |>
  dplyr::select(year, payout_binary, payout_linear) |>
  tidyr::pivot_longer(
    cols       = c(payout_binary, payout_linear),
    names_to   = "structure",
    values_to  = "payout_usd"
  ) |>
  dplyr::mutate(
    structure = dplyr::recode(
      structure,
      "payout_binary" = "Binary ($10M flat)",
      "payout_linear" = "Linear (up to $25M)"
    )
  )

chart_payout_comparison <- ggplot(payout_long, aes(x = year, y = payout_usd / 1e6, colour = structure)) +
  geom_line(linewidth = 0.8) +
  geom_point(data = dplyr::filter(payout_long, payout_usd > 0), size = 2) +
  scale_colour_manual(
    values = c(
      "Binary ($10M flat)"  = PORTFOLIO_COLOURS$navy,
      "Linear (up to $25M)" = PORTFOLIO_COLOURS$accent
    ),
    name = NULL
  ) +
  scale_y_continuous(labels = scales::label_dollar(suffix = "M")) +
  labs(
    title    = "Annual Payout: Binary vs Linear Structure (1981-2023)",
    subtitle = "Both structures triggered by the same 85th pct threshold; linear scales with index severity",
    x = NULL, y = "Annual Payout (USD Millions)"
  ) +
  theme_portfolio() +
  theme(legend.position = "top")

# ---------------------------------------------------------------------------
# OBJECT 5 — chart_aep_curve (loss exceedance probability curve)
# ---------------------------------------------------------------------------

chart_aep_curve <- ggplot(
  monte_carlo_results$aep_curve,
  aes(x = payout_binary_usd / 1e6, y = exceedance_prob)
) +
  geom_line(colour = PORTFOLIO_COLOURS$navy, linewidth = 1.2) +
  geom_line(
    aes(x = payout_linear_usd / 1e6),
    colour   = PORTFOLIO_COLOURS$accent,
    linewidth = 1.2,
    linetype = "dashed"
  ) +
  scale_x_continuous(labels = scales::label_dollar(suffix = "M")) +
  scale_y_continuous(
    labels = scales::label_percent(),
    trans  = "log10",
    breaks = c(0.01, 0.05, 0.10, 0.25, 0.50)
  ) +
  annotate(
    "text",
    x = max(monte_carlo_results$aep_curve$payout_binary_usd / 1e6) * 0.5,
    y = 0.02, label = "Binary",
    colour = PORTFOLIO_COLOURS$navy, fontface = "bold"
  ) +
  annotate(
    "text",
    x = max(monte_carlo_results$aep_curve$payout_linear_usd / 1e6) * 0.5,
    y = 0.01, label = "Linear",
    colour = PORTFOLIO_COLOURS$accent, fontface = "bold"
  ) +
  labs(
    title    = "Annual Loss Exceedance Probability Curve (10,000 Monte Carlo Iterations)",
    subtitle = "Probability that annual payout exceeds a given level — log scale on Y axis",
    x = "Annual Payout (USD Millions)", y = "Exceedance Probability"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# OBJECT 6 — chart_event_validation (named event dot plot)
# ---------------------------------------------------------------------------

ev_df <- backtest_results$event_validation |>
  dplyr::mutate(
    event_label          = paste0(event_name, "\n(", event_year, ")"),
    trigger_fired_event  = as.character(trigger_fired_event)
  )

chart_event_validation <- ggplot(
  ev_df,
  aes(
    x      = index_at_event,
    y      = reorder(event_label, index_at_event),
    colour = trigger_fired_event,
    size   = loss_usd_mn / 1000
  )
) +
  geom_point() +
  geom_vline(
    xintercept = trigger_spec$trigger_threshold_mm,
    linetype   = "dashed",
    colour     = PORTFOLIO_COLOURS$navy,
    linewidth  = 0.8
  ) +
  annotate(
    "text",
    x = trigger_spec$trigger_threshold_mm + 5,
    y = 0.5, label = "Trigger\nThreshold",
    hjust = 0, colour = PORTFOLIO_COLOURS$navy, size = 3
  ) +
  scale_colour_manual(
    values = c("TRUE" = "darkgreen", "FALSE" = PORTFOLIO_COLOURS$accent),
    labels = c("TRUE" = "Trigger fired", "FALSE" = "No trigger (miss)"),
    name   = NULL
  ) +
  scale_size_continuous(name = "Loss (USD Bn)", range = c(3, 10)) +
  scale_x_continuous(labels = scales::label_number(suffix = " mm")) +
  labs(
    title    = "Named Historical Flood Events: Index vs Trigger Threshold",
    subtitle = "Dot size proportional to estimated insured loss; dashed line = 85th pct trigger threshold",
    x = "Max 30-Day Cumulative Rainfall (mm)", y = NULL
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# SMOKE TESTS
# ---------------------------------------------------------------------------

stopifnot(
  inherits(chart_rainfall_ts,       "ggplot"),
  inherits(chart_contingency,       "ggplot"),
  inherits(chart_basis_risk,        "ggplot"),
  inherits(chart_payout_comparison, "ggplot"),
  inherits(chart_aep_curve,         "ggplot"),
  inherits(chart_event_validation,  "ggplot")
)
message("05_visualise.R: all 6 chart objects created successfully")
