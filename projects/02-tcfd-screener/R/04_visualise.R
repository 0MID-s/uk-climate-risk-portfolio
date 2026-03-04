# projects/02-tcfd-screener/R/04_visualise.R
# Visualisations and tables for TCFD Climate Risk Screener report — Phase 2
#
# Purpose:
#   Creates all 7 chart and table objects for embedding in tcfd_screener_report.qmd:
#     chart_heatmap        — 30-asset x 6-column scenario/horizon risk matrix (centrepiece)
#     chart_sector_bar     — transition risk comparison: NZ2050 vs Current Policies
#     chart_combined_rank  — combined physical + transition horizontal bar chart
#     chart_lollipop_delta — physical risk escalation lollipop (SSP5-8.5 x 2080)
#     table_materiality    — 6-row TCFD materiality assessment (kableExtra)
#     table_combined_top10 — top 10 assets by combined risk score (kableExtra)
#     map_leaflet          — updated Leaflet map coloured by combined_tier
#
# Follows Phase 1 06_visualise.R pattern:
#   - All library() calls at top
#   - source() shared utils
#   - Load all RDS data
#   - Build each object and assign to named variable
#   - stopifnot() smoke tests at end
#   - message() confirmation on success
#
# Called by: tcfd_screener_report.qmd via source() in setup chunk

library(here)
library(dplyr)
library(tidyr)
library(ggplot2)
library(scales)
library(kableExtra)
library(leaflet)
library(purrr)

source(here::here("shared/R/utils.R"))

# ---------------------------------------------------------------------------
# Load data
# ---------------------------------------------------------------------------

portfolio_p2_physical   <- readRDS(here::here("projects/02-tcfd-screener/data/portfolio_p2_physical.rds"))
portfolio_p2_transition <- readRDS(here::here("projects/02-tcfd-screener/data/portfolio_p2_transition.rds"))
portfolio_p2_combined   <- readRDS(here::here("projects/02-tcfd-screener/data/portfolio_p2_combined.rds"))
portfolio_scored        <- readRDS(here::here("projects/01-multi-hazard/data/portfolio_scored.rds"))

message(
  "04_visualise.R: data loaded — ",
  "physical: ", nrow(portfolio_p2_physical), " rows | ",
  "transition: ", nrow(portfolio_p2_transition), " rows | ",
  "combined: ", nrow(portfolio_p2_combined), " rows | ",
  "scored: ", nrow(portfolio_scored), " rows"
)

# ---------------------------------------------------------------------------
# OBJECT 1: chart_heatmap — centrepiece scenario x horizon risk matrix
# ---------------------------------------------------------------------------

# Explicit column level order (must not use alphabetical — breaks layout)
HEATMAP_LEVELS <- c(
  "Moderate Transition\n2030",
  "Moderate Transition\n2050",
  "Moderate Transition\n2080",
  "High Emissions\n2030",
  "High Emissions\n2050",
  "High Emissions\n2080"
)

# Prepare heatmap data
heatmap_data <- portfolio_p2_physical |>
  dplyr::mutate(
    scenario_label = dplyr::case_when(
      scenario == "SSP245" ~ "Moderate Transition",
      scenario == "SSP585" ~ "High Emissions",
      TRUE ~ scenario
    ),
    col_label = paste0(scenario_label, "\n", horizon)
  ) |>
  dplyr::mutate(
    col_label = factor(col_label, levels = HEATMAP_LEVELS)
  )

# Order asset rows by SSP585 x 2080 composite_delta descending (highest risk at top)
asset_order <- heatmap_data |>
  dplyr::filter(scenario == "SSP585", horizon == "2080") |>
  dplyr::arrange(dplyr::desc(composite_delta)) |>
  dplyr::pull(name)

# Set name as factor with reversed levels so highest risk appears at top of chart
heatmap_data <- heatmap_data |>
  dplyr::mutate(
    name = factor(name, levels = rev(asset_order))
  )

chart_heatmap <- ggplot(
  heatmap_data,
  aes(x = col_label, y = name, fill = risk_tier_fwd)
) +
  geom_tile(colour = "white", linewidth = 0.5) +
  geom_text(
    aes(label = sprintf("+%.2f", composite_delta)),
    colour   = "white",
    size     = 2.8,
    fontface = "bold"
  ) +
  scale_fill_manual(values = RISK_PALETTE, drop = FALSE, name = "Risk Tier") +
  labs(
    title    = "Portfolio Physical Risk: Scenario x Horizon Matrix",
    subtitle = "Forward risk tier under each scenario, with composite score delta from current baseline",
    x = NULL,
    y = NULL
  ) +
  theme_portfolio() +
  theme(
    axis.text.x    = element_text(size = 9, hjust = 0.5),
    axis.text.y    = element_text(size = 7),
    legend.position = "bottom"
  )

message("04_visualise.R: chart_heatmap created")

# ---------------------------------------------------------------------------
# OBJECT 2: chart_sector_bar — transition risk comparison (NZ2050 vs CP)
# ---------------------------------------------------------------------------

# Pivot to long format: two pathway rows per asset-sector
sector_bar_data <- portfolio_p2_transition |>
  dplyr::mutate(
    NZ2050_mid = (reg_cost_nz2050_low + reg_cost_nz2050_high) / 2,
    CP_mid     = (reg_cost_cp_low     + reg_cost_cp_high)     / 2
  ) |>
  tidyr::pivot_longer(
    cols      = c(NZ2050_mid, CP_mid),
    names_to  = "pathway",
    values_to = "cost_mid"
  ) |>
  dplyr::mutate(
    pathway = dplyr::recode(pathway,
      NZ2050_mid = "NZ2050",
      CP_mid     = "CP"
    )
  ) |>
  dplyr::group_by(sector, pathway) |>
  dplyr::summarise(mean_cost = mean(cost_mid, na.rm = TRUE), .groups = "drop")

# Convert PORTFOLIO_COLOURS list to named vector for scale_fill_manual
sector_colours <- unlist(PORTFOLIO_COLOURS)

chart_sector_bar <- ggplot(
  sector_bar_data,
  aes(x = sector, y = mean_cost, fill = sector)
) +
  geom_col() +
  coord_flip() +
  facet_wrap(
    ~pathway,
    labeller = as_labeller(c(NZ2050 = "Net Zero 2050", CP = "Current Policies"))
  ) +
  scale_y_continuous(labels = scales::label_dollar(scale = 1e-6, suffix = "M")) +
  scale_fill_manual(values = sector_colours) +
  labs(
    title    = "Transition Risk: Mean Annual Regulatory Cost by Sector and Pathway",
    subtitle = "Indicative cost exposure under IEA Net Zero 2050 vs Current Policies carbon price trajectories",
    x    = NULL,
    y    = "Mean Annual Regulatory Cost (USD, millions)",
    fill = "Sector"
  ) +
  theme_portfolio()

message("04_visualise.R: chart_sector_bar created")

# ---------------------------------------------------------------------------
# OBJECT 3: chart_combined_rank — combined risk horizontal bar chart
# ---------------------------------------------------------------------------

# portfolio_p2_combined already sorted by combined_score desc
# Set name as factor with reversed levels so highest risk appears at top
combined_rank_data <- portfolio_p2_combined |>
  dplyr::mutate(
    name = factor(name, levels = rev(portfolio_p2_combined$name))
  )

chart_combined_rank <- ggplot(
  combined_rank_data,
  aes(x = name, y = combined_score, fill = combined_tier)
) +
  geom_col() +
  coord_flip() +
  scale_fill_manual(values = RISK_PALETTE, drop = FALSE, name = "Combined Risk Tier") +
  scale_y_continuous(limits = c(0, 1)) +
  labs(
    title    = "Combined Physical + Transition Risk Score by Asset",
    subtitle = "60% physical risk delta (SSP5-8.5 x 2080) + 40% transition regulatory cost (NZ2050 mid-point)",
    x = NULL,
    y = "Combined Risk Score [0-1]"
  ) +
  theme_portfolio() +
  theme(axis.text.y = element_text(size = 7))

message("04_visualise.R: chart_combined_rank created")

# ---------------------------------------------------------------------------
# OBJECT 4: chart_lollipop_delta — physical risk escalation (SSP585 x 2080)
# ---------------------------------------------------------------------------

lollipop_data <- portfolio_p2_physical |>
  dplyr::filter(scenario == "SSP585", horizon == "2080") |>
  dplyr::arrange(dplyr::desc(composite_delta)) |>
  dplyr::mutate(
    name = factor(name, levels = rev(name))
  )

chart_lollipop_delta <- ggplot(
  lollipop_data,
  aes(x = name, y = composite_delta, colour = risk_tier_fwd)
) +
  geom_segment(
    aes(xend = name, y = 0, yend = composite_delta),
    linewidth = 0.8
  ) +
  geom_point(size = 3) +
  coord_flip() +
  scale_colour_manual(values = RISK_PALETTE, drop = FALSE, name = "Forward Risk Tier") +
  labs(
    title    = "Physical Risk Escalation by Asset (SSP5-8.5 x 2080)",
    subtitle = "Composite score delta from current baseline",
    x = NULL,
    y = "Delta from Current Baseline"
  ) +
  theme_portfolio() +
  theme(axis.text.y = element_text(size = 7))

message("04_visualise.R: chart_lollipop_delta created")

# ---------------------------------------------------------------------------
# OBJECT 5: table_materiality — TCFD materiality assessment (kableExtra)
# ---------------------------------------------------------------------------

materiality_df <- tibble::tibble(
  `Risk Type`  = c(
    "Physical — Heat",
    "Physical — Flood",
    "Physical — Wind",
    "Transition — Carbon Price",
    "Transition — Stranded Assets",
    "Liability — Regulatory Disclosure"
  ),
  Likelihood  = c("High",     "High",     "Moderate", "High",     "Moderate", "Low"),
  Magnitude   = c("High",     "Moderate", "Moderate", "Moderate", "High",     "Low"),
  `Material?` = c("Yes",      "Yes",      "Yes",      "Yes",      "Yes",      "No")
)

table_materiality <- kbl(
  materiality_df,
  format  = "html",
  caption = "Materiality Assessment"
) |>
  kable_styling(
    bootstrap_options = c("striped", "hover"),
    full_width        = FALSE,
    position          = "left"
  )

message("04_visualise.R: table_materiality created")

# ---------------------------------------------------------------------------
# OBJECT 6: table_combined_top10 — top 10 assets by combined risk (kableExtra)
# ---------------------------------------------------------------------------

table_combined_top10 <- portfolio_p2_combined |>
  dplyr::slice_head(n = 10) |>
  dplyr::select(
    name,
    sector,
    combined_score,
    combined_tier,
    transition_cost_label,
    stranded_flag
  ) |>
  dplyr::mutate(
    combined_score = round(combined_score, 3),
    stranded_flag  = ifelse(stranded_flag, "Yes", "No")
  ) |>
  dplyr::rename(
    Asset                   = name,
    Sector                  = sector,
    Score                   = combined_score,
    Tier                    = combined_tier,
    `Regulatory Cost (NZ2050)` = transition_cost_label,
    `Stranded?`             = stranded_flag
  ) |>
  kbl(
    format  = "html",
    caption = "Top 10 Assets by Combined Risk Score"
  ) |>
  kable_styling(
    bootstrap_options = c("striped", "hover"),
    full_width        = FALSE
  )

message("04_visualise.R: table_combined_top10 created")

# ---------------------------------------------------------------------------
# OBJECT 7: map_leaflet — updated Leaflet map with combined_tier colours
# ---------------------------------------------------------------------------

# Join portfolio_scored (lat/lon/value) with portfolio_p2_combined (combined risk)
map_data <- dplyr::left_join(
  portfolio_scored |>
    dplyr::select(asset_id, name, sector, lat, lon, asset_value_usd),
  portfolio_p2_combined |>
    dplyr::select(asset_id, combined_score, combined_tier, stranded_flag),
  by = "asset_id"
)

# Colour factor palette using RISK_PALETTE — consistent with ggplot2 charts
pal <- leaflet::colorFactor(
  palette = unname(RISK_PALETTE[c("low", "medium", "high", "critical")]),
  levels  = c("low", "medium", "high", "critical"),
  domain  = map_data$combined_tier
)

map_leaflet <- leaflet::leaflet(map_data) |>
  leaflet::addProviderTiles("CartoDB.Positron") |>
  leaflet::addCircleMarkers(
    lng         = ~lon,
    lat         = ~lat,
    radius      = ~sqrt(asset_value_usd / 1e8) * 3,
    color       = ~pal(combined_tier),
    fillColor   = ~pal(combined_tier),
    fillOpacity = 0.8,
    stroke      = TRUE,
    weight      = 1,
    popup       = ~paste0(
      "<b>", name, "</b><br>",
      "Sector: ", sector, "<br>",
      "Combined Score: ", round(combined_score, 3), "<br>",
      "Tier: ", combined_tier, "<br>",
      "Stranded: ", ifelse(stranded_flag, "Yes", "No")
    )
  ) |>
  leaflet::addLegend(
    "bottomright",
    pal    = pal,
    values = ~combined_tier,
    title  = "Combined Risk Tier"
  )

# NOTE: Return map_leaflet directly — do NOT use saveWidget()
# saveWidget() causes blank map output with embed-resources: true in Quarto
message("04_visualise.R: map_leaflet created")

# ---------------------------------------------------------------------------
# SMOKE TESTS — all 7 objects must exist and be of correct class
# ---------------------------------------------------------------------------

stopifnot(
  "chart_heatmap must be ggplot"        = inherits(chart_heatmap,        "ggplot"),
  "chart_sector_bar must be ggplot"     = inherits(chart_sector_bar,     "ggplot"),
  "chart_combined_rank must be ggplot"  = inherits(chart_combined_rank,  "ggplot"),
  "chart_lollipop_delta must be ggplot" = inherits(chart_lollipop_delta, "ggplot"),
  "table_materiality must be kable"     = inherits(table_materiality,    c("kableExtra", "knitr_kable")),
  "table_combined_top10 must be kable"  = inherits(table_combined_top10, c("kableExtra", "knitr_kable")),
  "map_leaflet must be leaflet"         = inherits(map_leaflet,          "leaflet")
)

message("04_visualise.R: all 7 chart and table objects created successfully")
