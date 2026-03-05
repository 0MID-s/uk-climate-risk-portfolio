# Roadmap: Climate Risk Analytics Portfolio

## Overview

Six phases delivering a four-project climate risk analytics portfolio from shared infrastructure through to GitHub publication. Phase 0 builds the monorepo skeleton and shared R utilities. Phases 1-3 each deliver one complete, self-contained analytical project (asset-level physical risk scoring, TCFD physical + transition risk screener, parametric trigger), following the dependency chain where each project's outputs feed the next. Phase 4 synthesises everything into an interactive Shiny dashboard. Phase 5 polishes cross-project consistency and publishes the portfolio. The ordering is driven by component reuse: P1 builds hazard functions and portfolio exposure logic reused by P2, P2 builds portfolio profiling and transition risk logic reused by P4, P3 produces backtest outputs consumed by P4.

## Phases

**Phase Numbering:**
- Integer phases (0, 1, 2, 3, 4, 5): Planned milestone work
- Decimal phases (2.1, 2.2): Urgent insertions (marked with INSERTED)

Decimal phases appear between their surrounding integers in numeric order.

- [x] **Phase 0: Shared Infrastructure** - Monorepo structure, renv, shared R utilities, data download scripts, and Quarto template (completed 2026-03-03)
- [x] **Phase 1: Asset Physical Risk Scorer** - Flood, heat, and wind hazard scoring applied directly to a synthetic financial portfolio with HEV decomposition and expected annual loss estimates (completed 2026-03-03)
- [x] **Phase 2: TCFD Climate Risk Screener** - Scenario-based physical AND transition risk screening for a synthetic asset portfolio (completed 2026-03-04)
- [x] **Phase 3: Parametric Trigger Design** - Historical rainfall trigger backtesting with basis risk as central output (completed 2026-03-05)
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

### Phase 1: Asset Physical Risk Scorer
**Goal**: A financial-portfolio physical risk tool scores a synthetic asset portfolio against flood, heat, and wind hazards with explicit HEV decomposition and a simplified expected annual loss (EAL) estimate per asset — the unit of analysis is the asset, not the geographic grid
**Depends on**: Phase 0
**Requirements**: P1-01, P1-02, P1-03, P1-04, P1-05, P1-06, P1-07, P1-08, P1-09
**Success Criteria** (what must be TRUE):
  1. A synthetic portfolio of 25–35 assets (mixed sectors, realistic geocoding) loads and plots on an interactive map with assets coloured by composite risk tier
  2. Three hazard layers (flood, heat, wind) are extracted at each asset location — the asset is the unit of analysis, not a geographic grid cell
  3. Risk scores decompose explicitly into hazard, exposure (asset value / sector), and vulnerability (sector fragility curve) components
  4. Adjusting index weights produces visibly different per-asset scores, demonstrated by a tornado sensitivity diagram
  5. Each asset has a simplified Expected Annual Loss (EAL) estimate in USD using a linear damage function — not just a dimensionless score
  6. The Quarto methodology report renders with assumptions, normalisation approach, damage function rationale, and a limitations section
**Plans**: 3 plans

Plans:
- [x] 01-01-PLAN.md — Project scaffold, renv package installation, 30-asset synthetic portfolio, and three-hazard data pipeline (FEMA NFHL flood, ERA5 heat, ERA5/NOAA wind)
- [x] 01-02-PLAN.md — HEV scoring engine (normalisation, exposure + vulnerability coefficients, composite score, risk tiers), EAL ranges, and tornado sensitivity analysis data
- [ ] 01-03-PLAN.md — Five visualisations (Leaflet map, lollipop chart, HEV stacked bar, tornado diagram, EAL table) and Quarto HTML report render

### Phase 2: TCFD Climate Risk Screener
**Goal**: A TCFD-aligned climate risk screening covers both physical risk (SSP scenarios, multiple time horizons) and a lean transition risk module (carbon price scenarios, sector-level stranded asset flags) — the report is structured around TCFD pillars and is credible to a Big 4 financial services audience
**Depends on**: Phase 1
**Requirements**: P2-01, P2-02, P2-03, P2-04, P2-05, P2-06, P2-07, P2-08, P2-09
**Success Criteria** (what must be TRUE):
  1. The Phase 1 portfolio is reused and extended — no rebuilding of asset data or hazard logic
  2. Switching between SSP2-4.5 and SSP5-8.5 scenarios at 2030, 2050, and 2080 produces meaningfully different asset-level physical risk scores
  3. Every asset is categorised into a risk tier (low/medium/high/critical) with documented, defensible thresholds
  4. The portfolio physical risk heatmap (hazard × scenario matrix) renders and communicates aggregate exposure at a glance
  5. A transition risk module applies two carbon price pathways (Net Zero 2050 and Current Policies) to flag high-transition-risk sectors with an estimated regulatory cost range per asset
  6. The TCFD-structured report covers Strategy, Risk Management, and Metrics & Targets across both physical and transition risk — scenario-relative language throughout, no false precision
**Plans**: 3 plans

Plans:
- [x] 02-01-PLAN.md — Project scaffold and SSP scenario physical risk engine (30 assets x 6 scenario-horizon combos, portfolio_p2_physical.rds)
- [ ] 02-02-PLAN.md — Transition risk module and combined composite score (carbon pathways, stranded flags, portfolio_p2_combined.rds)
- [ ] 02-03-PLAN.md — Visualisations, TCFD-structured Quarto report, and human-verify checkpoint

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
**Plans**: 3 plans

Plans:
- [ ] 03-01-PLAN.md — CHIRPS daily rainfall download (Houston, 1981-2023) and parametric trigger specification (30-day index, 85th pct threshold, binary/linear payout structures)
- [ ] 03-02-PLAN.md — Full historical backtest: contingency table, basis risk ratio (headline), Type I/II errors, binary vs linear payout comparison, named event validation (Harvey 2017, Allison 2001)
- [ ] 03-03-PLAN.md — Monte Carlo (10,000 iterations), AEP curve, pricing indication, all visualisations, Quarto HTML report, and human-verify checkpoint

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
| 0. Shared Infrastructure | 4/4 | Complete   | 2026-03-03 |
| 1. Asset Physical Risk Scorer | 3/3 | Complete   | 2026-03-03 |
| 2. TCFD Climate Risk Screener | 3/3 | Complete   | 2026-03-04 |
| 3. Parametric Trigger Design | 3/3 | Complete   | 2026-03-05 |
| 4. Decision-Ready Dashboard | 0/2 | Not started | - |
| 5. Polish and Publication | 0/2 | Not started | - |
