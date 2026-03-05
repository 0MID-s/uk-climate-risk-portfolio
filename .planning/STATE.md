---
gsd_state_version: 1.0
milestone: v1.0
milestone_name: milestone
status: unknown
last_updated: "2026-03-05T11:28:00.000Z"
progress:
  total_phases: 4
  completed_phases: 3
  total_plans: 13
  completed_plans: 12
---

# Project State

## Project Reference

See: .planning/PROJECT.md (updated 2026-03-04)

**Core value:** Visible, reproducible technical outputs that translate existing HEV and resilience expertise into code-backed, decision-ready artefacts for insurance and asset management audiences
**Current focus:** Phase 3 - Parametric Trigger Design (next up)

## Current Position

Phase: 03-parametric-trigger-design
Plan: 03 of 3 COMPLETE
Status: Phase 3 Complete — all 3 plans done; Phase 3 deliverable rendered and human-approved
Last activity: 2026-03-05 — 03-03 complete: Monte Carlo, visualisations, Quarto report rendered and approved

Progress: [██████████] 100% (Phase 3 — 3 of 3 plans complete)

## Performance Metrics

**Velocity:**
- Total plans completed: 10
- Average duration: 4.9 min (machine execution; excludes human review time)
- Total execution time: ~0.82 hours

**By Phase:**

| Phase | Plans | Total | Avg/Plan |
|-------|-------|-------|----------|
| 0 - Shared Infrastructure | 4 of 4 COMPLETE | ~18 min | 4.5 min |
| 1 - Asset Physical Risk Scorer | 3 of 3 COMPLETE | ~14 min | 4.7 min |
| 2 - TCFD Climate Risk Screener | 3 of 3 COMPLETE | ~34 min | 11.3 min |

**Recent Trend:**
- Last 5 plans: 01-02 (4 min), 01-03 (6 min), 02-01 (3 min), 02-02 (6 min), 02-03 (25 min)
- Trend: Plan 03 longer due to Quarto report authoring + human-verify checkpoint

*Updated after each plan completion*
| Phase 00 P01 | 6 | 2 tasks | 18 files |
| Phase 00 P02 | 3 | 2 tasks | 13 files |
| Phase 00 P03 | 7 | 2 tasks | 8 files |
| Phase 00 P04 | 2 | 2 tasks | 4 files |
| Phase 01 P01 | 4 | 2 tasks | 4 files |
| Phase 01 P02 | 4 | 2 tasks | 6 files |
| Phase 01 P03 | 6 | 2 tasks | 4 files |
| Phase 02 P01 | 3 | 2 tasks | 5 files |
| Phase 02 P02 | 6 | 2 tasks | 4 files |
| Phase 02 P03 | 25 | 3 tasks | 4 files |
| Phase 03-parametric-trigger-design P01 | 12 | 2 tasks | 4 files |
| Phase 03-parametric-trigger-design P02 | 8 | 1 task | 2 files |
| Phase 03-parametric-trigger-design P03 | 18 | 3 tasks | 5 files |

## Accumulated Context

### Decisions

Decisions are logged in PROJECT.md Key Decisions table.
Recent decisions affecting current work:

- [Roadmap]: 6 phases (0-5) derived from requirement categories; sequential build order driven by component reuse chain
- [Roadmap]: R Shiny chosen over Power BI for dashboard (keeps reproducibility chain intact)
- [00-01]: tmap pinned to 4.2 in renv.lock; all downstream code must use v4 API syntax
- [00-01]: ecmwfr 2.0.3 (v2.x) selected for post-Oct-2024 CDS personal access token auth
- [00-01]: renv::snapshot(type="all") used for bootstrap since no source files exist yet to drive dependency detection
- [00-01]: Single root renv.lock covers entire monorepo (standard pattern for shared package set)
- [Phase 00-01]: tmap pinned to 4.2 in renv.lock; v4 API syntax enforced across all downstream code
- [Phase 00-01]: ecmwfr 2.0.3 (v2.x) selected for post-Oct-2024 CDS personal access token auth (no UID)
- [Phase 00-01]: renv::snapshot(type='all') used for initial bootstrap; no source files exist yet to drive dependency detection
- [Phase 00-02]: validation.R sourced last in utils.R (per plan spec); safe because assert_file_exists is only called inside function bodies at runtime
- [Phase 00-02]: normalise_to_01 percentile method uses ecdf() on non-NA values only to avoid contaminating empirical distribution
- [Phase 00-02]: ggplot2 4.0 S7 class system means theme_portfolio() returns class c("theme","ggplot2::theme","gg","S7_object"); "theme" and "gg" still present so all downstream code works correctly
- [Phase 00-03]: download_all.R explicitly calls each download function after sourcing — now correct as individual scripts no longer auto-execute on source()
- [Phase 00-04]: sys.nframe() == 0L replaces !interactive() as standalone entry-point guard in all four download scripts; !interactive() evaluated TRUE in all Rscript sessions causing double-execution when sourced by orchestrator
- [Phase 00-03]: download_all.R explicitly calls each download function after sourcing to avoid double-execution ambiguity
- [Phase 00-03]: JRC download uses httr::HEAD() URL-alive check before attempting large binary download
- [Phase 00-03]: GADM saves to .gpkg via terra::writeVector() for downstream sf::read_sf() compatibility
- [Phase 01-01]: FEMA NFHL SSL failure in Windows/Git-bash environment; API code is architecturally correct — re-run from production machine with valid SSL certs to get real flood zone data
- [Phase 01-01]: readr installed explicitly (was implicit ggplot2 dependency, now in renv.lock with version pin)
- [Phase 01-01]: Rule-based fallback proxy values assigned per city based on real US climate patterns (Phoenix heat=0.95, Chicago wind=0.80)
- [Phase 01-01]: fld_zone='PROXY' sentinel distinguishes geography-based fallback from real NFHL zone codes for Plan 02 handling
- [Phase 01-02]: H normalisation uses percentile (ecdf) method — robust to outliers, ranks within portfolio
- [Phase 01-02]: V_score = HAZUS-MH fragility coefficient directly (already 0-1 damage ratio, no renormalisation)
- [Phase 01-02]: compute_composite_index() bypassed for data frame pipeline — weights applied manually (same result, verified by decomposition identity check)
- [Phase 01-02]: purrr 1.2.1 added to renv.lock via snapshot() — was installed but unrecorded
- [Phase 01-02]: No critical-tier assets in synthetic portfolio (max composite = 0.723, threshold = 0.75) — expected behaviour with proxy data
- [Phase 01]: Leaflet returned directly from Quarto chunk (not saveWidget) — required for embed-resources:true to work correctly
- [Phase 01]: SCSS layer marker added to styles.css — Quarto 1.7.32 requires boundary marker in theme: CSS files
- [Phase 01]: quarto.exe used over quarto.cmd in environments with spaces in working directory path
- [Phase 02-01]: pmin() per H sub-score (not composite) ensures composite_delta always non-negative; renormalising would cause negative deltas
- [Phase 02-01]: SSP_MULTIPLIERS as nested list (scenario -> horizon -> named vector) enables clean purrr::map_dfr() iteration
- [Phase 02-01]: classify_tier() replicated locally in each Phase 2 script — identical to Phase 1 case_when+factor() pattern
- [Phase 02-01]: Rscript invocation requires source('renv/activate.R') prefix — renv library not on PATH in R 4.5.2 Windows install
- [Phase 02-02]: scales::label_number(scale=1e-6, suffix='M', accuracy=0.1) with en-dash \u2013 separator produces correct TCFD-format cost labels
- [Phase 02-02]: stranded_flag binary (not scored): TCFD disclosure requires binary flag; threshold H_score>0.60 for Energy & Utilities targets above-median physical risk
- [Phase 02-02]: trans_cost_mid normalised (not raw): mid-point of NZ2050 range avoids double-weighting uncertainty bounds in composite score
- [Phase 02-02]: renv lockfile already up to date after snapshot() — scales captured in Plan 01; no new packages required for Plans 02-03
- [Phase 02-03]: TCFD badge via CSS ::before pseudo-element: renders styled uppercase label above section heading; no JS; pure CSS keeps QMD source clean
- [Phase 02-03]: CSS relative path 3 levels not 4: from projects/02-tcfd-screener/report/ to repo root is 3 levels (report->02-tcfd-screener->projects->root)
- [Phase 03-01]: Houston TX chosen as index location: largest US flood risk city, present in Phase 1/2 portfolio, Harvey 2017 anchor scenario
- [Phase 03-01]: Synthetic rainfall fallback used: ClimateSERV server unavailable; calibrated to NOAA 1991-2020 Houston normals with Harvey analogue
- [Phase 03-01]: chirps v1.1 resolution argument removed (Rule 1): v1.1 API does not accept resolution parameter
- [Phase 03-02]: base R stats::filter used for 30-day rolling sum — avoids zoo dependency; identical result
- [Phase 03-02]: Annual-level contingency table is correct unit for parametric insurance basis risk analysis
- [Phase 03-02]: Basis risk ratio 88.4% driven by 100% false alarm rate — 30-day index fires most years; Allison 2001 and Imelda 2019 are basis risk misses (event too concentrated / too localised for 30-day index)
- [Phase 03-03]: Bootstrap resampling chosen over parametric fit for Monte Carlo — 43-year record too short to estimate distribution parameters reliably with Harvey right-tail outlier
- [Phase 03-03]: Rate on line >100% for binary structure is an analytical result (trigger fires 95.3% of years, pure premium approaches policy limit) — correctly flags commercial non-viability of current threshold
- [Phase 03-03]: PORTFOLIO_COLOURS$light undefined in viz_utils.R — substituted steel (#7B95B0) as correct neutral shade
- [Phase 03-03]: .quarto/ lock error (Windows os error 32) is post-render cleanup race condition — HTML fully written before cleanup; workaround: rm -rf .quarto before re-renders

### Pending Todos

None.

### Blockers/Concerns

- [Research]: Climate data API endpoints (CDS/ecmwfr) need live verification with real credentials before ERA5 download scripts are tested -- ecmwfr 2.0.3 locked but not live-tested (no CDSAPI_KEY available in this environment)
- [01-01]: FEMA NFHL API returns SSL error in this environment — flood scores use geography-based proxy. Plan 02 and 03 consume proxy scores which are climate-realistic but not NFHL-verified.

## Session Continuity

Last session: 2026-03-05
Stopped at: Completed 03-03-PLAN.md — Phase 3 complete; parametric_trigger_report.html rendered and approved
Resume file: None
