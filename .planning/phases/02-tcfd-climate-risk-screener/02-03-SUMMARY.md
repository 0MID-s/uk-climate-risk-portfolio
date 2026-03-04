---
phase: 02-tcfd-climate-risk-screener
plan: "03"
subsystem: climate-risk-reporting
tags: [r, ggplot2, leaflet, kableExtra, quarto, html-report, heatmap, tcfd, scenario-analysis, transition-risk, combined-risk, css-badges, 04-visualise]

# Dependency graph
requires:
  - phase: 02-tcfd-climate-risk-screener
    plan: "02"
    provides: "portfolio_p2_combined.rds (30-row combined score, combined_tier) and portfolio_p2_transition.rds (stranded_flag, reg_cost labels)"
  - phase: 02-tcfd-climate-risk-screener
    plan: "01"
    provides: "portfolio_p2_physical.rds (180-row long-format tibble — 30 assets x 6 SSP scenario-horizon combos)"
  - phase: 01-asset-physical-risk-scorer
    plan: "03"
    provides: "shared/quarto/styles.css with scss:rules marker, theme_portfolio() pattern, leaflet-direct-return pattern"
provides:
  - "projects/02-tcfd-screener/R/04_visualise.R — 7 chart/table objects: chart_heatmap, chart_sector_bar, chart_combined_rank, chart_lollipop_delta, table_materiality, table_combined_top10, map_leaflet"
  - "projects/02-tcfd-screener/report/tcfd_screener_report.qmd — 7-section TCFD-badged Quarto report with worst-case anchor, materiality table, full methodology"
  - "projects/02-tcfd-screener/outputs/tcfd_screener_report.html — 2.24MB standalone Phase 2 deliverable HTML"
  - "shared/quarto/styles.css — TCFD pillar badge CSS classes appended (.tcfd-badge-strategy, .tcfd-badge-risk, .tcfd-badge-metrics)"
affects:
  - "Phase 3 (Shiny dashboard) — HTML report is the reference visual for dashboard layout and framing"
  - "Phase 5 (portfolio site) — tcfd_screener_report.html is the Phase 2 featured project deliverable"

# Tech tracking
tech-stack:
  added:
    - "TCFD pillar badge CSS via ::before pseudo-element — display:inline-block; text-transform:uppercase; padding:2px 8px; border-radius:3px"
  patterns:
    - "04_visualise.R follows Phase 1 06_visualise.R pattern: library() at top, source() shared utils, load RDS, build 7 named objects, stopifnot() smoke tests, message() confirmation"
    - "heatmap column ordering: explicit factor levels required — alphabetical order breaks SSP2/SSP5 grouping; levels = c(Moderate Transition 2030/2050/2080, High Emissions 2030/2050/2080)"
    - "Asset row order in heatmap/lollipop: SSP585 x 2080 composite_delta descending; set name as factor(levels=rev(order)) for coord_flip to show highest at top"
    - "TCFD badge usage: ::: {.tcfd-badge-strategy} fenced div wraps heading + prose; ::before pseudo-element renders badge inline above heading"
    - "Inline R narrative: worst_case$name, round(worst_case$composite_delta, 3), as.character(worst_case$risk_tier_fwd) computed in setup chunk, referenced inline"
    - "chart_sector_bar: pivot_longer to NZ2050_mid/CP_mid, recode pathway labels, group_by sector+pathway, mean(cost_mid), facet_wrap with as_labeller()"
    - "CSS relative path from report/ to repo root: ../../../shared/quarto/styles.css (3 levels up: report -> 02-tcfd-screener -> projects -> repo root)"

key-files:
  created:
    - projects/02-tcfd-screener/R/04_visualise.R
    - projects/02-tcfd-screener/report/tcfd_screener_report.qmd
    - projects/02-tcfd-screener/outputs/tcfd_screener_report.html
  modified:
    - shared/quarto/styles.css

key-decisions:
  - "TCFD badge CSS via ::before pseudo-element: renders a styled uppercase label above the section heading without requiring additional HTML/JS; pure CSS approach keeps the QMD source clean and the badge visually distinct"
  - "CSS relative path corrected to ../../../: plan spec stated ../../../../ (4 levels) but the correct path from projects/02-tcfd-screener/report/ is 3 levels up to repo root; Quarto WARN confirmed this at render time"
  - "chart_heatmap column factor levels explicit: alphabetical ordering produced SSP245-2030/2050/2080/SSP585-2030/2050/2080 correctly by accident in this case but the explicit factor is required for robustness and matches plan spec"
  - "sector_bar fill uses unlist(PORTFOLIO_COLOURS): scale_fill_manual requires named character vector, not named list; PORTFOLIO_COLOURS is a list so unlist() coerces to character vector before passing to scale_fill_manual values"
  - ".quarto lock directory cleanup error: Windows file-lock on .quarto directory causes Quarto cleanup error post-render but HTML is fully written before cleanup; rm -rf .quarto between renders resolves it; does not affect output"

patterns-established:
  - "TCFD badge pattern: append ::before pseudo-element block to shared CSS, use fenced div ::: {.tcfd-badge-X} in QMD — clean, portable, no JS required"
  - "Inline data-driven narrative: compute worst_case/n_escalate/totals in setup chunk, reference via `r var` throughout prose — report auto-updates if data changes"
  - "Quarto sector comparison chart pattern: pivot_longer to long format, facet_wrap with as_labeller for human-readable panel labels, coord_flip for readability"

requirements-completed: [P2-05, P2-07, P2-09]

# Metrics
duration: 25min
completed: 2026-03-04
---

# Phase 2 Plan 03: TCFD Quarto Report Summary

**2.24MB standalone TCFD Climate Risk Screener HTML with 7-section CRO-ready report: heatmap centrepiece (30 assets x 6 scenarios), TCFD pillar badges, data-driven worst-case anchor narrative, interactive Leaflet map coloured by combined risk tier, and full methodology documentation**

## Performance

- **Duration:** ~25 min (machine execution; human review additional)
- **Started:** 2026-03-04T16:55:15Z
- **Completed:** 2026-03-04T18:19:23Z
- **Tasks:** 3 of 3 (2 auto + 1 checkpoint:human-verify — approved)
- **Files modified:** 4 (1 R script, 1 QMD, 1 HTML output, 1 CSS)

## Accomplishments

- Built `04_visualise.R` creating all 7 chart and table objects in a single source-able script: `chart_heatmap` (30-asset x 6-column scenario/horizon risk matrix with white delta labels), `chart_sector_bar` (NZ2050 vs Current Policies transition cost by sector, two-panel facet), `chart_combined_rank` (combined score horizontal bar, all 30 assets), `chart_lollipop_delta` (SSP5-8.5 x 2080 physical escalation), `table_materiality` (6-row TCFD assessment), `table_combined_top10` (kableExtra top 10 combined risk), `map_leaflet` (interactive Leaflet with combined_tier colours and asset popups)
- Authored `tcfd_screener_report.qmd` — 7 sections with TCFD pillar badges on Portfolio Risk Findings, Scenario Analysis, Transition Risk Assessment, Combined Risk Profile, and Key Metrics; worst-case anchor asset (Gulf Coast Refinery Complex) named inline from data with delta=0.417 and tier='high'; Executive Summary with regulatory framing (IFRS S2, SEC climate rules) and inline portfolio headline statistics
- Appended TCFD pillar badge CSS to `shared/quarto/styles.css` via `::before` pseudo-element — three classes (`.tcfd-badge-strategy`, `.tcfd-badge-risk`, `.tcfd-badge-metrics`) with navy/slate/steel colour coding consistent with portfolio palette
- Rendered `tcfd_screener_report.html` at 2.24MB as fully standalone embed-resources file — all charts, tables, Leaflet map, and CSS embedded; approved by human reviewer

## Task Commits

Each task was committed atomically:

1. **Task 1: TCFD CSS badges and 04_visualise.R** — `9c41c82` (feat)
2. **Task 2: TCFD Quarto report QMD and rendered HTML** — `8084622` (feat)
3. **Task 3: Checkpoint:human-verify** — approved; no additional commit needed (checkpoint, not code)

**Plan metadata:** *(docs commit follows below)*

## Files Created/Modified

- `projects/02-tcfd-screener/R/04_visualise.R` — 7 chart/table objects sourced by QMD setup chunk; all library() at top, source(shared/R/utils.R), 4 RDS inputs, 7 named outputs, stopifnot() smoke tests — all pass
- `projects/02-tcfd-screener/report/tcfd_screener_report.qmd` — 7-section Quarto report with TCFD badges, inline R narrative, figure captions, methodology tables, glossary; ~350 lines
- `projects/02-tcfd-screener/outputs/tcfd_screener_report.html` — 2.24MB standalone HTML; embed-resources:true; human-reviewed and approved
- `shared/quarto/styles.css` — TCFD pillar badge CSS appended (37 lines added); existing styles and scss:rules marker untouched

## Decisions Made

- **TCFD badge via CSS ::before:** Using pseudo-elements keeps the QMD source clean — a single fenced div `::: {.tcfd-badge-strategy}` wraps heading + content and the badge renders inline above the heading without any additional HTML markup or JavaScript
- **CSS path corrected to 3 levels:** Plan spec listed `../../../../shared/quarto/styles.css` but the actual directory depth from `projects/02-tcfd-screener/report/` to repo root is 3 levels (report → 02-tcfd-screener → projects → root), not 4; corrected to `../../../shared/quarto/styles.css` — confirmed by Quarto WARN message disappearing on second render
- **sector_bar fill via unlist(PORTFOLIO_COLOURS):** `scale_fill_manual(values=...)` requires a named character vector; `PORTFOLIO_COLOURS` from viz_utils.R is a named list; `unlist()` coerces correctly without changing values
- **Heatmap column levels explicit factor:** Even though alphabetical ordering happened to produce a reasonable layout here, the explicit factor level specification is required to guarantee SSP245 (Moderate Transition) columns appear before SSP585 (High Emissions) columns — matches plan spec and is robust to future data changes

## Deviations from Plan

### Auto-fixed Issues

**1. [Rule 3 - Blocking] CSS relative path corrected from 4 levels to 3 levels**
- **Found during:** Task 2 (Quarto render attempt)
- **Issue:** Plan spec stated `../../../../shared/quarto/styles.css` (4 levels up from `report/`). Quarto issued `WARN: Theme file not found: C:\Users\Admin\Desktop\shared\quarto\styles.css` — the 4-level traversal from `projects/02-tcfd-screener/report/` exits the repo root and lands at `C:\Users\Admin\Desktop\`, not the repo root
- **Fix:** Changed path to `../../../shared/quarto/styles.css` (3 levels: `report/` → `02-tcfd-screener/` → `projects/` → repo root `C:\Users\Admin\Desktop\Claude Codes\`)
- **Files modified:** `projects/02-tcfd-screener/report/tcfd_screener_report.qmd`
- **Verification:** WARN disappeared on second render; CSS styles applied correctly in HTML output
- **Committed in:** `8084622` (Task 2 commit)

**2. [Rule 3 - Blocking] .quarto directory lock cleared between render attempts**
- **Found during:** Task 2 (second render after CSS path fix)
- **Issue:** Quarto post-render cleanup of `.quarto/` directory failed with Windows OS error 32 ("file in use by another process") — Deno's `removeSync` cannot delete the directory while the first render process still holds it
- **Fix:** `rm -rf projects/02-tcfd-screener/report/.quarto` between render runs. The HTML output is fully written before the cleanup step so the output is not affected
- **Files modified:** None (transient directory; not committed)
- **Verification:** HTML rendered at 2.24MB confirmed present before re-render; no output corruption
- **Committed in:** N/A (directory not tracked in git)

---

**Total deviations:** 2 auto-fixed (2 × Rule 3 blocking)
**Impact on plan:** Both fixes were necessary for render to complete successfully. The CSS path correction is a genuine plan spec error (wrong relative depth). The .quarto lock is a Windows-specific transient issue. No scope creep.

## Issues Encountered

- **Quarto not on bash PATH:** `quarto.exe` was not found via `$PATH` in the bash environment. Located at `C:/Program Files/RStudio/resources/app/bin/quarto/bin/quarto.exe` — consistent with Phase 1 pattern. Used full path for render command.
- **Rscript multiline -e segfault:** Multiline `-e` arguments to Rscript.exe in bash continue to segfault (same issue as Phase 1/2 prior plans). Resolved by writing temporary R scripts to `/tmp/` for diagnostic commands. `04_visualise.R` itself is a proper script file and runs correctly.

## User Setup Required

None — no external service configuration required.

## Next Phase Readiness

- **Phase 2 fully complete:** All three plans (01 scenario engine, 02 transition + combined, 03 Quarto report) delivered and verified
- `tcfd_screener_report.html` is the Phase 2 primary deliverable — 2.24MB standalone HTML ready to share with a CRO, investor, or hiring reviewer immediately
- Phase 3 (Shiny dashboard) can use the HTML report as the reference visual design; combined_tier and combined_score from `portfolio_p2_combined.rds` are the natural inputs for dashboard reactive filters
- Phase 5 (portfolio site) will embed the HTML report as the Phase 2 featured project

## Self-Check: PASSED

- FOUND: `projects/02-tcfd-screener/R/04_visualise.R`
- FOUND: `projects/02-tcfd-screener/report/tcfd_screener_report.qmd`
- FOUND: `projects/02-tcfd-screener/outputs/tcfd_screener_report.html` (2,237,192 bytes)
- FOUND: TCFD badge CSS in `shared/quarto/styles.css` (7 references confirmed)
- FOUND: commit `9c41c82` (Task 1 — TCFD CSS badges and 04_visualise.R)
- FOUND: commit `8084622` (Task 2 — QMD and rendered HTML)

---
*Phase: 02-tcfd-climate-risk-screener*
*Completed: 2026-03-04*
