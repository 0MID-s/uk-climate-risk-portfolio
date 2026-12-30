# UK Climate Risk Consulting Portfolio

Three applied climate risk projects covering physical risk
screening, climate stress testing, and parametric insurance design. Built in R with
Quarto for reproducible, publication-quality outputs.

The analysis is framed for second-line climate risk and consulting use cases at
Lloyd's/specialty insurers, reinsurers, and asset managers with climate mandates.

---

## Projects

### 1. Physical Risk & the Insurability Frontier
**`/projects/project-1-physical-risk`**

Screens 50 synthetic UK assets against published flood, heat and sea level data. Shows
which sites the flood maps put above a yearly chance of 1 in 75, how much of that depends
on flood defences, and how it changes in England by the 2050s. The 1 in 75 line is a
yardstick on a map, not an insurer's decision.

**Methods:** Point look-ups in flood maps, one threshold for today and the 2050s  
**Data:** Synthetic assets; Environment Agency and SEPA flood maps, Met Office UKCP18  
**Frameworks:** UK SRS S2 (share of assets exposed to physical risk)

---

### 2. Climate Stress Testing a Synthetic UK Loan Book
**`/projects/project-2-stress-test`**

Carries three illustrative climate scenarios through a synthetic loan book to one-year
credit losses and the CET1 ratio, under the conditions of 2030, 2040 and 2050. It shows a
method; the size of the losses is an assumption.

**Methods:** Scenario analysis, PD/LGD stress testing, transition risk modelling  
**Data:** Made-up loan book; scenario values and sensitivities set by hand  
**Frameworks:** TCFD four-pillar layout; Bank of England CBES results for comparison

---

### 3. Parametric Cover for a Flood-Exposed UK Asset
**`/projects/project-3-parametric`**

Designs a river-flow trigger for one illustrative asset at Langport, using 60 years of
measured flows, and compares the trigger years with recorded floods at the site.

**Methods:** Index design, trigger calibration, basis risk analysis  
**Data:** Environment Agency river flows, recorded flood outlines and peak flow allowances; asset value and damage threshold illustrative  
**Frameworks:** Parametric insurance principles

---

## Stack

- **Language:** R
- **Reporting:** Quarto HTML
- **Key packages:** `sf`, `terra`, `tidyverse`, `leaflet`, `ggplot2`, `renv`
- **Data:** Published flood, climate and river flow data; synthetic assets and loans (see below)

## Reproducibility

Each project uses `renv` for package lockfiles. To reproduce any report:

```r
renv::restore()
quarto::quarto_render("report.qmd")
```

---

## Data and credits

These projects show methods. Some inputs are published data, others are made up:

| Project | What is made up or simulated |
|---|---|
| 1 | The 50 assets, their values and their positions. The flood, heat and sea level data are published; `projects/project-1-physical-risk/data/sources.csv` lists them |
| 2 | The bank, its 70 loans, the scenario values and the sensitivities, which were first picked to reach a 3 to 5 point fall in capital |
| 3 | The asset, its value and the damage threshold. The river flows are measurements by the Environment Agency |

Contains public sector information licensed under the [Open Government Licence v3.0](https://www.nationalarchives.gov.uk/doc/open-government-licence/version/3/):

- Flood Map for Planning, Risk of Flooding from Rivers and Sea, river flows, recorded flood outlines and peak river flow allowances: © Environment Agency copyright and/or database right 2025. All rights reserved.
- Flood maps for Scotland: ©SEPA 2025; this SEPA product is licensed under the Open Government Licence version 3.0.
- Council boundaries, land outline and water areas: Source: Office for National Statistics licensed under the Open Government Licence v.3.0. Contains OS data © Crown copyright and database right 2025 and 2026.
- UK Climate Projections 2018 (UKCP18): Met Office, Crown copyright.

Other sources are cited in each report. Not all of them are openly licensed.

The [MIT licence](LICENSE) covers the code in this repository. It does not cover data or publications by others.
