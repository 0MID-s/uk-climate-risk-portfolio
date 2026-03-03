# Roadmap: Climate Risk Analytics Portfolio

## Overview

Six phases delivering a four-project climate risk analytics portfolio from shared infrastructure through to GitHub publication. Phase 0 builds the monorepo skeleton and shared R utilities. Phases 1-3 each deliver one complete, self-contained analytical project (multi-hazard index, TCFD screener, parametric trigger), following the dependency chain where each project's outputs feed the next. Phase 4 synthesises everything into an interactive Shiny dashboard. Phase 5 polishes cross-project consistency and publishes the portfolio. The ordering is driven by component reuse: P1 builds hazard functions reused by P2, P2 builds portfolio profiling reused by P4, P3 produces backtest outputs consumed by P4.

## Phases

**Phase Numbering:**
- Integer phases (0, 1, 2, 3, 4, 5): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [x] **Phase 0: Shared Infrastructure** - Monorepo structure, renv, shared R utilities, data download scripts, and Quarto template (completed 2026-03-03)
- [ ] **Phase 1: Multi-Hazard Risk Index** - Three-hazard spatial risk scoring with HEV decomposition and sensitivity analysis
- [ ] **Phase 2: TCFD Physical Risk Screener** - Scenario-based physical risk screening for a synthetic asset portfolio
- [ ] **Phase 3: Parametric Trigger Design** - Historical rainfall trigger backtesting with basis risk as central output
- [ ] **Phase 4: Decision-Ready Dashboard** - Interactive Shiny dashboard integrating outputs from all three analytical projects
- [ ] **Phase 5: Polish and Publication** - Cross-project consistency, reproducibility verification, and GitHub publication

## Phase Details

### Phase 0: Shared Infrastructure
**Goal**: A reproducible monorepo foundation exists so that all subsequent projects share utilities, data pipelines, and reporting conventions from day one
**Depends on**: Nothing (first phase)
**Requirements**: INFRA-01, INFRA-02, INFRA-03, INFRA-04, INFRA-05
**Success Criteria** (what must be TRUE):
  1. Running `renv::restore()` in a fresh clone installs all dependencies without manual intervention
  2. Data download scripts retrieve ERA5, CHIRPS, JRC flood maps, and GADM boundaries to `data/raw/` with a single command per dataset
  3. Shared utility functions (data_loader, spatial_utils, hazard_utils, viz_utils, validation) load without error and pass basic smoke tests
  4. A new Quarto report generated from the template contains all mandatory sections (executive summary, methodology, limitations, uncertainty, glossary, data provenance)
**Plans**: 4 plans

Plans:
- [ ] 00-01-PLAN.md — Monorepo skeleton (.Rproj, .gitignore, directory structure) and renv lockfile bootstrap
- [ ] 00-02-PLAN.md — Shared R utility modules (data_loader, spatial_utils, hazard_utils, viz_utils, validation) and testthat smoke tests
- [ ] 00-03-PLAN.md — Data download scripts (ERA5, CHIRPS, JRC floods, GADM) and Quarto report template with consulting aesthetics
- [ ] 00-04-PLAN.md — Gap closure: fix download orchestrator double-execution (!interactive() guard replaced with sys.nframe() == 0L)

### Phase 1: Multi-Hazard Risk Index
**Goal**: A complete, published-quality multi-hazard risk index demonstrates the HEV framework with transparent methodology, spatial outputs, and sensitivity analysis
**Depends on**: Phase 0
**Requirements**: P1-01, P1-02, P1-03, P1-04, P1-05, P1-06, P1-07, P1-08
**Success Criteria** (what must be TRUE):
  1. Three hazard layers (flood, heat, wind) display correctly on an interactive Leaflet map at sub-county resolution
  2. Adjusting index weights in the weighting scheme produces visibly different risk scores, demonstrated by tornado/spider sensitivity diagrams
  3. The risk map shows spatially disaggregated scores that explicitly decompose into hazard, exposure, and vulnerability components (not hazard alone)
  4. The Quarto methodology report renders with equations, normalisation methodology, assumptions, uncertainty bounds, and a limitations section
  5. A non-specialist reader can follow the report from executive summary through methodology to outputs without undefined acronyms
**Plans**: TBD

Plans:
- [ ] 01-01: TBD
- [ ] 01-02: TBD
- [ ] 01-03: TBD

### Phase 2: TCFD Physical Risk Screener
**Goal**: A TCFD-aligned physical risk screening of a synthetic portfolio demonstrates scenario-based climate risk assessment at asset level across multiple time horizons
**Depends on**: Phase 1
**Requirements**: P2-01, P2-02, P2-03, P2-04, P2-05, P2-06, P2-07
**Success Criteria** (what must be TRUE):
  1. A 30-50 asset synthetic portfolio with realistic sector distribution and geocoding can be loaded and visualised on a map
  2. Switching between SSP2-4.5 and SSP5-8.5 scenarios at 2030, 2050, and 2080 produces meaningfully different asset-level risk scores
  3. Every asset is categorised into a risk tier (low/medium/high/critical) with documented, defensible thresholds
  4. The portfolio risk heatmap (hazard x scenario matrix) renders and communicates aggregate risk at a glance
  5. The TCFD-structured output report covers Strategy, Risk Management, and Metrics and Targets pillars with scenario-relative language (not false precision)
**Plans**: TBD

Plans:
- [ ] 02-01: TBD
- [ ] 02-02: TBD
- [ ] 02-03: TBD

### Phase 3: Parametric Trigger Design
**Goal**: A fully backtested parametric rainfall trigger with basis risk as the central analytical output demonstrates insurance-specific quantitative skills
**Depends on**: Phase 0 (uses shared data loaders; independent of P1/P2 analytically, but sequenced after P2 for single-developer focus)
**Requirements**: P3-01, P3-02, P3-03, P3-04, P3-05, P3-06, P3-07, P3-08
**Success Criteria** (what must be TRUE):
  1. 20+ years of historical daily rainfall data loads and plots correctly with no gaps in coverage
  2. The trigger specification document clearly defines the index, threshold, payout structure, and attachment point so that a non-specialist can understand what triggers a payout
  3. Backtesting produces a complete contingency table (hits, misses, false alarms, correct nulls) and the basis risk ratio is reported as a headline metric
  4. Binary and linear payout structures are compared side-by-side with quantified performance differences
  5. The Monte Carlo simulation produces a loss exceedance curve and pricing indication from 10,000+ iterations
**Plans**: TBD

Plans:
- [ ] 03-01: TBD
- [ ] 03-02: TBD
- [ ] 03-03: TBD

### Phase 4: Decision-Ready Dashboard
**Goal**: An interactive Shiny dashboard integrates all three analytical projects into a single decision-ready tool that a CRO or Head of Underwriting could use
**Depends on**: Phase 1, Phase 2, Phase 3
**Requirements**: P4-01, P4-02, P4-03, P4-04, P4-05, P4-06, P4-07
**Success Criteria** (what must be TRUE):
  1. The interactive Leaflet map displays the hazard risk layer with the synthetic asset portfolio overlaid, and clicking an asset shows its risk profile
  2. Filtering by hazard type, SSP scenario, time horizon, and risk tier updates all dashboard panels in real time
  3. Portfolio-level summary metrics (aggregate risk exposure by scenario) and asset-level drill-down views both function correctly
  4. Parametric trigger performance results and payout distribution charts from P3 are accessible within the dashboard
  5. The dashboard launches locally with documented run instructions (single command or clearly documented steps)
**Plans**: TBD

Plans:
- [ ] 04-01: TBD
- [ ] 04-02: TBD

### Phase 5: Polish and Publication
**Goal**: The portfolio is a coherent, professional body of work that a hiring manager can clone, reproduce, and evaluate without assistance
**Depends on**: Phase 4
**Requirements**: PUB-01, PUB-02, PUB-03, PUB-04, PUB-05
**Success Criteria** (what must be TRUE):
  1. All four projects use the same colour palettes and risk classification scheme -- visual consistency is immediately apparent
  2. Each project README contains a methodology summary, data source citations, and clear run instructions
  3. A shared glossary defines all acronyms and domain concepts (IPCC AR6, TCFD, SSP, HEV, basis risk, AEP, etc.) used across the portfolio
  4. Cloning the repository to a fresh machine and running `renv::restore()` followed by documented build steps reproduces all outputs without error
  5. GitHub publication is complete (with explicit user approval confirmed before any push)
**Plans**: TBD

Plans:
- [ ] 05-01: TBD
- [ ] 05-02: TBD

## Progress

**Execution Order:**
Phases execute in numeric order: 0 -> 1 -> 2 -> 3 -> 4 -> 5

| Phase | Plans Complete | Status | Completed |
|-------|----------------|--------|-----------|
| 0. Shared Infrastructure | 3/4 | Gap closure in progress | 2026-03-03 |
| 1. Multi-Hazard Risk Index | 0/3 | Not started | - |
| 2. TCFD Physical Risk Screener | 0/3 | Not started | - |
| 3. Parametric Trigger Design | 0/3 | Not started | - |
| 4. Decision-Ready Dashboard | 0/2 | Not started | - |
| 5. Polish and Publication | 0/2 | Not started | - |
