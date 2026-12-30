# Project 3: Parametric Cover for a Flood-Exposed UK Asset
UK Climate Risk Consulting Portfolio Suite

A parametric flood cover for one illustrative asset, Langport Water Treatment Works on the Somerset Levels. The river flows are measured (Environment Agency, Open Government Licence v3.0). The asset, its value and its losses are illustrative.

- `report.html`: the report
- `prepare_flows.R`: builds `data/parrett_annual_max.csv` from the Environment Agency Hydrology API
- `parametric_engine.R`: fits the trigger, runs the simulation and writes `data/parametric.rds`
