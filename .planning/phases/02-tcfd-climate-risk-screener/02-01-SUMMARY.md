---
phase: 02-tcfd-climate-risk-screener
plan: "01"
subsystem: climate-risk-modelling
tags: [r, dplyr, purrr, tidyr, ssp-scenarios, ipcc-ar6, physical-risk, scenario-engine, rds]

# Dependency graph
requires:
  - phase: 01-asset-physical-risk-scorer
    plan: "02"
    provides: "portfolio_scored.rds (30-row HEV+EAL tibble with H_flood, H_heat, H_wind, E_score, V_score, composite_score)"
  - phase: 00-shared-infrastructure
    provides: "shared/R/utils.R (normalise_to_01, here::i_am anchor, shared utilities)"
provides:
  - "projects/02-tcfd-screener/R/ — Phase 2 R scripts directory"
  - "projects/02-tcfd-screener/data/ — Phase 2 intermediate .rds files directory"
  - "projects/02-tcfd-screener/report/ — Phase 2 Quarto report directory"
  - "01_scenario_scores.R — SSP scenario engine with IPCC AR6-calibrated per-hazard multipliers"
  - "portfolio_p2_physical.rds — 180-row long-format tibble (30 assets x 6 scenario-horizon combos)"
affects:
  - "Phase 2 Plans 02 and 03 (transition risk screener, TCFD report) depend on portfolio_p2_physical.rds"
  - "classify_tier() helper must be replicated identically in Plans 02 and 03"

# Tech tracking
tech-stack:
  added:
    - "tidyr 1.3.2 (added to renv.lock via snapshot — used implicitly by dplyr pipeline)"
    - "kableExtra 1.4.0 (added to renv.lock — confirmed present for Plan 03)"
    - "leaflet 2.2.3 (added to renv.lock — confirmed present for Plan 03)"
    - "stringr 1.6.0 (added to renv.lock — confirmed present for Plan 03)"
  patterns:
    - "SSP_MULTIPLIERS list-of-lists: scenario -> horizon -> named numeric vector (flood/heat/wind)"
    - "purrr::map_dfr() nested over scenarios then horizons — produces long-format output in one pass"
    - "pmin() cap applied per H sub-score before averaging — prevents composite overflow without renormalisation"
    - "classify_tier() helper defined locally in each Phase 2 script — identical to Phase 1 case_when+factor() pattern"
    - "Phase 1 data loaded via here::here() reference — no duplication of portfolio_scored.rds"

key-files:
  created:
    - projects/02-tcfd-screener/R/01_scenario_scores.R
    - projects/02-tcfd-screener/data/portfolio_p2_physical.rds
    - projects/02-tcfd-screener/R/.gitkeep
    - projects/02-tcfd-screener/data/.gitkeep
    - projects/02-tcfd-screener/report/.gitkeep
  modified:
    - renv.lock (added tidyr, kableExtra, leaflet, stringr and dependencies)

key-decisions:
  - "pmin() per sub-score not per composite: applying pmin to H_flood/H_heat/H_wind individually (not to composite) ensures delta is always non-negative and preserves correct weighting"
  - "No re-normalisation of H sub-scores after multiplying: renormalising would shift the baseline and cause negative deltas — pmin() cap is the correct guard"
  - "SSP_MULTIPLIERS as list-of-lists: named nested list (scenario -> horizon -> vector) enables clean purrr::map_dfr() iteration without string parsing or conditionals"
  - "classify_tier() replicated locally: Plan spec requires identical function in Plans 02 and 03; defined as local helper (not imported from shared) to make scripts self-contained"
  - "Rscript via source('renv/activate.R'): R 4.5.2 installed but Rscript not in PATH; renv activate required to load project library; all scripts must use this invocation pattern"

patterns-established:
  - "Script invocation: /c/Program Files/R/R-4.5.2/bin/Rscript.exe --vanilla + source('renv/activate.R') before sourcing project scripts"
  - "Long-format scenario output: purrr::map_dfr() nested over scenarios x horizons appends scenario and horizon as character columns"

requirements-completed: [P2-01, P2-02, P2-03, P2-04]

# Metrics
duration: 3min
completed: 2026-03-04
---

# Phase 2 Plan 01: SSP Scenario Scaffold and Physical Risk Engine Summary

**IPCC AR6-calibrated SSP scenario engine producing 180-row forward physical risk dataset (30 assets x 6 scenario-horizon combos) with pmin-capped H sub-scores, composite deltas, and risk tiers — worst case: Dallas Office Tower delta=0.175 under SSP5-8.5 x 2080**

## Performance

- **Duration:** ~3 min
- **Started:** 2026-03-04T12:52:55Z
- **Completed:** 2026-03-04T12:55:57Z
- **Tasks:** 2 of 2
- **Files modified:** 5 (script, .rds output, renv.lock, 3x .gitkeep)

## Accomplishments

- Created Phase 2 project scaffold (`projects/02-tcfd-screener/R/`, `data/`, `report/`) with git-tracked `.gitkeep` files — no .Rproj created as root `climate-risk-portfolio.Rproj` is the single renv anchor
- Built `01_scenario_scores.R` with IPCC AR6-calibrated SSP_MULTIPLIERS (2 scenarios x 3 horizons x 3 hazards) using `purrr::map_dfr()` nested iteration; `pmin()` cap prevents composite overflow under high-heat scenarios
- Produced `portfolio_p2_physical.rds` — 180 rows, 38 columns; composite_fwd range [0.273, 0.835], composite_delta range [0.003, 0.175], all deltas non-negative; SSP5-8.5 x 2080 upgrades 3 assets to critical tier
- Ran `renv::snapshot()` capturing tidyr 1.3.2, kableExtra 1.4.0, leaflet 2.2.3, stringr 1.6.0 into renv.lock for Plans 02 and 03

## Task Commits

Each task was committed atomically:

1. **Task 1: Project scaffold and directory initialisation** — `907f25d` (chore)
2. **Task 2: SSP scenario scoring engine — 01_scenario_scores.R** — `b8378ea` (feat)

## Files Created/Modified

- `projects/02-tcfd-screener/R/01_scenario_scores.R` — SSP scenario engine; loads Phase 1 data via here::here(), applies IPCC AR6 multipliers, stopifnot() guards, worst-case identification, 180-row output
- `projects/02-tcfd-screener/data/portfolio_p2_physical.rds` — 180-row long-format tibble; all composite_fwd in [0,1]; all composite_delta >= 0; risk_tier_fwd ordered factor (low/medium/high/critical)
- `projects/02-tcfd-screener/R/.gitkeep` — directory placeholder (git tracking)
- `projects/02-tcfd-screener/data/.gitkeep` — directory placeholder (git tracking)
- `projects/02-tcfd-screener/report/.gitkeep` — directory placeholder (git tracking)
- `renv.lock` — added tidyr 1.3.2, kableExtra 1.4.0, leaflet 2.2.3, stringr 1.6.0 and their dependencies

## Decisions Made

- **pmin() per sub-score, not composite:** Applying `pmin(H_flood * m["flood"], 1.0)` to each H sub-score individually before averaging ensures the delta is always non-negative and the composite formula remains mathematically correct. The plan explicitly warned against applying multipliers to composite_score directly.
- **No re-normalisation after multiplying:** Re-normalising H sub-scores after multiplying would shift the baseline values and produce negative composite_delta values — the plan's anti-pattern warning was validated. `pmin()` cap is the correct and sufficient guard.
- **SSP_MULTIPLIERS as nested list:** `list(SSP245 = list("2030" = c(...), ...), SSP585 = ...)` enables clean `purrr::map_dfr()` iteration via `names()` — no string parsing, no conditionals, readable structure that maps directly to the IPCC table.
- **classify_tier() replicated locally:** The plan spec explicitly requires this function to be "replicated identically in Plans 02 and 03" — defined as a local helper (not sourced from shared/) so each script is self-contained and auditable.

## Deviations from Plan

None — plan executed exactly as written.

The one procedural difference: Rscript was not in PATH for the Windows environment. Used the full path `/c/Program Files/R/R-4.5.2/bin/Rscript.exe` with `source('renv/activate.R')` prefix to load the project library. This is a consistent pattern from Phase 1 and does not affect script output.

## Issues Encountered

- **Rscript not in PATH:** Resolved by using full path to R 4.5.2 binary, consistent with Phase 1 pattern. All verification commands updated accordingly.
- **renv::status() reports shiny as missing:** `shiny` is referenced somewhere in renv dependency scan but not installed. Pre-existing concern (Phase 4 dashboard, not yet built) — not caused by this plan. tidyr, kableExtra, leaflet, stringr all confirmed in renv.lock.

## Next Phase Readiness

- `portfolio_p2_physical.rds` ready for Plan 02 (transition risk screener) and Plan 03 (TCFD Quarto report)
- `classify_tier()` function pattern documented — Plans 02 and 03 must replicate it identically using TIER_THRESHOLDS = c(critical=0.75, high=0.55, medium=0.30, low=0.00)
- Phase 2 directory scaffold complete — Plans 02 and 03 write to `projects/02-tcfd-screener/R/` and `data/`
- Worst-case finding (Dallas Office Tower, SSP5-8.5 x 2080, delta=0.175) provides narrative anchor for TCFD report

---
*Phase: 02-tcfd-climate-risk-screener*
*Completed: 2026-03-04*
