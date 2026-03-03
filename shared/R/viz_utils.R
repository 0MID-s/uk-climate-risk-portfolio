# shared/R/viz_utils.R
# Shared colour palette and ggplot2 theme for the climate risk portfolio.
# Requires packages: ggplot2

# ---------------------------------------------------------------------------
# PORTFOLIO_COLOURS
# ---------------------------------------------------------------------------

#' Named list of brand colours for the climate risk portfolio
#'
#' Use these colours across all project outputs to maintain visual consistency.
#'
#' @format A named list with elements:
#' \describe{
#'   \item{navy}{Primary dark colour for headings and high-risk tiers: "#1B2A4A"}
#'   \item{slate}{Secondary mid-tone for subtitles and axis labels: "#4A6080"}
#'   \item{steel}{Tertiary for intermediate risk tiers: "#7B95B0"}
#'   \item{light}{Pale tone for low-risk tiers and backgrounds: "#C5D4E0"}
#'   \item{accent}{Warm orange for highlights and call-outs: "#E05A2B"}
#'   \item{background}{Off-white panel and plot background: "#F8F9FA"}
#'   \item{text}{Near-black for body text: "#2C2C2C"}
#' }
PORTFOLIO_COLOURS <- list(
  navy       = "#1B2A4A",
  slate      = "#4A6080",
  steel      = "#7B95B0",
  light      = "#C5D4E0",
  accent     = "#E05A2B",
  background = "#F8F9FA",
  text       = "#2C2C2C"
)

# ---------------------------------------------------------------------------
# RISK_PALETTE
# ---------------------------------------------------------------------------

#' Named vector of four risk-tier colours for choropleth maps
#'
#' Ordered from low (pale) to critical (dark navy) to give a perceptually
#' intuitive severity gradient.
RISK_PALETTE <- c(
  "low"      = "#C5D4E0",  # light  — low risk
  "medium"   = "#7B95B0",  # steel
  "high"     = "#4A6080",  # slate
  "critical" = "#1B2A4A"   # navy   — highest risk
)

# ---------------------------------------------------------------------------
# theme_portfolio
# ---------------------------------------------------------------------------

#' ggplot2 theme for the climate risk portfolio
#'
#' A clean, consulting-grade theme built on \code{theme_minimal()} using the
#' navy/slate colour palette defined in \code{PORTFOLIO_COLOURS}.
#'
#' @param base_size   Base font size in points (default 11).
#' @param base_family Base font family (default \code{"sans"}).
#' @return A \code{ggplot2::theme} object that can be added to any ggplot.
#' @examples
#' \dontrun{
#'   ggplot(df, aes(x, y)) + geom_point() + theme_portfolio()
#' }
theme_portfolio <- function(base_size = 11, base_family = "sans") {
  ggplot2::theme_minimal(base_size = base_size, base_family = base_family) +
    ggplot2::theme(
      # Backgrounds
      plot.background  = ggplot2::element_rect(
        fill = PORTFOLIO_COLOURS$background, colour = NA
      ),
      panel.background = ggplot2::element_rect(
        fill = PORTFOLIO_COLOURS$background, colour = NA
      ),

      # Grid lines
      panel.grid.major = ggplot2::element_line(
        colour    = "#D0D9E0",
        linewidth = 0.4
      ),
      panel.grid.minor = ggplot2::element_blank(),

      # Title and subtitle
      plot.title = ggplot2::element_text(
        colour = PORTFOLIO_COLOURS$navy,
        face   = "bold",
        size   = base_size * 1.3
      ),
      plot.subtitle = ggplot2::element_text(
        colour = PORTFOLIO_COLOURS$slate,
        size   = base_size
      ),

      # Axis labels
      axis.title = ggplot2::element_text(
        colour = PORTFOLIO_COLOURS$slate,
        size   = base_size * 0.9
      ),
      axis.text = ggplot2::element_text(
        colour = PORTFOLIO_COLOURS$text
      ),

      # Legend
      legend.position = "bottom",
      legend.title = ggplot2::element_text(
        colour = PORTFOLIO_COLOURS$slate,
        face   = "bold"
      ),

      # Facet strip labels
      strip.text = ggplot2::element_text(
        colour = PORTFOLIO_COLOURS$navy,
        face   = "bold"
      )
    )
}
