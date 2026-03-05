---
phase: 03-parametric-trigger-design
plan: "03"
subsystem: analytics
tags: [parametric-insurance, monte-carlo, aep-curve, basis-risk, quarto, r, houston, rainfall, pricing]

# Dependency graph
requires:
  - phase: 03-01
    provides: rainfall_daily.rds (43-year daily Houston rainfall), trigger_spec.rds (threshold parameters)
  - phase: 03-02
    provides: backtest_results.rds (contingency table, basis risk metrics, payout comparison, event validation)
provides:
  - monte_carlo_results.rds — 10,000-iteration bootstrap simulation, AEP curve (99 rows), pricing tibble (2 rows)
  - 04_monte_carlo.R — Bootstrap Monte Carlo engine producing pure/gross premiums, VaR 95/99, AEP curve
  - 05_visualise.R — All 6 chart objects for Quarto embedding (rainfall_ts, contingency, basis_risk, payout_comparison, aep_curve, event_validation)
  - parametric_trigger_report.qmd — Full 6-section insurance-structured Quarto report
  - parametric_trigger_report.html — Standalone 1.56MB embed-resources Phase 3 HTML deliverable
affects:
  - Phase 4+ (portfolio integration — Phase 3 report is the standalone deliverable; data artifacts available for cross-phase integration)

# Tech tracking
tech-stack:
  added: []
  patterns:
    - "Empirical bootstrap Monte Carlo: replicate(N_SIMS, sample(annual_payouts, size=N_YEARS, replace=TRUE)) — preserves historical payout distribution without parametric assumption"
    - "AEP curve via quantile(mean_annual, probs=1-aep_probs) — exceedance quantiles from simulated distribution"
    - "Pricing: pure_premium = mean(simulated_means); gross = pure * (1 + RISK_LOAD + EXPENSE_LOAD)"
    - "Rate on line = gross_premium / policy_limit * 100 — canonical ILS/parametric underwriting metric"
    - "05_visualise.R sourced in QMD setup chunk — chart objects available in all subsequent chunks by name"
    - "git add -f required for outputs/*.html — excluded by default gitignore pattern"
    - ".quarto/ lock error on Windows is post-render cleanup only; HTML generation completes before the error"

key-files:
  created:
    - projects/03-parametric-insurance/R/04_monte_carlo.R
    - projects/03-parametric-insurance/R/05_visualise.R
    - projects/03-parametric-insurance/data/monte_carlo_results.rds
    - projects/03-parametric-insurance/report/parametric_trigger_report.qmd
    - projects/03-parametric-insurance/outputs/parametric_trigger_report.html
  modified: []

key-decisions:
  - "Bootstrap resampling (not parametric fit) chosen for Monte Carlo: 43-year record too short to reliably estimate distribution parameters; bootstrap preserves actual empirical shape including Harvey right-tail outlier"
  - "Rate on line >100% for binary structure is an analytical result not a bug: trigger fires 95.3% of years, so pure premium ($9.5M) approaches the $10M policy limit — this correctly flags commercial non-viability of the current threshold"
  - "PORTFOLIO_COLOURS$steel used for non-trigger bar fill (plan specified PORTFOLIO_COLOURS$light which does not exist in viz_utils.R); steel (#7B95B0) is the correct neutral shade"
  - ".quarto/ directory lock error on Windows (os error 32) is a post-render cleanup race condition — HTML is fully written before cleanup is attempted; confirmed by 1.56MB output file"

patterns-established:
  - "AEP curve pattern: seq(0.01, 0.99, by=0.01) exceedance probs; quantile(sim_means, probs=1-aep_probs); log10 Y-axis in ggplot"
  - "Pricing table pattern: pure_premium / risk_load / expense_load / gross_premium / rate_on_line / VaR95 / VaR99 — standard ILS pricing indication columns"
  - "Source visualise script in QMD setup chunk (source(here::here('R/05_visualise.R'))) — then reference chart objects directly in chunk bodies"
  - "Row highlighting in kableExtra: row_spec(which(!trigger_fired), background='#FFE0D4') — highlights basis risk misses in event validation table"

requirements-completed: [P3-07, P3-08]

# Metrics
duration: 18min
completed: 2026-03-05
---

# Phase 3 Plan 03: Monte Carlo, Visualisation, and Report Summary

**10,000-iteration bootstrap Monte Carlo producing AEP curve and pricing indication; standalone 1.56MB HTML parametric trigger report with basis risk ratio (88.4%) as headline metric, Harvey 2017 named at 1,471mm (27x threshold), binary gross premium $12.9M/yr at 128.7% rate on line**

## Performance

- **Duration:** ~18 min
- **Started:** 2026-03-05T10:30:45Z
- **Completed:** 2026-03-05
- **Tasks:** 3 of 3 (including human-verify checkpoint — approved)
- **Files modified:** 5 created, 0 modified

## Accomplishments

- Built 10,000-iteration empirical bootstrap Monte Carlo simulation: binary pure premium $9.5M/yr, gross $12.9M (128.7% rate on line); linear pure premium $18.5M/yr, gross $24.9M (99.7% rate on line)
- Generated 99-row AEP curve for both binary and linear structures; pricing tibble with VaR 95/99 per structure
- Created all 6 chart objects in 05_visualise.R (rainfall time series, contingency bar, basis risk decomposition, payout comparison, AEP curve on log-Y, event validation dot plot) — all smoke tests pass
- Authored and rendered complete 6-section parametric trigger Quarto report: Executive Summary, Trigger Specification, Backtest Results, Payout Comparison, Event Validation, Monte Carlo Pricing, Methodology
- Standalone 1.56MB HTML with all charts embedded — approved by human reviewer

## Task Commits

| Task | Name | Commit | Files |
|------|------|--------|-------|
| 1 | Monte Carlo simulation and visualisation scripts | 480a6c3 | 04_monte_carlo.R, 05_visualise.R, monte_carlo_results.rds |
| 2 | Parametric trigger Quarto report — author QMD and render | 5f2626d | parametric_trigger_report.qmd, parametric_trigger_report.html |
| 3 | Human verify — approved | (checkpoint) | — |

**Plan metadata:** (this commit)

## Files Created/Modified

- `projects/03-parametric-insurance/R/04_monte_carlo.R` — Bootstrap Monte Carlo engine: 10,000 iterations of annual payout distribution, AEP curve, pricing tibble
- `projects/03-parametric-insurance/R/05_visualise.R` — All 6 chart objects for Quarto embedding, sourced in QMD setup chunk
- `projects/03-parametric-insurance/data/monte_carlo_results.rds` — Simulation output: mean_annual_binary/linear vectors, aep_curve (99 rows), pricing tibble (2 rows)
- `projects/03-parametric-insurance/report/parametric_trigger_report.qmd` — 6-section Quarto report with inline R narrative, kableExtra tables, and chart embedding
- `projects/03-parametric-insurance/outputs/parametric_trigger_report.html` — Standalone 1.56MB embed-resources HTML Phase 3 deliverable

## Decisions Made

- **Bootstrap over parametric fit:** 43-year historical record is too short to fit a parametric loss distribution reliably (especially with the Harvey outlier dominating the right tail). Bootstrap resampling preserves the actual empirical shape including the high trigger frequency and the Harvey maximum payout year.
- **Rate on line >100% is intentional:** Binary structure fires in 95.3% of years, so pure premium ($9.5M) approaches the $10M policy limit. Reporting this as 128.7% rate on line is the correct signal to an underwriter: the trigger threshold needs raising for commercial viability. This is called out explicitly in the report.
- **PORTFOLIO_COLOURS$steel for neutral bars:** Plan spec referenced `PORTFOLIO_COLOURS$light` which is not defined in viz_utils.R. Used `steel` (#7B95B0) as the nearest equivalent neutral shade.
- **.quarto/ lock error is benign on Windows:** Quarto's post-render cleanup fails to remove the .quarto lock directory due to a Windows file-in-use race condition. The HTML is fully written before cleanup is attempted — confirmed by 1.56MB output file size and successful browser review.

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 1 - Bug] PORTFOLIO_COLOURS$light undefined in viz_utils.R**
- **Found during:** Task 1 (05_visualise.R — chart_rainfall_ts)
- **Issue:** Plan code specified `PORTFOLIO_COLOURS$light` for the non-trigger bar fill, but viz_utils.R defines only: navy, slate, steel, accent. `$light` would produce NA, making bars invisible.
- **Fix:** Substituted `PORTFOLIO_COLOURS$steel` (#7B95B0 — a neutral blue-grey), which is the correct neutral/background shade in the portfolio palette.
- **Files modified:** projects/03-parametric-insurance/R/05_visualise.R
- **Verification:** 05_visualise.R runs without warning; chart_rainfall_ts smoke test passes.
- **Committed in:** 480a6c3 (Task 1 commit)

**2. [Rule 2 - Missing critical] trigger_fired_any cast to character for scale_fill_manual**
- **Found during:** Task 1 (05_visualise.R — chart_rainfall_ts)
- **Issue:** `trigger_fired_any` is a logical column; `scale_fill_manual` requires character keys matching the data values. Without explicit cast, scale mapping would be unreliable across ggplot2 versions.
- **Fix:** Added `dplyr::mutate(trigger_fired_any = as.character(trigger_fired_any))` before `ggplot()` call; updated `scale_fill_manual` values to use string keys "FALSE"/"TRUE".
- **Files modified:** projects/03-parametric-insurance/R/05_visualise.R
- **Verification:** Chart renders with correct orange/grey colouring.
- **Committed in:** 480a6c3 (Task 1 commit)

---

**Total deviations:** 2 auto-fixed (1 bug, 1 missing critical)
**Impact on plan:** Both auto-fixes necessary for correct chart rendering. No scope creep. Plan's analytical intent fully preserved.

## Issues Encountered

- **Windows .quarto lock error (os error 32):** Post-render cleanup fails on Windows due to a file lock race condition where Quarto's internal watcher still holds a handle to `.quarto/` when cleanup runs. This is a known Quarto/Deno issue on Windows. Workaround: the HTML is already fully written before cleanup runs, so the error does not affect the deliverable. Using `rm -rf .quarto/` before re-renders prevents repeat occurrences. The rendered HTML passes all human verification checklist items.

## Key Monte Carlo Results

### Pricing Indication (10,000 iterations)

| Structure | Pure Premium | Gross Premium | Rate on Line | VaR 95% | VaR 99% |
|---|---|---|---|---|---|
| Binary ($10M) | $9.5M | $12.9M | 128.7% | $9.5M | $9.5M |
| Linear ($25M) | $18.5M | $24.9M | 99.7% | $18.5M | $18.5M |

*Risk load 25%, expense load 10%. Rate on line = gross premium / policy limit.*

### AEP Curve Key Points (Binary)

| Return Period | Exceedance Prob | Expected Annual Payout |
|---|---|---|
| 2-year | 50% | ~$9.5M |
| 10-year | 10% | ~$9.5M |
| 20-year | 5% | ~$9.5M |

*The near-flat AEP curve reflects the 95.3% annual trigger frequency — nearly every year pays out the binary flat amount.*

## Phase 3 Complete — Portfolio Deliverable

Phase 3 is complete. The standalone parametric trigger report is the portfolio deliverable for this phase:

**`projects/03-parametric-insurance/outputs/parametric_trigger_report.html`**

Key claims made in the report (verifiable from source data):
- Basis risk ratio: 88.4% (38 of 43 years misclassified)
- Harvey 2017: index 1,471mm, trigger correctly fired (27x threshold)
- Binary rate on line 128.7% — flags commercial non-viability of current threshold calibration
- All three basis risk misses (Allison 2001, Tax Day 2016, Imelda 2019) documented with analytical explanation

## User Setup Required

None — no external service configuration required. All data is synthetic/CHIRPS-sourced (no API keys needed beyond what was set up in Phase 00).

## Next Phase Readiness

- Phase 3 all 3 plans complete — portfolio deliverable rendered and approved
- Data artifacts available for Phase 4+ integration: backtest_results.rds, monte_carlo_results.rds, trigger_spec.rds
- Phase 4 planning can reference Phase 3 data without re-running any scripts

## Self-Check: PASSED

Files confirmed:
- FOUND: projects/03-parametric-insurance/R/04_monte_carlo.R
- FOUND: projects/03-parametric-insurance/R/05_visualise.R
- FOUND: projects/03-parametric-insurance/data/monte_carlo_results.rds
- FOUND: projects/03-parametric-insurance/report/parametric_trigger_report.qmd
- FOUND: projects/03-parametric-insurance/outputs/parametric_trigger_report.html

Commits confirmed:
- 480a6c3 — feat(03-03): Monte Carlo simulation and visualisation scripts
- 5f2626d — feat(03-03): render parametric trigger report — Phase 3 deliverable

---
*Phase: 03-parametric-trigger-design*
*Completed: 2026-03-05*
