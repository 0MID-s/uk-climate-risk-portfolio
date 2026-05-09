# GHG Inventory Dashboard

A Streamlit application simulating a Scope 1/2/3 greenhouse gas (GHG) emissions inventory for a mid-size organisation, with an interactive KPI dashboard and smart meter energy data processing. Demonstrates end-to-end competency in data ingestion, CO2e conversion methodology, and visual performance indicators.

---

## Skills Demonstrated

- **Scope 1/2/3 GHG inventory** — synthetic monthly emissions data covers fleet vehicles (Scope 1), grid electricity (Scope 2), business travel and supply chain (Scope 3), with BEIS 2024 emission factors applied throughout
- **Smart meter data processing (kWh to tCO2e)** — daily kWh readings from three office meters are ingested, aggregated, and converted to tCO2e using UK grid average emission factors
- **Interactive KPI dashboard (Streamlit + Plotly)** — scope breakdown donut, area-fill trend charts, and YoY delta cards built with Plotly and rendered in a multi-tab Streamlit layout
- **Clean module architecture (src/ separation)** — data loading, transformation, charting, and styling are separated into distinct modules under `src/`, keeping `app.py` thin

---

## Stack

| Component | Technology |
|-----------|------------|
| Language | Python 3.11 |
| Web framework | Streamlit |
| Visualisation | Plotly |
| Data processing | pandas |
| Secrets management | python-dotenv |

---

## Local Run Instructions

1. Clone the repository and navigate to the project root:
   ```bash
   git clone <repo-url>
   cd ghg-inventory-dashboard
   ```
2. Install dependencies:
   ```bash
   pip install -r requirements.txt
   ```
3. Launch:
   ```bash
   streamlit run app.py
   ```

---

## Data

All datasets are synthetic — no real organisational or personal data. The emissions and smart meter CSV files under `data/` were generated with realistic statistical distributions and BEIS 2024 GHG conversion factors to produce credible Scope 1/2/3 figures for demonstration purposes.
