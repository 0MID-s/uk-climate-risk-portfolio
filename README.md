# UK Climate Risk Consulting Portfolio

Three applied climate risk projects covering physical risk
screening, climate stress testing, and parametric insurance design. Built in R with
Quarto for reproducible reports.

<p><img src="docs/images/cover.png" width="100%" alt="Six payouts in sixty years, three recorded floods. Drawing: one bar for each year with its highest 10-day river flow. Six bars pass the payout line, and three of them are marked as years with a recorded flood."></p>

**A parametric flood cover (project 3), triggered by river flow upstream of Langport, would
have paid in six of the last sixty years. In three of them, a flood was recorded at the site.**
The trigger was set on the same sixty years, so this shows how the design works on past data
and does not predict future payouts.

---

## Projects

The reports of [project 1](projects/project-1-physical-risk/report.html), [project 2](projects/project-2-stress-test/report.html) and [project 3](projects/project-3-parametric/report.html) are HTML files. GitHub shows them as code, so download them and open them in a browser.

<p>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/flood-line-dark.png">
  <img src="docs/images/flood-line.png" width="408" alt="Project 1: 2 of 50 synthetic sites are above the 1 in 75 flood line today, and 3 more are borderline. In the 2050s it is 10 of the 42 in England. Drawing: one dot for each site, those above the line in blue.">
</picture>
<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/capital-ratio-dark.png">
  <img src="docs/images/capital-ratio.png" width="408" alt="Project 2: the capital ratio of a synthetic bank falls from 14.2% to 11.0% in the worst case. Drawing: four bars, one before and one for each climate scenario.">
</picture>
</p>

### 1. Physical Risk & the Insurability Frontier
**`/projects/project-1-physical-risk`**

Screens 50 synthetic UK assets against published flood, heat and sea level data. Shows
which sites the flood maps put above a yearly chance of 1 in 75, how maps with and without
flood defences differ, and how the picture changes in England by the 2050s. The 1 in 75
line is a yardstick on a map, not an insurer's decision.

**Result:** 2 of the 50 sites are above the 1 in 75 line today, and 3 more are borderline. In
the 2050s it is 10 of the 42 sites in England; no such map exists for Scotland. Main limit:
the 2050s map shows one scenario only, based on RCP8.5, and each site is a single synthetic
point on it.

**Methods:** Point look-ups in flood maps, one threshold for today and the 2050s  
**Data:** Synthetic assets; Environment Agency and SEPA flood maps, Met Office UKCP18  
**Frameworks:** UK SRS S2 (share of assets exposed to physical risk)

---

### 2. Climate Stress Testing a Synthetic UK Loan Book
**`/projects/project-2-stress-test`**

Carries three illustrative climate scenarios through a synthetic loan book to one-year
credit losses and the CET1 ratio, under the conditions of 2030, 2040 and 2050. It shows a
method; the size of the losses is an assumption.

**Result:** In the worst case (Hot House World, 2050), one year of extra credit loss takes the
CET1 ratio of the synthetic bank from 14.2% to 11.0%. This is an assumption and no evidence about
real banks: the scenario values and sensitivities were set by hand, and the sensitivities were
first picked to give a fall of 3 to 5 points.

**Methods:** Scenario analysis, PD/LGD stress testing, transition risk modelling  
**Data:** Synthetic loan book; scenario values and sensitivities set by hand  
**Frameworks:** TCFD four-pillar layout; Bank of England CBES results for comparison

---

### 3. Parametric Cover for a Flood-Exposed UK Asset
**`/projects/project-3-parametric`**

Designs a river-flow trigger for one illustrative asset at Langport, using 60 years of
measured flows, and compares the trigger years with recorded floods at the site.

**Result:** The trigger was passed in 6 of the 60 years. A count near 6 is by design, because
the 1-in-10-year level was set on the same years. These 6 include all 3 years with a recorded
flood at the site. If every trigger year pays the full limit of £11.6m, the expected payout is
about £1.2m a year, before an insurer's costs and margin.
Main limit: three floods are very few, and the 10-day flow window was chosen on the same
record, which flatters the match.

**Methods:** Index design, trigger calibration, basis risk analysis  
**Data:** Environment Agency river flows, recorded flood outlines and peak flow allowances; asset value and damage threshold illustrative  
**Frameworks:** Parametric insurance principles

---

<details>
<summary><b>Stack and reproducibility</b></summary>

## Stack

- **Language:** R
- **Reporting:** Quarto HTML
- **Key packages:** `sf`, `terra`, `tidyverse`, `leaflet`, `ggplot2`, `renv`
- **Data:** Published flood, climate and river flow data; synthetic assets and loans (see below)

## Reproducibility

Each project has its own list of R packages, `renv.lock`. To rebuild a report, start R in the project's folder and install the packages:

```r
install.packages("renv")   # if it is missing
renv::restore()            # in projects 1 and 4, let renv activate the project
```

Then, in a terminal in the same folder:

```bash
quarto render report.qmd   # project 4: deck.qmd
```

</details>

---

## Data and credits

These projects show methods. Some inputs are published data, others are synthetic:

| Project | What is synthetic or simulated |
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

**Use of AI:** Claude, an AI model, helped with the code, the analysis and the texts.

The [MIT licence](LICENSE) covers the code in this repository. It does not cover data or publications by others.
