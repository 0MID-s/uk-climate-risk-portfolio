---
phase: 00-shared-infrastructure
plan: "01"
subsystem: monorepo-foundation
tags: [renv, here, reproducibility, monorepo, r-project, spatial, climate]
dependency_graph:
  requires: []
  provides:
    - renv-lockfile
    - repo-skeleton
    - rproj-root-anchor
    - gitignore-data-protection
  affects:
    - 00-02 (shared utilities build on this skeleton)
    - 00-03 (Quarto template lives in shared/quarto/ created here)
    - all-phases (renv::restore() is prerequisite for all downstream work)
tech_stack:
  added:
    - renv 1.1.7 (package management)
    - here 1.0.2 (project-relative paths)
    - tmap 4.2 (spatial visualization - v4 pinned)
    - ecmwfr 2.0.3 (ERA5 download, post-Oct-2024 CDS auth)
    - terra 1.8-93 (raster spatial data)
    - sf 1.1-0 (vector spatial data)
    - ggplot2 4.0.2 (visualization)
    - testthat 3.3.2 (testing framework)
    - chirps 1.1 (CHIRPS rainfall data)
    - geodata 0.6-6 (GADM boundaries)
    - quarto 1.5.1 (report rendering)
    - httr 1.4.8 (HTTP downloads)
    - jsonlite 2.0.0 (JSON parsing)
    - 127 total packages in lockfile
  patterns:
    - Single root-level renv.lock covering entire monorepo
    - .Rproj at repo root as here() anchor
    - .gitignore-first (created before any data files)
    - .Renviron.example committed; .Renviron excluded
key_files:
  created:
    - climate-risk-portfolio.Rproj
    - .gitignore
    - .Renviron.example
    - README.md
    - .Rprofile
    - renv.lock
    - renv/activate.R
    - renv/settings.json
    - data/raw/.gitkeep
    - data/processed/.gitkeep
    - shared/R/.gitkeep
    - shared/tests/.gitkeep
    - shared/quarto/.gitkeep
    - scripts/.gitkeep
    - projects/01-multi-hazard/outputs/.gitkeep
    - projects/02-tcfd-screener/outputs/.gitkeep
    - projects/03-parametric-insurance/outputs/.gitkeep
    - projects/04-dashboard/outputs/.gitkeep
  modified: []
decisions:
  - "Used renv::snapshot(type='all') to capture all installed packages since no source files exist yet to drive dependency detection"
  - "tmap pinned to exactly 4.2 to avoid v3/v4 API incompatibility; lockfile enforces this for all collaborators"
  - "ecmwfr 2.0.3 (v2.x) selected to handle post-October-2024 CDS personal access token auth (no UID)"
  - "renv initialized with bare=TRUE then type='all' snapshot to control lockfile explicitly"
metrics:
  duration_minutes: 6
  completed_date: "2026-03-03"
  tasks_completed: 2
  tasks_total: 2
  files_created: 18
  files_modified: 0
---

# Phase 0 Plan 1: Monorepo Skeleton and renv Bootstrap Summary

**One-liner:** Monorepo skeleton established with .Rproj/here() root anchor, renv 1.1.7 lockfile (127 packages), tmap 4.2 pinned, ecmwfr 2.0.3 for post-Oct-2024 CDS auth, and .gitignore-first protection for data/credentials.

## What Was Created

### Task 1: Monorepo Skeleton

| File | Purpose |
|------|---------|
| `climate-risk-portfolio.Rproj` | RStudio project root; here() anchor |
| `.gitignore` | Excludes data/raw/, data/processed/, .Renviron, *.nc, *.tif, *.tiff, *.nc4, *.grib, *.zip |
| `.Renviron.example` | Committed credential template with placeholder CDSAPI_KEY |
| `README.md` | Setup instructions, prerequisites, directory structure, data download docs |
| `data/raw/.gitkeep` | Skeleton for gitignored raw data directory |
| `data/processed/.gitkeep` | Skeleton for gitignored processed data directory |
| `shared/R/.gitkeep` | Shared utility functions directory |
| `shared/tests/.gitkeep` | Shared testthat tests directory |
| `shared/quarto/.gitkeep` | Shared Quarto template directory |
| `scripts/.gitkeep` | Data download scripts directory |
| `projects/01-multi-hazard/outputs/.gitkeep` | Phase 1 outputs directory |
| `projects/02-tcfd-screener/outputs/.gitkeep` | Phase 2 outputs directory |
| `projects/03-parametric-insurance/outputs/.gitkeep` | Phase 3 outputs directory |
| `projects/04-dashboard/outputs/.gitkeep` | Phase 4 outputs directory |

### Task 2: renv Bootstrap

| File | Purpose |
|------|---------|
| `.Rprofile` | Auto-sources renv/activate.R on R session start |
| `renv.lock` | 127-package pinned lockfile (R 4.5.2) |
| `renv/activate.R` | renv bootstrapper (auto-installs renv if missing on fresh clone) |
| `renv/settings.json` | renv project settings |

## Package Versions Locked

| Package | Version | Role |
|---------|---------|------|
| tmap | **4.2** | Spatial mapping (v4 pinned; v3/v4 API incompatibility) |
| ecmwfr | **2.0.3** | ERA5 download (v2.x for post-Oct-2024 CDS personal access token auth) |
| here | 1.0.2 | Project-relative paths (root detection via .Rproj) |
| terra | 1.8-93 | Raster spatial data (replaces deprecated raster package) |
| sf | 1.1-0 | Vector spatial data |
| ggplot2 | 4.0.2 | Base visualization layer |
| testthat | 3.3.2 | Smoke testing framework |
| chirps | 1.1 | CHIRPS rainfall data (no auth) |
| geodata | 0.6-6 | GADM administrative boundaries (no auth) |
| quarto | 1.5.1 | Report rendering R integration |
| httr | 1.4.8 | HTTP downloads (JRC flood maps) |
| jsonlite | 2.0.0 | JSON parsing utilities |
| RColorBrewer | 1.1-3 | Color palettes |
| scales | 1.4.0 | ggplot2 axis/color scales |

**Total packages in lockfile:** 127

## Verification Results

All success criteria confirmed:

- `climate-risk-portfolio.Rproj` at repo root
- `.gitignore` excludes `data/raw/`, `data/processed/`, `.Renviron`, `*.nc`, `*.tif` before any data files
- `renv.lock` captures all 127 packages; tmap 4.x and ecmwfr 2.x confirmed
- `here()` resolves to `C:/Users/Admin/Desktop/Claude Codes` (repo root) with `.Rproj` found
- `.Rprofile` sources `renv/activate.R` (one line, standard renv pattern)
- All four `projects/0{1-4}-*/outputs/` directories exist
- No credentials, no data files, no absolute paths in any committed file

## Deviations from Plan

### Auto-fixed Issues

None — plan executed exactly as written, with one expected technical adjustment:

**Snapshot method:** Used `renv::snapshot(type="all")` instead of the default `renv::snapshot()` after `renv::init(bare=TRUE)`. The default snapshot scans source files for `library()` and `require()` calls to detect used packages. Since no R project source files exist yet (they are created in Plans 02 and 03), the default scan would produce an empty lockfile. `type="all"` captures all packages installed in the renv library, which is the correct approach for bootstrapping a monorepo before any project code exists. This matches the intent of the plan (lock all portfolio packages) and is documented in the renv official docs as the appropriate method for this scenario.

**Note on renv::status() output:** `renv::status()` reports packages as "recorded" but "not used" (used=n). This is expected — no source files exist yet to trigger usage detection. The lockfile is valid and `renv::restore()` will succeed on a fresh clone.

## Key Patterns Established for Downstream Plans

1. **Single root renv.lock** covers entire monorepo. All sub-projects inherit the same package environment. Run `renv::restore()` once at repo root.

2. **here() root detection** via `.Rproj` at repo root. All R code must use `here::here()` exclusively — no `setwd()`, no absolute paths.

3. **Credential pattern**: `.Renviron` excluded by `.gitignore`; `.Renviron.example` committed as template. Check `Sys.getenv("CDSAPI_KEY")` before any ERA5 I/O.

4. **tmap v4.2 syntax**: All tmap code must use v4 API (`fill.scale = tm_scale_intervals()`), not v3 (`palette=`). Version locked in renv.

5. **terra over raster**: All raster operations use `terra` (SpatRaster). The deprecated `raster` package is in the lockfile only as a tmap dependency — never use it directly.

6. **Directory placeholders**: Empty directories tracked via `.gitkeep` files. When Plan 02 populates `shared/R/` with utility files, the `.gitkeep` should be removed.

## Commits

| Hash | Task | Description |
|------|------|-------------|
| 8f6aa6a | Task 1 | feat(00-01): create monorepo skeleton with .Rproj, .gitignore, and directory structure |
| 3dbdb3e | Task 2 | feat(00-01): bootstrap renv and create pinned lockfile for portfolio packages |

## Self-Check: PASSED

- [x] `climate-risk-portfolio.Rproj` exists at repo root
- [x] `.gitignore` excludes `data/raw/`, `.Renviron`, `*.tif`
- [x] `renv.lock` exists with 127 packages
- [x] `tmap` version in lockfile: 4.2 (v4 confirmed)
- [x] `ecmwfr` version in lockfile: 2.0.3 (v2.x confirmed)
- [x] Commits 8f6aa6a and 3dbdb3e exist in git log
- [x] `here()` resolves to repo root with `.Rproj` found
- [x] No temporary R scripts committed (cleaned up before commit)
