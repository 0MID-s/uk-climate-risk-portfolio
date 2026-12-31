# Project 1: Physical Risk & the Insurability Frontier

UK Climate Risk Consulting Portfolio Suite

A screen of 50 synthetic UK assets worth £5bn against published flood, heat and sea
level data. The assets, their values and their positions are synthetic. The hazard data
come from the Environment Agency, SEPA and the Met Office.

**What the frontier is:** a site is at the insurability frontier when the published
flood map puts it in a band that lies wholly above a yearly flood chance of 1 in 75
(1.3%). This is a line on a map, not an insurer's decision.

**Result:**

- Today 2 of the 50 sites (£162m, 3.2% of value) are at the frontier and 3 more (£280m)
  are borderline.
- 20 of the 42 English sites are in Flood Zone 3, which leaves flood defences out. With
  defences counted, 16 of these 20 have a yearly chance below 1 in 100.
- In the Environment Agency's Climate Change 1 scenario for the 2050s, which is based on
  RCP8.5, 10 of the 42 English sites (£644m) are at the frontier. No such map exists for
  RCP4.5 or for Scotland.
- 19 English and all 8 Scottish sites lie outside the mapped river and sea flood areas.

Read `report.html` for the method, the limits and the sources.

## Files

| File | Purpose |
|---|---|
| `fetch_hazards.R` | Looks up the published data and writes `data/*.csv` (needs the network) |
| `data_prep.R` | Applies the 1 in 75 rule and writes `data/portfolio_scored.rds` |
| `report.qmd` | Report source |
| `tests/run_tests.R` | Checks of the assets, the data, the rule and the page, which loads nothing from other servers |
| `data/sources.csv` | Publisher, version, link, licence and credit of each dataset |

## Rebuild

```sh
Rscript data_prep.R
Rscript tests/run_tests.R
quarto render report.qmd
```
