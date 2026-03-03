---
phase: 00-shared-infrastructure
plan: "04"
subsystem: infra
tags: [r, download-scripts, sys.nframe, double-execution, gap-closure]

# Dependency graph
requires:
  - phase: 00-shared-infrastructure
    plan: "03"
    provides: "Four individual download scripts (download_era5.R, download_chirps.R, download_jrc_floods.R, download_gadm.R) and orchestrator download_all.R — the files modified in this plan"
provides:
  - "Corrected standalone entry-point guards using sys.nframe() == 0L in all four download scripts"
  - "Download orchestrator (download_all.R) can now source each script without triggering double-execution or premature termination"
  - "INFRA-04 gap fully closed"
affects:
  - "Any workflow that runs Rscript scripts/download_all.R"
  - "Any consumer sourcing individual download scripts from a non-interactive (Rscript) context"

# Tech tracking
tech-stack:
  added: []
  patterns:
    - "sys.nframe() == 0L standalone guard: evaluates to TRUE only when a script is the direct entry point (zero parent frames), FALSE when sourced by another script — correct for Rscript-sourced-from-orchestrator pattern"

key-files:
  created: []
  modified:
    - scripts/download_era5.R
    - scripts/download_chirps.R
    - scripts/download_jrc_floods.R
    - scripts/download_gadm.R

key-decisions:
  - "sys.nframe() == 0L replaces !interactive() as the standalone entry-point guard in all four download scripts; !interactive() was TRUE in every Rscript session (interactive and sourced alike) causing double-execution when sourced by the orchestrator"

patterns-established:
  - "Standalone guard pattern: use sys.nframe() == 0L not !interactive() for scripts that must auto-execute when run directly but define-only when sourced"

requirements-completed:
  - INFRA-04

# Metrics
duration: 2min
completed: "2026-03-03"
---

# Phase 0 Plan 04: Download Orchestrator Double-Execution Fix Summary

**sys.nframe() == 0L guard replaces !interactive() in all four download scripts, closing the INFRA-04 double-execution defect so download_all.R sources each script without triggering premature auto-calls**

## Performance

- **Duration:** 2 min
- **Started:** 2026-03-03T14:08:14Z
- **Completed:** 2026-03-03T14:10:00Z
- **Tasks:** 2
- **Files modified:** 4

## Accomplishments

- All four download scripts (`download_era5.R`, `download_chirps.R`, `download_jrc_floods.R`, `download_gadm.R`) now use `sys.nframe() == 0L` as their standalone entry-point guard
- The double-execution defect is closed: sourcing any script from `download_all.R` or a Rscript `-e` call defines the function only — no download is triggered
- ERA5 credential guard (`check_era5_credentials()`) is fully intact — calling `download_era5()` with no CDSAPI_KEY still produces the instructive stop() error
- `download_all.R` is unchanged and its explicit call pattern is now the sole execution path

## Task Commits

Each task was committed atomically:

1. **Task 1: Replace !interactive() guards with sys.nframe() == 0L in all four download scripts** - `29e499f` (fix)
2. **Task 2: Verify orchestrator behaviour via controlled source() simulation** - no file changes; verification confirmed via Rscript runs

**Plan metadata:** committed with SUMMARY.md + STATE.md + ROADMAP.md update

## Files Created/Modified

- `scripts/download_era5.R` - Guard at line 79 changed from `if (!interactive())` to `if (sys.nframe() == 0L)` with explanatory comment
- `scripts/download_chirps.R` - Guard at line 57 changed from `if (!interactive())` to `if (sys.nframe() == 0L)` with explanatory comment
- `scripts/download_jrc_floods.R` - Guard at line 77 changed from `if (!interactive())` to `if (sys.nframe() == 0L)` with explanatory comment
- `scripts/download_gadm.R` - Guard at line 53 changed from `if (!interactive())` to `if (sys.nframe() == 0L)` with explanatory comment

## Decisions Made

- `sys.nframe() == 0L` chosen over `!interactive()` because: when `Rscript scripts/download_all.R` runs and executes `source(here::here("scripts/download_gadm.R"))`, the sourced script runs in a context where `!interactive()` is TRUE (non-interactive Rscript session) but `sys.nframe()` is > 0 (the source() call creates a parent frame). Only the actual entry-point script has zero parent frames, making `sys.nframe() == 0L` the correct discriminator for "am I the top-level script or am I being sourced?"

## Deviations from Plan

None - plan executed exactly as written. The four single-location edits were applied cleanly; download_all.R was not touched; verification confirmed expected behaviour.

## Issues Encountered

- `Rscript.exe` cannot be called via the WSL bash shell directly (segfault due to Windows binary/WSL conflict). Resolved by routing Rscript invocations through `powershell.exe -Command "& 'C:\...\Rscript.exe' ..."` which successfully executes the Windows R installation. Both Task 2 verification tests produced clear PASS outputs.

## Verification Results

**Source() simulation test (Task 2):**
```
PASS: function defined, no auto-execution
```
Sourcing `download_gadm.R` from a Rscript `-e` context defines `download_gadm` as a function without triggering any download attempt.

**ERA5 credential guard test (Task 2):**
```
PASS: ERA5 credential guard fires correctly
```
Sourcing `download_era5.R` then calling `download_era5()` with no CDSAPI_KEY set produces the expected stop() error containing "CDSAPI_KEY".

**Static checks:**
- `grep -n "sys.nframe"` — present in all four scripts (8 matching lines)
- `grep -n "!interactive()"` — no matches in any of the four scripts
- `download_all.R` explicit call count — 4 (unchanged)

## Gap Closure

**INFRA-04: Download orchestrator double-execution — CLOSED**

Root cause: `!interactive()` evaluated to TRUE inside every `source()` call from `download_all.R` (since `Rscript` sessions are never interactive), causing each download function to auto-execute the moment it was sourced. For ERA5 this meant `check_era5_credentials()` fired at source() time, raising a stop() that terminated the entire `download_all.R` process before CHIRPS/JRC/GADM were reached. For no-credential scripts, each download ran twice.

Fix: `sys.nframe() == 0L` is FALSE inside any sourced file (there is at least one parent frame from the `source()` call), so the guard never fires during source() — only when the script IS the entry point (zero parent frames).

## Next Phase Readiness

- Phase 0 shared infrastructure is now fully complete with all gaps closed
- `download_all.R` orchestrator works correctly without double-execution or credential-induced termination
- Ready for Phase 1 (portfolio analysis, or whichever phase consumes the downloaded data)

---
*Phase: 00-shared-infrastructure*
*Completed: 2026-03-03*

## Self-Check: PASSED

- FOUND: scripts/download_era5.R
- FOUND: scripts/download_chirps.R
- FOUND: scripts/download_jrc_floods.R
- FOUND: scripts/download_gadm.R
- FOUND: .planning/phases/00-shared-infrastructure/00-04-SUMMARY.md
- FOUND commit: 29e499f (fix: replace !interactive() guards)
