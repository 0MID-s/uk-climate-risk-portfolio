# projects/01-multi-hazard/R/06_visualise.R
# Visualisation layer for the Asset Physical Risk Scorer.
#
# Produces five chart/table objects for embedding in physical_risk_report.qmd:
#   map_leaflet      — interactive Leaflet map (CartoDB.Positron)
#   chart_lollipop   — lollipop chart, assets ranked by composite score
#   chart_hev_bar    — HEV stacked bar decomposition
#   chart_tornado    — sensitivity tornado diagram
#   table_eal_top10  — kableExtra HTML table, top-10 EAL assets
#
# This script is sourced by the Quarto report setup chunk:
#   source(here::here("projects/01-multi-hazard/R/06_visualise.R"))
#
# All ggplot2 charts use theme_portfolio() and PORTFOLIO_COLOURS/RISK_PALETTE
# from shared/R/viz_utils.R (loaded via shared/R/utils.R).

library(here)
library(dplyr)
library(ggplot2)
library(scales)
library(leaflet)
library(kableExtra)
library(tidyr)

# ---------------------------------------------------------------------------
# Load shared utilities (PORTFOLIO_COLOURS, RISK_PALETTE, theme_portfolio)
# ---------------------------------------------------------------------------
source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# Load scored portfolio (output of 04_compute_eal.R)
# ---------------------------------------------------------------------------
portfolio_scored <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

# Ensure risk_tier is an ordered factor for legend ordering
portfolio_scored <- portfolio_scored |>
  mutate(risk_tier = factor(risk_tier, levels = c("low", "medium", "high", "critical")))

message("06_visualise.R: loaded portfolio_scored — ", nrow(portfolio_scored), " assets")

# ---------------------------------------------------------------------------
# 1. Leaflet interactive map (map_leaflet)
# ---------------------------------------------------------------------------
# Circle markers sized by asset value, coloured by risk tier, popups with EAL

pal_tier <- colorFactor(
  unname(RISK_PALETTE),
  levels = c("low", "medium", "high", "critical")
)

map_leaflet <- leaflet(portfolio_scored) |>
  addProviderTiles("CartoDB.Positron") |>
  addCircleMarkers(
    lng          = ~lon,
    lat          = ~lat,
    radius       = ~pmax(5, sqrt(asset_value_usd / 2e7)),
    fillColor    = ~pal_tier(risk_tier),
    fillOpacity  = 0.80,
    stroke       = TRUE,
    weight       = 1.5,
    color        = "#FFFFFF",
    popup        = ~paste0(
      "<b>", name, "</b><br>",
      "<em>", sector, " | ", city, "</em><br>",
      "Composite score: ", round(composite_score, 2), "<br>",
      "Risk tier: <b>", toupper(as.character(risk_tier)), "</b><br>",
      eal_label, "<br>",
      "<small><em>Indicative only — not for regulatory use</em></small>"
    )
  ) |>
  addLegend(
    "bottomright",
    pal     = pal_tier,
    values  = ~risk_tier,
    title   = "Risk Tier",
    opacity = 0.9
  )

# ---------------------------------------------------------------------------
# 2. Lollipop chart — assets ranked by composite score (chart_lollipop)
# ---------------------------------------------------------------------------
SECTOR_COLOURS <- c(
  "Real Estate"        = PORTFOLIO_COLOURS$navy,
  "Energy & Utilities" = PORTFOLIO_COLOURS$slate,
  "Financial Services" = PORTFOLIO_COLOURS$steel,
  "Industrials"        = PORTFOLIO_COLOURS$accent
)

lollipop_data <- portfolio_scored |>
  arrange(composite_score) |>
  mutate(name = factor(name, levels = name))

chart_lollipop <- ggplot(lollipop_data, aes(x = name, y = composite_score, colour = sector)) +
  geom_segment(
    aes(xend = name, y = 0, yend = composite_score),
    linewidth = 0.7,
    colour    = "#D0D9E0"
  ) +
  geom_point(size = 3) +
  scale_colour_manual(values = SECTOR_COLOURS, name = "Sector") +
  scale_y_continuous(
    limits = c(0, 1),
    labels = label_number(accuracy = 0.01)
  ) +
  coord_flip() +
  labs(
    title    = "Asset Risk Score Ranking",
    subtitle = "Composite HEV score (higher = greater physical risk)",
    x        = NULL,
    y        = "Composite Risk Score"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# 3. HEV stacked bar — decomposition per asset (chart_hev_bar)
# ---------------------------------------------------------------------------
hev_long <- portfolio_scored |>
  arrange(desc(composite_score)) |>
  mutate(name = factor(name, levels = rev(name))) |>
  select(name, H_score, E_score, V_score) |>
  pivot_longer(
    cols      = c(H_score, E_score, V_score),
    names_to  = "component",
    values_to = "score"
  ) |>
  mutate(component = factor(
    component,
    levels = c("H_score", "E_score", "V_score"),
    labels = c("Hazard", "Exposure", "Vulnerability")
  ))

HEV_COLOURS <- c(
  "Hazard"        = PORTFOLIO_COLOURS$navy,
  "Exposure"      = PORTFOLIO_COLOURS$slate,
  "Vulnerability" = PORTFOLIO_COLOURS$steel
)

chart_hev_bar <- ggplot(hev_long, aes(x = name, y = score, fill = component)) +
  geom_col(position = "stack", width = 0.7) +
  scale_fill_manual(values = HEV_COLOURS, name = "Component") +
  scale_y_continuous(labels = label_number(accuracy = 0.01)) +
  coord_flip() +
  labs(
    title    = "HEV Risk Decomposition by Asset",
    subtitle = "Stacked H (Hazard), E (Exposure), V (Vulnerability) sub-scores",
    x        = NULL,
    y        = "Score (stacked components)"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# 4. Tornado sensitivity diagram (chart_tornado)
# ---------------------------------------------------------------------------
sensitivity_data    <- readRDS(here::here("projects/01-multi-hazard/data/sensitivity.rds"))
sensitivity_summary <- sensitivity_data$sensitivity_summary |>
  mutate(weight_scenario = factor(
    weight_scenario,
    levels = weight_scenario[order(abs(mean_delta))]
  ))

chart_tornado <- ggplot(
    sensitivity_summary,
    aes(x = weight_scenario, y = mean_delta, fill = mean_delta > 0)
  ) +
  geom_col(width = 0.6) +
  scale_fill_manual(
    values = c("TRUE"  = PORTFOLIO_COLOURS$navy,
               "FALSE" = PORTFOLIO_COLOURS$accent),
    guide  = "none"
  ) +
  geom_hline(yintercept = 0, colour = PORTFOLIO_COLOURS$text, linewidth = 0.4) +
  scale_y_continuous(labels = label_number(accuracy = 0.001)) +
  coord_flip() +
  labs(
    title    = "Sensitivity to Index Weight Changes",
    subtitle = "Mean portfolio composite score delta when each weight varies \u00b110pp",
    x        = "Weight Scenario",
    y        = "Mean Score Delta vs Default"
  ) +
  theme_portfolio()

# ---------------------------------------------------------------------------
# 5. EAL top-10 table (table_eal_top10)
# ---------------------------------------------------------------------------
eal_top10 <- portfolio_scored |>
  arrange(desc(eal_mid_usd)) |>
  slice_head(n = 10) |>
  select(name, sector, risk_tier, eal_label) |>
  mutate(risk_tier = as.character(risk_tier))

table_eal_top10 <- kbl(
  eal_top10,
  col.names = c("Asset", "Sector", "Risk Tier", "EAL Range (USD/yr)"),
  align     = c("l", "l", "c", "r"),
  caption   = "Top 10 assets by estimated annual loss mid-point"
) |>
  kable_styling(
    bootstrap_options = c("striped", "hover", "condensed"),
    full_width        = FALSE,
    position          = "left"
  ) |>
  column_spec(4, bold = TRUE) |>
  footnote(
    general       = "Indicative only — based on simplified linear damage functions. Not for regulatory use.",
    general_title = "Disclaimer:"
  )

# ---------------------------------------------------------------------------
# Smoke-test: confirm all objects exist and are correct classes
# ---------------------------------------------------------------------------
stopifnot(inherits(map_leaflet,    "leaflet"))
stopifnot(inherits(chart_lollipop, "ggplot"))
stopifnot(inherits(chart_hev_bar,  "ggplot"))
stopifnot(inherits(chart_tornado,  "ggplot"))
stopifnot(is.character(table_eal_top10) || inherits(table_eal_top10, "kableExtra"))

message("06_visualise.R: all 5 visualisation objects created successfully")
