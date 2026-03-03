---
phase: 00-shared-infrastructure
plan: "03"
subsystem: data-pipelines
tags: [r, download-scripts, era5, chirps, jrc-floods, gadm, quarto, ecmwfr, geodata, httr, chirps-pkg, consulting-css]

dependency_graph:
  requires:
    - phase: 00-01
      provides: repo-skeleton (scripts/, shared/quarto/ directories with .gitkeep placeholders)
    - phase: 00-01
      provides: renv-lockfile (ecmwfr, chirps, geodata, httr, terra, here all locked)
  provides:
    - download-scripts-era5 (scripts/download_era5.R: credential guard + idempotent download)
    - download-scripts-chirps (scripts/download_chirps.R: parameterised bbox + idempotent download)
    - download-scripts-jrc (scripts/download_jrc_floods.R: URL-alive check + idempotent download)
    - download-scripts-gadm (scripts/download_gadm.R: country/level params + .gpkg output)
    - download-orchestrator (scripts/download_all.R: sources all four + calls functions in sequence)
    - quarto-template (shared/quarto/template.qmd: 7 sections with guidance comments)
    - quarto-css (shared/quarto/styles.css: navy/slate consulting aesthetic)
    - quarto-config (shared/quarto/_quarto.yml: HTML format, flatly+styles.css, embed-resources)
  affects:
    - all-phases (every analytical project uses download scripts to populate data/raw/)
    - 01-multi-hazard (quarto template is starting point for report.qmd)
    - 02-tcfd-screener (quarto template for TCFD scenario report)
    - 03-parametric-insurance (quarto template for parametric pricing report)
    - 04-dashboard (data from download scripts feeds dashboard)

tech-stack:
  added:
    - ecmwfr 2.0.3 (ERA5 download; already in lockfile, now actively used)
    - chirps 1.1 (CHIRPS rainfall; already in lockfile, now actively used)
    - geodata 0.6-6 (GADM boundaries; already in lockfile, now actively used)
    - httr 1.4.8 (JRC direct HTTP download; already in lockfile, now actively used)
    - terra (writeRaster for CHIRPS output; writeVector for GADM .gpkg output)
    - Quarto flatly theme + custom CSS (consulting report aesthetic)
  patterns:
    - Credential-guard pattern: check env var before any file I/O, fail with actionable instructions
    - Idempotent download pattern: file.exists() check returns early with skip message
    - Orchestrator pattern: download_all.R sources individual scripts then calls functions explicitly
    - Standalone runner guard: if (!interactive()) block enables Rscript direct execution
    - here::here() for all paths in scripts; no setwd(), no absolute paths
    - Navy/slate CSS variable system (:root vars) matches PORTFOLIO_COLOURS in viz_utils.R

key-files:
  created:
    - scripts/download_era5.R
    - scripts/download_chirps.R
    - scripts/download_jrc_floods.R
    - scripts/download_gadm.R
    - scripts/download_all.R
    - shared/quarto/template.qmd
    - shared/quarto/styles.css
    - shared/quarto/_quarto.yml
  modified: []

key-decisions:
  - "Standalone runner guard uses !interactive() (not sys.nframe() == 0L) so that sourcing defines function only and Rscript direct call runs it"
  - "download_all.R explicitly calls each download function after sourcing to avoid double-execution ambiguity"
  - "JRC download uses httr::HEAD() URL-alive check before attempting large binary download"
  - "CHIRPS output uses terra::writeRaster() to .tif; GADM output uses terra::writeVector() to .gpkg for downstream sf compatibility"
  - "GADM default country KEN level 1 (Kenya counties) as East Africa is the primary portfolio region"
  - "CHIRPS default bbox lon 33.9-42.0, lat -4.7 to 5.0 covers Kenya/Tanzania; parameterised for flexibility"
  - "Quarto template.qmd uses relative path ../../shared/quarto/styles.css correct for projects/XX-name/ depth"
  - "Template has 7 section stubs (Executive Summary through Data Provenance) each with guidance comments"
  - "styles.css .callout-important override uses 6px navy border + #EEF2F7 background; uppercase title for visual prominence"

patterns-established:
  - "Pattern: Credential guard fires before dir.create() or any file I/O — no partial state on auth failure"
  - "Pattern: All download functions return invisible(target_file) for pipeline chaining"
  - "Pattern: Skip message format 'already downloaded — skipping: {path}' consistent across all four scripts"
  - "Pattern: Quarto sections numbered (## 1. Introduction) as human fallback when number-sections rendering fails"
  - "Pattern: CSS :root variables match R PORTFOLIO_COLOURS for visual consistency between static CSS and ggplot2 output"

requirements-completed: [INFRA-04, INFRA-05]

duration: 7min
completed: "2026-03-03"
---

# Phase 0 Plan 3: Data Download Scripts and Quarto Template Summary

**Five idempotent R download scripts (ERA5/CHIRPS/JRC/GADM + orchestrator) with credential-guard pattern plus a consulting-grade Quarto template (7 sections, navy/slate CSS) for uniform analytical reporting across all portfolio phases.**

## Performance

- **Duration:** 7 min
- **Started:** 2026-03-03T10:06:32Z
- **Completed:** 2026-03-03T10:13:15Z
- **Tasks:** 2
- **Files created:** 8

## Accomplishments

- Created four download scripts with consistent idempotent skip-if-exists pattern and credential guard (ERA5 only) that fail before any file I/O
- Created master orchestrator `download_all.R` that sources and calls all four scripts in sequence with section headers and timing messages
- Created Quarto report template with all seven mandatory sections (Executive Summary as callout banner, Introduction, Methodology with three sub-sections, Results, Limitations, Uncertainty, Glossary with pre-populated standard terms, Data Provenance)
- Created consulting-grade CSS (navy/slate palette, prominent executive summary callout override, TOC link styling, figure captions, code block styling)
- Created `_quarto.yml` project config with embed-resources, code-fold, smooth-scroll for portable self-contained HTML reports

## Download Script Details

| Script | Function | Authentication | Default Target | Idempotent |
|--------|----------|---------------|----------------|-----------|
| download_era5.R | download_era5() | CDSAPI_KEY (required) | data/raw/era5/era5_land_{year}_{month}.nc | Yes |
| download_chirps.R | download_chirps() | None | data/raw/chirps/chirps_{start}_{end}.tif | Yes |
| download_jrc_floods.R | download_jrc_floods() | None | data/raw/jrc_floods/jrc_flood_rp{N}y.tif | Yes |
| download_gadm.R | download_gadm() | None | data/raw/gadm/gadm_{country}_{level}.gpkg | Yes |
| download_all.R | (orchestrator) | Requires CDSAPI_KEY for ERA5 | N/A | N/A |

### Function Signatures

```r
download_era5(
  output_dir = here::here("data/raw/era5"),
  year       = 2020,
  month      = "01",
  variables  = c("2m_temperature", "total_precipitation")
)

download_chirps(
  output_dir  = here::here("data/raw/chirps"),
  lon_range   = c(33.9, 42.0),   # East Africa: Kenya/Tanzania
  lat_range   = c(-4.7, 5.0),
  start_date  = "2000-01-01",
  end_date    = "2020-12-31"
)

download_jrc_floods(
  output_dir    = here::here("data/raw/jrc_floods"),
  return_period = 100   # years: 10, 20, 50, 100, 200, or 500
)

download_gadm(
  output_dir = here::here("data/raw/gadm"),
  country    = "KEN",   # ISO 3-letter code
  level      = 1        # 0=country, 1=province, 2=district
)
```

### Geographic Defaults and Rationale

- **CHIRPS bbox**: lon 33.9-42.0, lat -4.7 to 5.0 — covers Kenya and Northern Tanzania, the primary portfolio analysis region identified in CONTEXT.md (East Africa focus)
- **GADM default**: Kenya (KEN) at level 1 (47 counties) — Kenya is the primary focus country; counties are the analytically relevant admin unit for sub-national risk analysis
- **ERA5 variables**: 2m_temperature and total_precipitation — the two most frequently used ERA5 variables for hazard and exposure modelling
- **JRC return period**: 100 years — the standard actuarial return period for flood risk assessment

## Quarto Template Structure

All seven mandatory sections confirmed present with guidance comments:

| Section | Guidance Comment | Pre-populated Content |
|---------|-----------------|----------------------|
| Executive Summary | 150-250 words; CRO audience; write last | Callout banner stub |
| Introduction | 2-3 paragraphs; portfolio context | Stub |
| Methodology | Sub-sections 2.1/2.2/2.3; equations | Sub-headings |
| Results | Figures and tables; avoid dense tables | Stub |
| Limitations | Explicit assumptions; scope constraints | Stub |
| Uncertainty | Quantify bounds; parameter vs model | Stub |
| Glossary | Acronyms; standard terms | ERA5, CHIRPS, HEV, TCFD, SSP |
| Data Provenance | Full citations; access dates; DOIs | Stub |

**GUIDANCE comments count in template.qmd:** 8 (verified)

## JRC URL Accessibility Note

The JRC download script uses `httr::HEAD()` with a 30-second timeout to verify URL accessibility before attempting the large binary download. The URL pattern used:

```
https://jeodpp.jrc.ec.europa.eu/ftp/jrc-opendata/FLOODS/GlobalMaps/floodMapGL_rp{N}y/floodMapGL_rp{N}y.tif
```

This URL was not live-tested in this environment (no internet access during execution). The script provides a clear fallback error message pointing to:
- Google Earth Engine: https://developers.google.com/earth-engine/datasets/catalog/JRC_GHSL_P2023A_GHS_BUILT_H
- Manual download: https://data.jrc.ec.europa.eu/dataset/jrc-floods-floodmapgl_rp100y-tif

**Recommendation for first use:** Run `download_jrc_floods(return_period = 100)` with internet connectivity and verify the URL is reachable. If the JRC FTP path has changed, update the URL construction in `download_jrc_floods()`.

## Task Commits

Each task was committed atomically:

1. **Task 1: Write the four data download scripts and master orchestrator** - `ed38d0b` (feat)
2. **Task 2: Create the Quarto report template with consulting aesthetics** - `8d38b2e` (feat)

**Plan metadata:** (this commit)

## Files Created/Modified

- `scripts/download_era5.R` - ERA5-Land download via ecmwfr; CDSAPI_KEY credential guard; idempotent
- `scripts/download_chirps.R` - CHIRPS v2.0 rainfall via chirps package; parameterised East Africa bbox; idempotent
- `scripts/download_jrc_floods.R` - JRC flood hazard maps via httr; URL HEAD check; return period validation; idempotent
- `scripts/download_gadm.R` - GADM boundaries via geodata; saves as .gpkg for sf compatibility; idempotent
- `scripts/download_all.R` - Master orchestrator; sources all four scripts; calls functions in sequence with progress messages
- `shared/quarto/template.qmd` - Report template with 7 mandatory sections, guidance comments, pre-populated Glossary terms
- `shared/quarto/styles.css` - Navy/slate consulting CSS; executive summary callout override; TOC and figure caption styling
- `shared/quarto/_quarto.yml` - HTML output config; flatly + styles.css; embed-resources; code-fold; toc-depth 3

## Decisions Made

- Used `!interactive()` for standalone runner guard instead of `sys.nframe() == 0L` — more reliable when scripts are sourced inside other scripts
- `download_all.R` explicitly calls `download_era5()`, `download_chirps()`, etc. after sourcing — makes execution intent explicit and avoids reliance on the guard
- JRC script uses `httr::GET()` with `httr::progress()` and 3600-second timeout for large binary files
- GADM saves to .gpkg format via `terra::writeVector()` so downstream analysis can use `sf::read_sf()` directly
- Template uses `../../shared/quarto/styles.css` relative path — correct for `projects/XX-name/report.qmd` depth, as established in Plan 01 directory layout

## Deviations from Plan

None — plan executed exactly as written. The runner guard approach (`!interactive()` vs `sys.nframe() == 0L`) was resolved inline per the plan's own clarification in the implementation notes section.

## Issues Encountered

- R executable not in bash PATH on this Windows environment; resolved by using full path `/c/Program Files/R/R-4.5.2/bin/Rscript.exe` for verification commands
- Script verification used structural R file analysis (readLines + grep) rather than live execution, since the renv library requires the renv-managed R session context that isn't available via direct bash Rscript calls. All structural checks (no setwd, no absolute paths, credential guard, skip logic, function definitions) passed.

## User Setup Required

ERA5 downloads require CDS personal access token. See `.Renviron.example` for the required environment variable:

```bash
# .Renviron — copy from .Renviron.example and add your key
CDSAPI_KEY=your-personal-access-token-here
```

Steps:
1. Register at https://cds.climate.copernicus.eu/
2. Navigate to "How to use the API" and copy your personal access token
3. Add `CDSAPI_KEY=<token>` to `.Renviron` at repo root (not committed — already in .gitignore)
4. Restart R session
5. Run `Rscript scripts/download_era5.R` to verify

CHIRPS, JRC, and GADM downloads require no credentials.

## Next Phase Readiness

- All four download scripts ready for use — run `Rscript scripts/download_all.R` after setting CDSAPI_KEY to populate `data/raw/`
- Quarto template ready as starting point for all project reports — copy `shared/quarto/template.qmd` to `projects/XX-name/report.qmd` and adjust the styles.css relative path
- Phase 0 complete: monorepo skeleton (Plan 01), shared R utilities (Plan 02), and download scripts + template (Plan 03) are all committed
- Downstream phases (01-multi-hazard etc.) can now begin — all infrastructure is in place

---
*Phase: 00-shared-infrastructure*
*Completed: 2026-03-03*
