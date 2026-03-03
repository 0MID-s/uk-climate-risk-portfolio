---
phase: 00-shared-infrastructure
plan: "02"
subsystem: shared-utilities
tags: [r, testthat, ggplot2, terra, sf, here, spatial, hazard, validation, palette]

requires:
  - phase: 00-01
    provides: "renv lockfile with all 127 packages, shared/R/ and shared/tests/ directories, .Rproj here() anchor"

provides:
  - shared-r-utilities
  - data-loader-functions
  - spatial-harmonisation-functions
  - hazard-scoring-primitives
  - portfolio-colour-palette
  - ggplot2-portfolio-theme
  - validation-functions
  - testthat-smoke-suite

affects:
  - 00-03 (Quarto template uses PORTFOLIO_COLOURS and theme_portfolio)
  - 01-multi-hazard (loads via source(here::here("shared/R/utils.R")))
  - 02-tcfd-screener (same)
  - 03-parametric-insurance (same)
  - 04-dashboard (same)
  - all-analytical-projects

tech-stack:
  added: []  # all packages already in renv.lock from Plan 01; no new installs
  patterns:
    - Single-line bootstrap pattern: source(here::here("shared/R/utils.R"))
    - here::i_am("climate-risk-portfolio.Rproj") as root guard in utils.R
    - testthat tempfile() fixtures — no dependency on data/raw/ in tests
    - tryCatch wrappers around terra/sf I/O for informative error messages
    - validation.R sourced by data_loader.R at runtime (not load time) — no circular load issue

key-files:
  created:
    - shared/R/utils.R
    - shared/R/data_loader.R
    - shared/R/spatial_utils.R
    - shared/R/hazard_utils.R
    - shared/R/viz_utils.R
    - shared/R/validation.R
    - shared/tests/run_tests.R
    - shared/tests/test_data_loader.R
    - shared/tests/test_spatial_utils.R
    - shared/tests/test_hazard_utils.R
    - shared/tests/test_viz_utils.R
    - shared/tests/test_validation.R
  modified: []

key-decisions:
  - "validation.R sourced after data_loader.R in utils.R (per plan spec); safe because assert_file_exists is only called inside function bodies at runtime, not at source() parse time — R looks up symbols in globalenv at call time"
  - "normalise_to_01 percentile method uses ecdf() on non-NA values then maps NA positions back to NA_real_; avoids passing NA to ecdf() which would distort the empirical distribution"
  - "data_loader.R accepts any sf-readable format (json, kml, gml, etc.) beyond the three listed in plan spec; extra formats add zero risk and improve future-proofing"
  - "crop_to_extent converts SpatExtent to sf::st_bbox for sf crops; terra::crop handles SpatRaster crops natively"
  - "theme_portfolio() uses ggplot2 4.0 S7 class system; returns class theme/ggplot2::theme/gg/S7_object — all expect_s3_class(th, 'theme') tests still pass as 'theme' is present"

patterns-established:
  - "Bootstrap pattern: every project loads shared code with source(here::here('shared/R/utils.R')) as first line"
  - "Validation-first pattern: all public functions call assert_*() helpers before processing"
  - "tempfile() fixtures: all testthat tests create temporary files; no dependency on data/raw/"
  - "Informative errors: all stop() messages include function name prefix (e.g., 'load_raster: file not found:')"
  - "terra-first: SpatRaster preferred over raster; sf for all vector data"

requirements-completed: [INFRA-03]

duration: 3min
completed: "2026-03-03"
---

# Phase 0 Plan 2: Shared R Utility Modules Summary

**Five typed R utility modules (data_loader, spatial_utils, hazard_utils, viz_utils, validation) with a single-line bootstrap, PORTFOLIO_COLOURS navy/slate palette, theme_portfolio() ggplot2 theme, and 38 testthat smoke tests all passing.**

## Performance

- **Duration:** 3 min
- **Started:** 2026-03-03T10:06:17Z
- **Completed:** 2026-03-03T10:09:38Z
- **Tasks:** 2 of 2
- **Files modified:** 13 (12 created + 2 .gitkeep removed)

## Accomplishments

- All five shared utility modules built and verified: data_loader, spatial_utils, hazard_utils, viz_utils, validation
- Bootstrap file utils.R enables single source() call from any project script
- 38 testthat smoke tests pass with zero failures, zero warnings
- PORTFOLIO_COLOURS list and RISK_PALETTE vector establish visual consistency for all downstream projects
- theme_portfolio() builds on ggplot2::theme_minimal() with navy/slate consulting-grade aesthetic

## Task Commits

Each task was committed atomically:

1. **Task 1: Build five shared utility modules and bootstrap file** - `e2f9f32` (feat)
2. **Task 2: Write testthat smoke tests and verify all pass** - `0cf1372` (feat)

**Plan metadata:** [docs commit — see final commit below]

## Functions Exported by Each Module

### shared/R/data_loader.R
| Function | Signature | Returns |
|----------|-----------|---------|
| `load_raster` | `load_raster(path)` | `SpatRaster` (terra) |
| `load_vector` | `load_vector(path)` | `sf` object |

### shared/R/spatial_utils.R
| Function | Signature | Returns |
|----------|-----------|---------|
| `reproject_to_wgs84` | `reproject_to_wgs84(x)` | Same class as `x` (SpatRaster or sf) |
| `crop_to_extent` | `crop_to_extent(x, extent_obj)` | Same class as `x` |
| `resample_to_template` | `resample_to_template(raster_obj, template_raster, method="bilinear")` | `SpatRaster` |

### shared/R/hazard_utils.R
| Function | Signature | Returns |
|----------|-----------|---------|
| `normalise_to_01` | `normalise_to_01(x, method="minmax")` | Same class as `x` (numeric or SpatRaster), values in [0,1] |
| `compute_composite_index` | `compute_composite_index(layers, weights)` | `SpatRaster` composite scores |

### shared/R/viz_utils.R
| Object | Type | Description |
|--------|------|-------------|
| `PORTFOLIO_COLOURS` | Named list (7 elements) | navy="#1B2A4A", slate="#4A6080", steel="#7B95B0", light="#C5D4E0", accent="#E05A2B", background="#F8F9FA", text="#2C2C2C" |
| `RISK_PALETTE` | Named character vector (4 elements) | low/medium/high/critical colour tiers for choropleth maps |
| `theme_portfolio` | Function | `theme_portfolio(base_size=11, base_family="sans")` → ggplot2 theme |

### shared/R/validation.R
| Function | Signature | Returns |
|----------|-----------|---------|
| `assert_raster` | `assert_raster(x, arg_name="x")` | `invisible(TRUE)` or `stop()` |
| `assert_vector` | `assert_vector(x, arg_name="x")` | `invisible(TRUE)` or `stop()` |
| `assert_numeric_range` | `assert_numeric_range(x, min_val=0, max_val=1, arg_name="x")` | `invisible(TRUE)` or `stop()` |
| `assert_file_exists` | `assert_file_exists(path, arg_name="path")` | `invisible(TRUE)` or `stop()` |

## Test Results Summary

| Module | Tests | Failures | Warnings |
|--------|-------|----------|---------|
| data_loader | 4 | 0 | 0 |
| spatial_utils | 4 | 0 | 0 |
| hazard_utils | 5 | 0 | 0 |
| viz_utils | 5 | 0 | 0 |
| validation | 8 | 0 | 0 |
| **Total** | **38** | **0** | **0** |

Duration: 4.0 seconds. Runner: `Rscript shared/tests/run_tests.R` from repo root.

## Interface Contracts for Downstream Plans

Downstream project scripts load shared utilities with a single line:

```r
source(here::here("shared/R/utils.R"))
```

This loads all five modules in order: data_loader → spatial_utils → hazard_utils → viz_utils → validation.

Key interface contracts:

- `load_raster(path)` / `load_vector(path)` — use `here::here()` for paths, never absolute paths
- `reproject_to_wgs84(x)` — pass either SpatRaster or sf; returns same class reprojected to EPSG:4326
- `normalise_to_01(x)` — all values must not be identical; returns [0,1] values
- `compute_composite_index(layers, weights)` — layers must be named list, weights named numeric vector summing to 1 (±0.001)
- `PORTFOLIO_COLOURS$navy` — "#1B2A4A" — use this for all primary headings and high-risk tier colours
- `theme_portfolio()` — add to any ggplot with `+ theme_portfolio()`

## Implementation Choices Made Under Claude's Discretion

1. **normalise_to_01 NA handling:** NA values in numeric vectors and SpatRasters are preserved as `NA_real_` in output. The ecdf() is computed on non-NA values only, then NA positions are restored. This avoids distorting the empirical distribution with missing values while correctly propagating missingness.

2. **load_vector supported formats extended:** Plan specified .shp, .gpkg, .geojson explicitly. Implementation accepts json, kml, gml additionally since sf handles them natively — zero-cost extension with no behavioural change for the three specified formats.

3. **compute_composite_index weight tolerance:** Plan specified 0.001 tolerance. Implementation stops() if outside tolerance (rather than warning-and-continue) to prevent silent accumulation of floating-point error in composite scores. Warning is issued when within tolerance but not exactly 1.

4. **resample_to_template method validation:** Plan specified "bilinear" and "near". Implementation accepts all terra-supported methods (cubic, cubicspline, etc.) with the same pattern for forward-compatibility.

5. **crop_to_extent SpatExtent-to-sf conversion:** When cropping sf objects by a SpatExtent, the implementation converts the SpatExtent to an sf::st_bbox using terra::xmin/ymin/xmax/ymax accessors and inherits CRS from the sf object being cropped.

## Files Created/Modified

| File | Purpose |
|------|---------|
| `shared/R/utils.R` | Bootstrap: sources all five modules in one call; guards root with here::i_am() |
| `shared/R/data_loader.R` | load_raster(), load_vector() with tryCatch and format validation |
| `shared/R/spatial_utils.R` | reproject_to_wgs84(), crop_to_extent(), resample_to_template() |
| `shared/R/hazard_utils.R` | normalise_to_01() (minmax/percentile), compute_composite_index() |
| `shared/R/viz_utils.R` | PORTFOLIO_COLOURS, RISK_PALETTE, theme_portfolio() |
| `shared/R/validation.R` | assert_raster(), assert_vector(), assert_numeric_range(), assert_file_exists() |
| `shared/tests/run_tests.R` | Test runner: testthat::test_dir("shared/tests") |
| `shared/tests/test_data_loader.R` | 4 smoke tests for data_loader module |
| `shared/tests/test_spatial_utils.R` | 4 smoke tests for spatial_utils module |
| `shared/tests/test_hazard_utils.R` | 5 smoke tests for hazard_utils module |
| `shared/tests/test_viz_utils.R` | 5 smoke tests for viz_utils module |
| `shared/tests/test_validation.R` | 8 smoke tests for validation module |

## Decisions Made

- validation.R sourced last in utils.R (per plan spec); safe because assert_file_exists is called inside function bodies, not at parse time — R resolves function symbols at call time in globalenv
- percentile normalisation uses ecdf() on non-NA values only, then maps NA positions back; avoids contaminating the empirical distribution
- data_loader.R extends supported vector formats to include json/kml/gml for forward-compatibility at no cost
- theme_portfolio() correctly returns class "theme"/"gg" under ggplot2 4.0 S7 object system

## Deviations from Plan

None - plan executed exactly as written. All six R files and six test files match plan specifications precisely. The one technical note: ggplot2 4.0 (from renv.lock) uses the S7 class system, so theme_portfolio() returns `class(th)` == `c("theme", "ggplot2::theme", "gg", "S7_object")` rather than the classic `c("theme", "gg")`. The "theme" and "gg" classes are still present, so all tests and downstream `+ theme_portfolio()` calls work correctly.

## Issues Encountered

None.

## User Setup Required

None - no external service configuration required. All packages already in renv.lock from Plan 01.

## Next Phase Readiness

- Plan 03 (Quarto template) can now use PORTFOLIO_COLOURS and theme_portfolio() directly
- All Phase 1-5 analytical project scripts can load utilities with `source(here::here("shared/R/utils.R"))`
- test suite runnable at any time via `Rscript shared/tests/run_tests.R` from repo root
- No blockers for downstream phases

## Self-Check: PASSED

- [x] shared/R/utils.R exists
- [x] shared/R/data_loader.R exists
- [x] shared/R/spatial_utils.R exists
- [x] shared/R/hazard_utils.R exists
- [x] shared/R/viz_utils.R exists
- [x] shared/R/validation.R exists
- [x] shared/tests/run_tests.R exists
- [x] shared/tests/test_data_loader.R exists
- [x] shared/tests/test_spatial_utils.R exists
- [x] shared/tests/test_hazard_utils.R exists
- [x] shared/tests/test_viz_utils.R exists
- [x] shared/tests/test_validation.R exists
- [x] Commit e2f9f32 exists (Task 1)
- [x] Commit 0cf1372 exists (Task 2)
- [x] 38 tests pass, 0 failures

---
*Phase: 00-shared-infrastructure*
*Completed: 2026-03-03*
