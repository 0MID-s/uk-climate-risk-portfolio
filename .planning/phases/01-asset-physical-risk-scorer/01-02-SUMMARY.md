---
phase: 01-asset-physical-risk-scorer
plan: "02"
subsystem: scoring
tags: [r, dplyr, purrr, scales, hev-scoring, eal, sensitivity-analysis, hazus-mh, risk-tier]

# Dependency graph
requires:
  - phase: 01-asset-physical-risk-scorer
    plan: "01"
    provides: "portfolio_hazards.rds with flood/heat/wind raw scores (0-1)"
  - phase: 00-shared-infrastructure
    provides: "shared/R/hazard_utils.R → normalise_to_01()"
provides:
  - "portfolio_scored.rds — 30-row tibble with H/E/V sub-scores, composite, risk_tier, EAL columns"
  - "03_score_hev.R — HEV decomposition pipeline with HAZUS-MH fragility coefficients"
  - "04_compute_eal.R — EAL computation with ±40% uncertainty band"
  - "05_sensitivity.R — weight sensitivity analysis for tornado diagram (180 rows, 6 scenarios)"
  - "sensitivity.rds — sensitivity_df + sensitivity_summary for Plan 03 visualisation"
affects:
  - 01-03 (visualisation pipeline needs portfolio_scored.rds and sensitivity.rds)

# Tech tracking
tech-stack:
  added:
    - purrr 1.2.1 (map_dfr for sensitivity scenario computation — added to renv.lock)
  patterns:
    - "HEV decomposition: percentile normalisation for hazard, minmax + sector multiplier for exposure, HAZUS-MH fragility for vulnerability"
    - "EAL formula: AEP × value × V_coeff × damage_fraction(H_score), ±40% band"
    - "Sensitivity: ±10pp per weight, others scaled proportionally; tornado y-axis ordered by |mean_delta|"
    - "All weights stored as named constants (DEFAULT_WEIGHTS); thresholds documented with source comments"

key-files:
  created:
    - projects/01-multi-hazard/R/03_score_hev.R
    - projects/01-multi-hazard/R/04_compute_eal.R
    - projects/01-multi-hazard/R/05_sensitivity.R
    - projects/01-multi-hazard/data/sensitivity.rds
  modified:
    - projects/01-multi-hazard/data/portfolio_scored.rds (created in Task 1, extended in Task 2)
    - renv.lock (purrr 1.2.1 added)

key-decisions:
  - "H normalisation uses percentile (ecdf) method — robust to outliers, ranks within portfolio"
  - "E score uses minmax for financial values (preserves proportionality), re-normalised after sector multiplication"
  - "V_score = HAZUS-MH fragility coefficient directly (already 0-1 damage ratio, no renormalisation)"
  - "compute_composite_index() bypassed for data frame pipeline — weights applied manually (same result)"
  - "purrr added to renv.lock — was installed but not recorded; snapshot() captured purrr 1.2.1"
  - "No 'critical' tier assets in synthetic portfolio (max composite = 0.723, threshold = 0.75)"

# Metrics
duration: 4min
completed: 2026-03-04
---

# Phase 1 Plan 02: HEV Scoring Engine and EAL Computation Summary

**HEV decomposition engine: percentile-normalised hazard, HAZUS-MH exposure multipliers, sector fragility coefficients; EAL with ±40% uncertainty band and 6-scenario weight sensitivity for tornado diagram**

## Performance

- **Duration:** 4 min
- **Started:** 2026-03-03T22:58:45Z
- **Completed:** 2026-03-03T22:58:55Z (approx)
- **Tasks:** 2
- **Files modified:** 6

## Accomplishments

- Built the complete HEV scoring engine (`03_score_hev.R`) with full transparent decomposition: H_score = mean of three percentile-normalised hazard sub-scores; E_score = minmax-normalised asset value × sector multiplier (HAZUS-MH occupancy logic), re-normalised; V_score = HAZUS-MH sector fragility coefficient directly
- Computed weighted composite score (H=0.50, E=0.25, V=0.25) stored in `DEFAULT_WEIGHTS` named constant; risk tier classification using documented thresholds [0.30/0.55/0.75] → low/medium/high/critical factor
- Built EAL computation (`04_compute_eal.R`): EAL = AEP(0.01) × value × V_coeff × pmin(H_score×1.2, 1.0); ±40% uncertainty band; formatted labels "$X.XM–$X.XM/yr EAL"; portfolio aggregate $42M–$97M/yr
- Built weight sensitivity analysis (`05_sensitivity.R`): 6 scenarios (±10pp per component, others scaled proportional to sum to 1); 180-row sensitivity_df; 6-row sensitivity_summary ordered by |mean_delta| for tornado diagram y-axis
- Saved canonical `portfolio_scored.rds` (30 rows, 23 columns including all HEV + EAL columns) and `sensitivity.rds` ready for Plan 03 visualisation

## Task Commits

Each task was committed atomically:

1. **Task 1: HEV scoring engine with risk tier classification** — `bcf9f52` (feat)
2. **Task 2: EAL computation and sensitivity analysis for tornado diagram** — `3aab50c` (feat)

## Files Created/Modified

- `projects/01-multi-hazard/R/03_score_hev.R` — HEV scoring engine with HAZUS-MH constants, DEFAULT_WEIGHTS, tier thresholds, all documented in comments
- `projects/01-multi-hazard/R/04_compute_eal.R` — EAL formula with AEP, damage function, ±40% band, formatted labels, portfolio aggregate
- `projects/01-multi-hazard/R/05_sensitivity.R` — 6 weight scenarios, purrr::map_dfr, sensitivity_df + summary
- `projects/01-multi-hazard/data/portfolio_scored.rds` — 30 rows, 23 columns (all HEV + EAL columns)
- `projects/01-multi-hazard/data/sensitivity.rds` — list(sensitivity_df [180×5], sensitivity_summary [6×2])
- `renv.lock` — purrr 1.2.1 added

## Decisions Made

- **H normalisation uses percentile (ecdf) method**: Ranks each asset within the portfolio — robust to outliers and the recommended method from RESEARCH.md. All three sub-hazards (flood, heat, wind) normalised independently with equal 1/3 sub-weights.
- **E score re-normalised after sector multiplication**: E_value × E_sector can produce a non-uniform range depending on sector distribution; re-normalising via minmax ensures E_score stays in [0,1] and is comparably scaled to H and V.
- **V_score = fragility coefficient directly (no normalisation)**: HAZUS-MH damage ratios are already defined as fraction-of-value in [0,1]; normalising would destroy their physical meaning. This is a deliberate methodological choice documented in code comments.
- **compute_composite_index() bypassed**: The shared utility function requires SpatRaster inputs. For the data frame pipeline, weights are applied manually (mathematically identical). The decomposition identity check confirms correctness.
- **purrr 1.2.1 snapshotted**: The plan noted purrr was likely already present as a tidyverse dependency. It was installed but unrecorded in renv.lock; `renv::snapshot()` captured it after 05_sensitivity.R was written.
- **No 'critical' tier assets**: The synthetic portfolio's maximum composite score is 0.723, just below the 0.75 critical threshold. This is expected behaviour — the synthetic data was designed with proxy scores, and the tier thresholds are portfolio-relative. The plan's "at least 3 tiers" check passes (low, medium, high all populated).

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 2 - Missing Critical Functionality] Added renv::snapshot() for purrr**
- **Found during:** Task 2 (05_sensitivity.R uses purrr::map_dfr)
- **Issue:** purrr was installed in the renv environment but not recorded in renv.lock, causing `renv::status()` to report out-of-sync state and a warning on every Rscript invocation
- **Fix:** Ran `renv::snapshot()` to record purrr 1.2.1 in renv.lock; project returned to consistent state
- **Files modified:** renv.lock
- **Verification:** `renv::status()` returned "No issues found -- the project is in a consistent state"
- **Committed in:** `3aab50c` (Task 2 commit)

---

**Total deviations:** 1 auto-fixed (renv consistency)
**Impact on plan:** Zero scope creep — purrr was already present, snapshot simply formalises the dependency. Required for reproducibility.

## Verification Results

All 7 plan verification checks passed:

1. `03_score_hev.R` runs without error — composite scores [0.255, 0.723], tier distribution: low=1, medium=20, high=9
2. `04_compute_eal.R` runs without error — EAL DISCLAIMER logged; portfolio aggregate $42M–$97M/yr
3. `05_sensitivity.R` runs without error — 180 rows, 6 scenarios, mean_delta in [-0.031, +0.031]
4. `portfolio_scored.rds` has all 13 required columns (H_flood through eal_label)
5. All composite scores in [0,1]: TRUE | All EAL mid-points > 0: TRUE
6. `sensitivity.rds`: sensitivity_df = 180 rows, sensitivity_summary = 6 rows
7. Disclaimer "Indicative only" logged to console during EAL computation

## Next Phase Readiness

- Plan 03 (visualisation) can proceed immediately — `portfolio_scored.rds` and `sensitivity.rds` are complete
- All scoring methodology is documented in script comments with HAZUS-MH source attribution
- Weight perturbation scenarios use defensible ±10pp perturbations with proportional scaling (sum-to-1 maintained)
- Tornado diagram y-axis ordering pre-computed via `sensitivity_summary$mean_delta` sorted by `abs(mean_delta)`

---
*Phase: 01-asset-physical-risk-scorer*
*Completed: 2026-03-04*

## Self-Check: PASSED

- FOUND: projects/01-multi-hazard/R/03_score_hev.R
- FOUND: projects/01-multi-hazard/R/04_compute_eal.R
- FOUND: projects/01-multi-hazard/R/05_sensitivity.R
- FOUND: projects/01-multi-hazard/data/portfolio_scored.rds
- FOUND: projects/01-multi-hazard/data/sensitivity.rds
- FOUND: .planning/phases/01-asset-physical-risk-scorer/01-02-SUMMARY.md
- FOUND commit: bcf9f52 (Task 1)
- FOUND commit: 3aab50c (Task 2)
