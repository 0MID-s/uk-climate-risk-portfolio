# =============================================================================
# theme_climate_risk.R
# Shared ggplot2 visual theme for UK Climate Risk Consulting Portfolio Suite
# Source this file at the top of each project report:
#   source("../../utils/theme_climate_risk.R")   # from project-1, 2, or 3
#   source("utils/theme_climate_risk.R")          # from root
# =============================================================================

# Font loading — MUST run at source() time, not inside a function.
# showtext must register the font before any ggplot renders.
# (See Pitfall 2: IBM Plex Sans Not Rendering in Plots)
library(showtext)
library(sysfonts)
font_add_google("IBM Plex Sans", "IBM Plex Sans")
showtext_auto()

# =============================================================================
# Colour Palette Constants
# Locked palette — NON-NEGOTIABLE across all three projects.
# Reference these directly rather than hard-coding hex values in charts.
# =============================================================================

climate_colours <- list(
  primary    = "#1B4F72",   # deep ocean blue — titles, primary text, borders
  accent     = "#2E86AB",   # mid teal — low risk, orderly scenario
  warning    = "#E8A838",   # amber — medium risk, disorderly scenario
  danger     = "#C0392B",   # risk red — high risk, hot house scenario
  very_high  = "#7B241C",   # deep red — very high risk (one step above danger)
  background = "#F8F9FA",   # light off-white — panel and plot backgrounds
  text_dark  = "#555555",   # subtitle and axis text
  text_light = "#888888",   # caption text
  grid       = "#E0E0E0"    # horizontal gridline colour
)

# =============================================================================
# Core Theme Function
# =============================================================================

#' Climate Risk ggplot2 Theme
#'
#' Wraps theme_minimal() with consulting-standard overrides: IBM Plex Sans font,
#' horizontal-only gridlines, light background, bottom-centre legend.
#'
#' @param base_size Numeric. Base font size in pt. Default 11.
#'
#' @return A ggplot2 theme object. Apply with: + theme_climate_risk()
#'
#' @examples
#' ggplot(df, aes(x, y)) + geom_col() + theme_climate_risk()
theme_climate_risk <- function(base_size = 11) {
  theme_minimal(base_family = "IBM Plex Sans", base_size = base_size) +
    theme(
      # Gridlines: horizontal only — vertical gridlines add noise, not signal
      panel.grid.major.x   = element_blank(),
      panel.grid.minor     = element_blank(),
      panel.grid.major.y   = element_line(colour = "#E0E0E0", linewidth = 0.4),

      # Background: light off-white for clean print rendering
      panel.background     = element_rect(fill = "#F8F9FA", colour = NA),
      plot.background      = element_rect(fill = "#F8F9FA", colour = NA),

      # Legend: bottom centre — keeps chart area maximised
      legend.position      = "bottom",
      legend.justification = "center",

      # Title hierarchy: bold primary blue → muted subtitle → small grey caption
      plot.title           = element_text(face = "bold", colour = "#1B4F72"),
      plot.subtitle        = element_text(colour = "#555555"),
      plot.caption         = element_text(colour = "#888888", size = 8, hjust = 0),
      plot.caption.position = "plot",

      # Axis text: muted to keep chart data prominent
      axis.text            = element_text(colour = "#555555", size = 9),
      axis.title           = element_text(colour = "#555555", size = 10)
    )
}

# =============================================================================
# Dark Theme Function
# Matches Bloomberg terminal aesthetic: charcoal bg, light text, accent titles.
# =============================================================================

.DARK_BG    <- "#1e2130"
.DARK_GRID  <- "#2e3450"
.DARK_TEXT  <- "#e0e0e0"
.DARK_MUTED <- "#9aa3c0"

#' Climate Risk ggplot2 Dark Theme
#'
#' Dark-background variant of theme_climate_risk(). Produces a Bloomberg terminal
#' aesthetic: charcoal panel background, light axis text, accent-blue titles.
#' Use for all ggplot charts in restyled reports.
#'
#' @param base_size Numeric. Base font size in pt. Default 11.
#' @return A ggplot2 theme object.
theme_climate_risk_dark <- function(base_size = 11) {
  theme_minimal(base_family = "IBM Plex Sans", base_size = base_size) +
    theme(
      panel.grid.major.x    = element_blank(),
      panel.grid.minor      = element_blank(),
      panel.grid.major.y    = element_line(colour = .DARK_GRID, linewidth = 0.4),
      panel.background      = element_rect(fill = .DARK_BG, colour = NA),
      plot.background       = element_rect(fill = .DARK_BG, colour = NA),
      legend.background     = element_rect(fill = .DARK_BG, colour = NA),
      legend.key            = element_rect(fill = .DARK_BG, colour = NA),
      legend.text           = element_text(colour = .DARK_TEXT),
      legend.title          = element_text(colour = .DARK_TEXT),
      legend.position       = "bottom",
      legend.justification  = "center",
      plot.title            = element_text(face = "bold", colour = "#2E86AB"),
      plot.subtitle         = element_text(colour = .DARK_MUTED),
      plot.caption          = element_text(colour = .DARK_MUTED, size = 8, hjust = 0),
      plot.caption.position = "plot",
      axis.text             = element_text(colour = .DARK_TEXT, size = 9),
      axis.title            = element_text(colour = .DARK_TEXT, size = 10),
      axis.line             = element_line(colour = .DARK_GRID)
    )
}

# =============================================================================
# Physical Risk Colour Scales
# Use for: flood risk maps, heat stress charts, coastal hazard categories
# Levels: Low → Medium → High → Very High
# =============================================================================

#' Discrete fill scale for physical risk levels
#'
#' @param ... Additional arguments passed to scale_fill_manual()
#' @return A ggplot2 scale object
scale_fill_physical_risk <- function(...) {
  scale_fill_manual(
    values = c(
      "Low"       = "#2E86AB",
      "Medium"    = "#E8A838",
      "High"      = "#C0392B",
      "Very High" = "#7B241C"
    ),
    ...
  )
}

#' Discrete colour scale for physical risk levels (geom_point / geom_line)
#'
#' @param ... Additional arguments passed to scale_color_manual()
#' @return A ggplot2 scale object
scale_color_physical_risk <- function(...) {
  scale_color_manual(
    values = c(
      "Low"       = "#2E86AB",
      "Medium"    = "#E8A838",
      "High"      = "#C0392B",
      "Very High" = "#7B241C"
    ),
    ...
  )
}

# =============================================================================
# Transition Risk Colour Scales
# Use for: NGFS scenario comparisons (Phase 3 stress test report)
# Scenarios: Orderly → Disorderly → Hot House
# =============================================================================

#' Discrete fill scale for NGFS transition risk scenarios
#'
#' @param ... Additional arguments passed to scale_fill_manual()
#' @return A ggplot2 scale object
scale_fill_transition_risk <- function(...) {
  scale_fill_manual(
    values = c(
      "Orderly"    = "#2E86AB",
      "Disorderly" = "#E8A838",
      "Hot House"  = "#C0392B"
    ),
    ...
  )
}

#' Discrete colour scale for NGFS transition risk scenarios (geom_point / geom_line)
#'
#' @param ... Additional arguments passed to scale_color_manual()
#' @return A ggplot2 scale object
scale_color_transition_risk <- function(...) {
  scale_color_manual(
    values = c(
      "Orderly"    = "#2E86AB",
      "Disorderly" = "#E8A838",
      "Hot House"  = "#C0392B"
    ),
    ...
  )
}

# =============================================================================
# Headline Number Display Helper
# Bloomberg / McKinsey-style pull-quote formatting for executive summaries.
# Returns an HTML <span> for use in Quarto inline R: `r format_headline_gbp(x)`
# =============================================================================

#' Format a GBP value as a large-format executive pull-quote
#'
#' Formats £ values as Bloomberg/McKinsey-style headline statistics with
#' optional risk-level colouring. Returns an HTML span for Quarto inline R.
#'
#' @param value_gbp Numeric. Value in GBP (e.g., 3200000000 for £3.2bn).
#' @param risk_level Character or NULL. One of: "low", "medium", "high",
#'   "very_high". Controls span colour. If NULL, defaults to primary blue.
#'
#' @return Character. HTML span string with inline CSS styling.
#'   Use in Quarto inline R: `r format_headline_gbp(3.2e9, "high")`
#'
#' @examples
#' format_headline_gbp(3200000000)              # £3.2bn in primary blue
#' format_headline_gbp(450000000, "high")       # £450m in risk red
#' format_headline_gbp(22000000, "medium")      # £22m in amber
format_headline_gbp <- function(value_gbp, risk_level = NULL) {
  # Format the number with appropriate scale suffix
  if (value_gbp >= 1e9) {
    formatted <- paste0("\u00a3", round(value_gbp / 1e9, 1), "bn")
  } else if (value_gbp >= 1e6) {
    formatted <- paste0("\u00a3", round(value_gbp / 1e6, 0), "m")
  } else {
    formatted <- paste0("\u00a3", format(value_gbp, big.mark = ","))
  }

  # Colour map: risk level → hex colour
  colour_map <- c(
    low       = "#2E86AB",
    medium    = "#E8A838",
    high      = "#C0392B",
    very_high = "#7B241C"
  )

  # Resolve colour: risk level if valid, otherwise primary blue
  if (!is.null(risk_level) && risk_level %in% names(colour_map)) {
    col <- colour_map[[risk_level]]
  } else {
    col <- "#1B4F72"
  }

  # Return HTML span with Bloomberg-style sizing
  paste0(
    '<span style="font-size:2.2em; font-weight:700; color:', col, ';">',
    formatted,
    '</span>'
  )
}

# =============================================================================
# Usage:
#   source("../../utils/theme_climate_risk.R")   # from project-1, 2, or 3 subdirectory
#   source("utils/theme_climate_risk.R")          # from root
#
# Then apply to any ggplot:
#   ggplot(...) + geom_bar() + theme_climate_risk() + scale_fill_physical_risk()
#
# For executive summary headline numbers in Quarto inline R:
#   `r format_headline_gbp(3.2e9, "high")`
# =============================================================================
