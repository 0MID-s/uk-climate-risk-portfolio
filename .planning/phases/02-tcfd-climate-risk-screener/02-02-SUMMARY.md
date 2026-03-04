---
phase: 02-tcfd-climate-risk-screener
plan: "02"
subsystem: climate-risk-modelling
tags: [r, dplyr, scales, carbon-pricing, iea, ngfs, tcfd, transition-risk, stranded-assets, composite-score, rds]

# Dependency graph
requires:
  - phase: 02-tcfd-climate-risk-screener
    plan: "01"
    provides: "portfolio_p2_physical.rds (180-row long-format tibble — 30 assets x 6 SSP scenario-horizon combos)"
  - phase: 01-asset-physical-risk-scorer
    plan: "02"
    provides: "portfolio_scored.rds (30-row tibble with H_score, sector, asset_value_usd per asset)"
  - phase: 00-shared-infrastructure
    provides: "shared/R/utils.R (normalise_to_01 minmax/percentile, here::i_am anchor)"
provides:
  - "projects/02-tcfd-screener/R/02_transition_risk.R — sector carbon intensity + IEA/NGFS cost ranges + stranded flag"
  - "projects/02-tcfd-screener/R/03_combined_score.R — combined physical + transition composite per asset"
  - "projects/02-tcfd-screener/data/portfolio_p2_transition.rds — 30-row tibble with transition risk columns"
  - "projects/02-tcfd-screener/data/portfolio_p2_combined.rds — 30-row combined risk output, sorted by combined_score desc"
affects:
  - "Phase 2 Plan 03 (TCFD Quarto report) — consumes both portfolio_p2_transition.rds and portfolio_p2_combined.rds"
  - "Plan 03 Combined Risk Profile section driven by combined_score and combined_tier"
  - "Plan 03 Stranded Assets narrative driven by stranded_flag + transition_cost_label"

# Tech tracking
tech-stack:
  added:
    - "scales package (label_number for cost formatting) — already in renv.lock from Plan 01 snapshot; no new additions needed"
  patterns:
    - "SECTOR_CO2_INTENSITY named vector: sector name -> tCO2e/$M asset value/yr — direct lookup via as.numeric(SECTOR_CO2_INTENSITY[sector])"
    - "CARBON_PRICES as named list: pathway -> named numeric vector (2030/2050 prices)"
    - "Regulatory cost range formula: annual_co2_tonnes * price * uncertainty_bound (0.8 low / 1.2 high)"
    - "Binary stranded_flag: (sector == 'Energy & Utilities') & (H_score > 0.60) — vectorised dplyr::mutate()"
    - "Cost label: scales::label_number(scale=1e-6, suffix='M', accuracy=0.1) + en-dash \\u2013 separator"
    - "Worst-case physical delta extraction: filter(scenario=='SSP585', horizon=='2080') then select + rename"
    - "Normalise then weight: normalise_to_01() minmax on both phys_delta and trans_cost_mid, then COMBINED_WEIGHTS weighted sum"

key-files:
  created:
    - projects/02-tcfd-screener/R/02_transition_risk.R
    - projects/02-tcfd-screener/R/03_combined_score.R
    - projects/02-tcfd-screener/data/portfolio_p2_transition.rds
    - projects/02-tcfd-screener/data/portfolio_p2_combined.rds
  modified: []

key-decisions:
  - "scales::label_number used with scale=1e-6 suffix='M': produces '$1.3M' format; en-dash \\u2013 (not hyphen) per ISO/TCFD conventions — confirmed correct in output"
  - "stranded_flag binary (not scored): TCFD disclosure requires binary flag for asset-level stranded risk classification; threshold H_score>0.60 targets Energy & Utilities with above-median physical risk"
  - "trans_cost_mid normalised not raw: using mid-point of NZ2050 range for normalisation avoids double-weighting uncertainty bounds in composite; low/high preserved in output for report disclosure ranges"
  - "renv::snapshot() confirms lockfile already up to date: scales was captured in Plan 01; no new packages required for Plans 02-03 transition and combined scripts"
  - "03_combined_score.R sorts by combined_score descending: highest-risk assets first drives CRO prioritisation table in Plan 03 report"

patterns-established:
  - "COMBINED_WEIGHTS named vector: c(physical=0.60, transition=0.40) — referenced via COMBINED_WEIGHTS['physical'] for explicit weight documentation"
  - "classify_tier() replicated identically in 03_combined_score.R (as in 01_scenario_scores.R) — self-contained auditability"
  - "Cost ceiling warning (not error): assets exceeding $100M/yr trigger warning(); script continues — TCFD framing as indicative estimates"

requirements-completed: [P2-06, P2-07, P2-08]

# Metrics
duration: 6min
completed: 2026-03-04
---

# Phase 2 Plan 02: Transition Risk Module and Combined Composite Score Summary

**IEA/NGFS carbon pathway cost ranges per asset (NZ2050 $0.1M-$38.2M/yr) with binary stranded flag (3 Energy & Utilities assets) and 60/40-weighted combined physical+transition composite score (30 assets, 3 tiers, highest: Gulf Coast Refinery Complex 0.677)**

## Performance

- **Duration:** ~6 min
- **Started:** 2026-03-04T12:59:33Z
- **Completed:** 2026-03-04T13:05:00Z
- **Tasks:** 2 of 2
- **Files modified:** 4 (2 R scripts, 2 .rds outputs)

## Accomplishments

- Built `02_transition_risk.R` with IEA Net Zero 2023 and NGFS Current Policies carbon price pathways; applied sector-level CO2 intensity proxies (Energy & Utilities=85, Industrials=45, Real Estate=15, Financial Services=8 tCO2e/$M/yr) to produce per-asset regulatory cost ranges with 0.8x/1.2x uncertainty bounds
- Flagged 3 stranded assets (Gulf Coast Refinery Complex, Baytown Petrochemical Facility, Port of Miami Power Station — all Energy & Utilities with H_score > 0.60); cost labels formatted with en-dash separator and scales::label_number $M suffix for TCFD narrative
- Built `03_combined_score.R` extracting worst-case SSP5-8.5 x 2080 physical delta, normalising both dimensions via minmax, and computing combined_score = 0.60 * phys_delta_norm + 0.40 * trans_cost_norm; 3 distinct tiers produced (low=15, medium=9, high=6 assets)
- Full three-script pipeline (01 -> 02 -> 03) verified to run sequentially without error from repo root

## Task Commits

Each task was committed atomically:

1. **Task 1: Transition risk module — 02_transition_risk.R** — `3d8dac7` (feat)
2. **Task 2: Combined score — 03_combined_score.R and renv snapshot** — `cad4960` (feat)

## Files Created/Modified

- `projects/02-tcfd-screener/R/02_transition_risk.R` — Loads portfolio_scored.rds, applies SECTOR_CO2_INTENSITY and CARBON_PRICES pathways, computes cost ranges and stranded_flag, formats transition_cost_label with scales; 30-row output
- `projects/02-tcfd-screener/R/03_combined_score.R` — Loads physical (180 rows) and transition (30 rows) datasets, filters to SSP585 x 2080, normalises via minmax, applies COMBINED_WEIGHTS, classifies combined_tier; 30-row sorted output
- `projects/02-tcfd-screener/data/portfolio_p2_transition.rds` — 30 rows x 36 columns; co2_intensity, annual_co2_tonnes, reg_cost_nz2050_low/high, reg_cost_cp_low/high, stranded_flag, transition_cost_label all populated
- `projects/02-tcfd-screener/data/portfolio_p2_combined.rds` — 30 rows x 43 columns; phys_delta_norm, trans_cost_norm, combined_score [0,1], combined_tier ordered factor; sorted by combined_score descending

## Decisions Made

- **scales::label_number for cost labels:** `scales::label_number(scale=1e-6, suffix="M", accuracy=0.1)` produces "$1.3M" format cleanly; en-dash \u2013 separator is ISO/TCFD convention (not a hyphen). Confirmed correct in output: "$1.3M – $3.8M additional annual cost"
- **Binary stranded_flag, not scored:** TCFD recommends binary classification for stranded asset disclosure; the threshold (Energy & Utilities + H_score > 0.60) targets the sector most exposed to rapid decarbonisation where physical risk amplifies transition vulnerability
- **trans_cost_mid for normalisation:** Using NZ2050 mid-point `(low+high)/2` for normalisation avoids double-weighting the uncertainty range in the composite; low/high values are preserved as separate columns for report disclosure
- **renv lockfile already up to date:** `renv::snapshot()` reported no changes needed — `scales` was already captured in Plan 01's snapshot run; the "out-of-sync" warning is the pre-existing shiny ghost (Phase 4 dependency, not yet built)
- **Descending sort in output:** `portfolio_p2_combined.rds` arranged by `combined_score` descending so the TCFD report's CRO priority table is pre-ordered without requiring an additional arrange() in Plan 03

## Deviations from Plan

None — plan executed exactly as written.

The one procedural note: the `renv::snapshot()` step in Task 2 found the lockfile already up to date, meaning no new packages were added (scales was already locked). This is expected and correct — not a deviation.

## Issues Encountered

- **Bash segfault with multiline -e argument:** Verification commands using multiline `-e` strings in bash caused segmentation faults (same pattern as Phase 1). Resolved by writing temporary R verification scripts then deleting them after use. Does not affect R script output.

## Next Phase Readiness

- `portfolio_p2_transition.rds` and `portfolio_p2_combined.rds` ready for Plan 03 TCFD Quarto report
- `combined_tier` and `combined_score` provide pre-ranked asset list for the report's Combined Risk Profile section
- `stranded_flag` and `transition_cost_label` provide TCFD narrative material for Energy & Utilities stranded asset disclosure
- Key findings for Plan 03 narrative: Gulf Coast Refinery Complex is highest combined risk (score=0.677, tier=high); 3 stranded assets; NZ2050 cost range portfolio-wide is $0.1M-$38.2M per asset per year
- Full pipeline (01->02->03) verified clean — Plan 03 can source any of the three scripts in sequence without errors

## Self-Check: PASSED

- FOUND: `projects/02-tcfd-screener/R/02_transition_risk.R`
- FOUND: `projects/02-tcfd-screener/R/03_combined_score.R`
- FOUND: `projects/02-tcfd-screener/data/portfolio_p2_transition.rds`
- FOUND: `projects/02-tcfd-screener/data/portfolio_p2_combined.rds`
- FOUND: commit `3d8dac7` (Task 1 — transition risk module)
- FOUND: commit `cad4960` (Task 2 — combined score)

---
*Phase: 02-tcfd-climate-risk-screener*
*Completed: 2026-03-04*
