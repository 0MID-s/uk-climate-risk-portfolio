# Requirements: Climate Risk Analytics Portfolio

**Defined:** 2026-03-02
**Core Value:** Visible, reproducible technical outputs that translate HEV and resilience expertise into finance-credible, decision-ready artefacts for Big 4 climate risk consulting, insurance, and asset management audiences

## v1 Requirements

### Phase 0 — Shared Infrastructure

- [x] **INFRA-01**: Monorepo directory structure established with standard R project conventions (.Rproj, here, renv)
- [x] **INFRA-02**: `renv` lockfile initialised for reproducible package management across all projects
- [x] **INFRA-03**: Shared R utility functions built (data_loader, spatial_utils, hazard_utils, viz_utils, validation)
- [x] **INFRA-04**: Data download scripts created and documented for ERA5, CHIRPS, JRC flood maps, and GADM boundaries
- [x] **INFRA-05**: Project Quarto template created with mandatory sections (executive summary, methodology, limitations, uncertainty, glossary, data provenance)

### Phase 1 — Asset Physical Risk Scorer

- [x] **P1-01**: Three hazard layers (flood, heat stress, wind) loaded from open public sources and extracted at each asset location (point-in-polygon / point-in-raster join)
- [x] **P1-02**: Hazard metrics normalised to a common 0–1 scale with documented, defensible methodology
- [x] **P1-03**: Composite risk score per asset built with transparent, adjustable weighting scheme
- [x] **P1-04**: Exposure layer defined by asset financial value and sector classification (not population density)
- [x] **P1-05**: Vulnerability defined by sector-specific fragility curves to complete the explicit HEV decomposition per asset
- [x] **P1-06**: Interactive Leaflet map shows portfolio assets coloured by composite risk tier; static ggplot2 bar/lollipop chart ranks assets by risk score
- [x] **P1-07**: Sensitivity analysis on index weights produced (tornado diagram) at portfolio and individual asset level
- [x] **P1-08**: Quarto methodology report generated with damage function rationale, normalisation approach, assumptions, uncertainty bounds, and limitations section
- [x] **P1-09**: Expected Annual Loss (EAL) estimated per asset in £/$ using a linear damage function applied to hazard probability × asset value × vulnerability coefficient

### Phase 2 — TCFD Climate Risk Screener

- [x] **P2-01**: Phase 1 portfolio and hazard scoring logic reused directly — no duplication of asset data or hazard extraction
- [x] **P2-02**: SSP2-4.5 and SSP5-8.5 climate projections applied at 2030, 2050, and 2080 time horizons to produce forward-looking physical risk scores
- [x] **P2-03**: Asset-level physical risk scores calculated per hazard type and scenario, extending P1 baseline scores
- [x] **P2-04**: Assets categorised into risk tiers (low / medium / high / critical) with documented, defensible thresholds
- [x] **P2-05**: Portfolio physical risk heatmap produced (hazard × scenario matrix)
- [x] **P2-06**: Transition risk module: two carbon price pathways (Net Zero 2050, Current Policies) applied to flag high-transition-risk sectors with estimated regulatory cost range per asset
- [x] **P2-07**: Transition risk summary chart produced (sector exposure by pathway — bar or waterfall chart)
- [x] **P2-08**: Combined physical + transition risk score produced per asset (weighted composite, methodology documented)
- [x] **P2-09**: TCFD-structured report generated covering Strategy, Risk Management, and Metrics & Targets across both physical and transition risk pillars

### Phase 3 — Parametric Insurance Trigger Design & Backtesting

- [x] **P3-01**: 20+ years of historical daily rainfall data loaded from open sources (CHIRPS and/or NOAA GHCN)
- [x] **P3-02**: Parametric trigger specification defined with clear index, threshold, and payout structure documentation
- [x] **P3-03**: Trigger backtested against full historical record with contingency table (hits, misses, false alarms, correct nulls)
- [x] **P3-04**: Basis risk quantified as the central analytical output (Type I error rate, Type II error rate, basis risk ratio)
- [x] **P3-05**: Binary vs linear payout structures compared with performance metrics
- [x] **P3-06**: Trigger performance validated against named historical flood events
- [x] **P3-07**: Monte Carlo simulation (10,000+ iterations) of annual payout distribution producing loss exceedance curve and pricing indication
- [x] **P3-08**: Trigger performance and basis risk analysis report produced in Quarto

### Phase 4 — Decision-Ready Risk Dashboard

- [ ] **P4-01**: Interactive hazard map with synthetic asset portfolio overlay (Leaflet)
- [ ] **P4-02**: Filtering controls by hazard type, SSP scenario, time horizon, and risk tier
- [ ] **P4-03**: Portfolio-level summary metrics panel (aggregate risk exposure by scenario)
- [ ] **P4-04**: Asset-level drill-down view with individual risk profile
- [ ] **P4-05**: Parametric trigger performance and payout distribution results integrated
- [ ] **P4-06**: Dashboard deployable locally with documented run instructions (shinyapps.io deployment optional)
- [ ] **P4-07**: Outputs from P1, P2, and P3 integrated as a coherent analytical whole

### Phase 5 — Polish & Publication

- [ ] **PUB-01**: Consistent colour palettes and risk classifications applied across all projects
- [ ] **PUB-02**: Professional README written for each project with methodology summary and cited data sources
- [ ] **PUB-03**: Shared glossary of acronyms, frameworks, and domain concepts (IPCC AR6, TCFD, SSP, HEV, basis risk, AEP, etc.)
- [ ] **PUB-04**: Portfolio reproducibility verified from a clean clone (renv::restore() test)
- [ ] **PUB-05**: GitHub publication executed (with explicit user approval before any push)

## v2 Requirements

### Advanced Analytics

- **ADV-01**: Compound/correlated hazard interaction modelling (P1 extension)
- **ADV-02**: Financial impact estimation via damage functions (P2 extension)
- **ADV-03**: Multi-peril compound parametric trigger (P3 extension)
- **ADV-04**: Spatial basis risk analysis with geographic payout mapping (P3 extension)
- **ADV-05**: Portfolio concentration and aggregation risk analysis (P2/P4 extension)

### Infrastructure

- **ADV-06**: Automated CI/CD pipeline for reproducibility testing
- **ADV-07**: GitHub Pages portfolio site with project narrative

## Out of Scope

| Feature | Reason |
|---------|--------|
| Proprietary or paywalled data | Reproducibility is a professional signal — any reviewer must be able to rerun the analysis |
| Production deployment / enterprise systems | These are portfolio artefacts, not production tools |
| Mobile apps | Desktop/browser analytical outputs only |
| Automated GitHub push without approval | User approves each project before any repository upload |
| Power BI for dashboard | Breaks the reproducibility chain; R Shiny keeps entire portfolio in one verifiable environment |

## Traceability

Which phases cover which requirements. Updated during roadmap creation.

| Requirement | Phase | Status |
|-------------|-------|--------|
| INFRA-01 | Phase 0 | Complete |
| INFRA-02 | Phase 0 | Complete |
| INFRA-03 | Phase 0 | Complete |
| INFRA-04 | Phase 0 | Complete |
| INFRA-05 | Phase 0 | Complete |
| P1-01 | Phase 1 | Complete |
| P1-02 | Phase 1 | Complete |
| P1-03 | Phase 1 | Complete |
| P1-04 | Phase 1 | Complete |
| P1-05 | Phase 1 | Complete |
| P1-06 | Phase 1 | Complete |
| P1-07 | Phase 1 | Complete |
| P1-08 | Phase 1 | Complete |
| P1-09 | Phase 1 | Complete |
| P2-01 | Phase 2 | Pending |
| P2-02 | Phase 2 | Pending |
| P2-03 | Phase 2 | Pending |
| P2-04 | Phase 2 | Pending |
| P2-05 | Phase 2 | Complete |
| P2-06 | Phase 2 | Complete |
| P2-07 | Phase 2 | Complete |
| P2-08 | Phase 2 | Complete |
| P2-09 | Phase 2 | Complete |
| P3-01 | Phase 3 | Complete |
| P3-02 | Phase 3 | Complete |
| P3-03 | Phase 3 | Complete |
| P3-04 | Phase 3 | Complete |
| P3-05 | Phase 3 | Complete |
| P3-06 | Phase 3 | Complete |
| P3-07 | Phase 3 | Complete |
| P3-08 | Phase 3 | Complete |
| P4-01 | Phase 4 | Pending |
| P4-02 | Phase 4 | Pending |
| P4-03 | Phase 4 | Pending |
| P4-04 | Phase 4 | Pending |
| P4-05 | Phase 4 | Pending |
| P4-06 | Phase 4 | Pending |
| P4-07 | Phase 4 | Pending |
| PUB-01 | Phase 5 | Pending |
| PUB-02 | Phase 5 | Pending |
| PUB-03 | Phase 5 | Pending |
| PUB-04 | Phase 5 | Pending |
| PUB-05 | Phase 5 | Pending |

**Coverage:**
- v1 requirements: 42 total (P1-09 and P2-06 through P2-09 added 2026-03-03)
- Mapped to phases: 42
- Unmapped: 0 ✓

---
*Requirements defined: 2026-03-02*
*Last updated: 2026-03-02 after initial definition*
