# UK Climate Risk Consulting Portfolio

Three applied climate risk projects demonstrating technical depth across physical risk
modelling, regulatory stress testing, and parametric insurance design. Built in R with
Quarto for reproducible, publication-quality outputs.

Targeted at roles in second-line climate risk analysis and climate risk consulting at
Lloyd's/specialty insurers, reinsurers, and asset managers with climate mandates.

---

## Projects

### 1. Physical Risk & the Insurability Frontier
**`/projects/project-1-physical-risk`**

Spatial exposure analysis of a synthetic UK asset portfolio against flood, heat, and
coastal hazards. Estimates expected annual losses (EAL) and maps the protection gap —
assets where physical risk exceeds what the insurance market can absorb.

**Methods:** HEV scoring, EAL estimation, protection gap modelling  
**Data:** Environment Agency, UKCP18, ONS  
**Frameworks:** IPCC AR6, ISO 31000

---

### 2. Climate Stress Testing a Synthetic UK Loan Book
**`/projects/project-2-stress-test`**

Replicates the Bank of England CBES methodology to stress test a synthetic commercial
loan book under NGFS climate scenarios. Quantifies transition and physical risk impacts
on credit quality across a 30-year horizon.

**Methods:** Scenario analysis, PD/LGD stress testing, transition risk modelling  
**Data:** NGFS, BoE CBES, UKCP18  
**Frameworks:** TCFD, NGFS, BoE CBES

---

### 3. Parametric Solutions for Uninsurable UK Assets
**`/projects/project-3-parametric`**

Designs a parametric rainfall trigger product for assets identified as uninsurable in
Project 1. Includes trigger calibration, historical backtesting, and basis risk
quantification.

**Methods:** Index design, trigger calibration, basis risk analysis  
**Data:** Met Office, UKCP18  
**Frameworks:** Parametric insurance principles, ILS market conventions

---

## Stack

- **Language:** R
- **Reporting:** Quarto HTML
- **Key packages:** `sf`, `terra`, `tidyverse`, `leaflet`, `ggplot2`, `renv`
- **Data:** Open public sources only (EA, UKCP18, NGFS, BoE, ONS, Met Office)

## Reproducibility

Each project uses `renv` for package lockfiles. To reproduce any report:

```r
renv::restore()
quarto::quarto_render("report.qmd")
```

---

*Built as a technical portfolio for climate risk analyst roles. All data sources are open and publicly available.*
