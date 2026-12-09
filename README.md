# Marketing Funnel & ROI Analytics (ClickHouse + Python + Yandex DataLens)

🌐 **Language:** **English** | [Русский](README_RU.md)

### Executive Summary

An end-to-end marketing analytics and DWH project that transforms **1.68M anonymized Yandex Metrica visits** into funnel and campaign data marts. The pipeline uses **ClickHouse SQL**, **Python (pandas, requests)**, and **Docker** to prepare data for an interactive **Yandex DataLens** dashboard.

* **Live Interactive Dashboard:** [Open in Yandex DataLens](https://datalens.yandex/o55h7muoccee7?_share_link=public)
* **Dataset Scale:** **1.68M** raw visits | **1,384,439** visits in the exported mart | **4,445** daily channel/source rows

---

### Key Analytical Findings

1. **Conversion by channel:** Organic Search has the highest observed visit-level macro-conversion rate (**15.12%**), followed by Paid Traffic (**11.06%**), Referral (**10.92%**), and Direct (**7.31%**). A conversion is a visit with at least one goal event.
2. **Paid traffic mix:** The exported mart contains **421,874** paid visits and **46,653** macro-conversions. `yandex_direct` contributes **370,930** paid visits at a **9.91%** conversion rate.
3. **Illustrative campaign economics (CAC & ROMI):** Across all paid traffic (**12.13M RUB** modeled spend), overall **ROMI reaches +92.29%** at an average **CAC of 260.02 RUB**. Specifically, the spend generator estimates `yandex_direct` at **287.08 RUB CAC** (**+74.16% ROMI**) and `r41` at **35.49 RUB CAC** (**+1,308.75% ROMI**, with **2,336** visits). These are model outputs from synthetic spend—not actual campaign performance or a basis for budget decisions.
---

### Architecture & Data Flow

```text
[Yandex Metrica TSV: 1.68M visits]
              │
              ▼
[RAW: visits_raw — CollapsingMergeTree(Sign)]
              │  Sign aggregation, bot filtering, channel/funnel logic
              ▼
[DDS: visits_dds — MergeTree] ◀── [Python-generated campaign spend]
              │
              ▼
[DM: mart_marketing_roi — CTR, CR, CPC, CAC, ROMI]
              │
              ├──▶ [CSV snapshot: data_marts/mart_marketing_roi.csv]
              └──▶ [Yandex DataLens dashboard]
```

### Dashboard Preview

![Marketing analytics dashboard](images/datalens_dashboard.png)

---

### Engineering & Analytical Highlights

1. **Layered DWH (`RAW → DDS → DM`):** Loads anonymized visit records into `CollapsingMergeTree`, resolves signed states, filters robots, normalizes traffic sources, and builds an analytics mart in `MergeTree`.
2. **Marketing metrics in SQL:** Calculates impressions, clicks, visits, unique users, bounce rate, micro/macro conversions, CTR, conversion rates, CPC, CAC, ROMI, and cumulative spend/revenue. Uses CTEs, conditional aggregation, nested goal data, joins, and window functions.
3. **Python ETL automation:** `etl/run_pipeline.py` runs SQL transformations, uses pandas and the ClickHouse HTTP API to load generated campaign metrics as `JSONEachRow`, and exports the final mart to CSV.
4. **ClickHouse engine benchmark:** `sql/04_engine_benchmarks.sql` compares `CollapsingMergeTree(Sign)` and `MergeTree` storage and query behavior. The benchmark refreshes its comparison table before inserting data, so it can be rerun without accumulating duplicate rows.

### Data Assumptions & Scope

The visit records are from ClickHouse's anonymized Yandex Metrica sample dataset. **Campaign impressions, clicks, and spend are deterministic synthetic data; they are not pulled from advertising accounts.** Revenue is modeled as a fixed **500 RUB per macro-conversion**. Therefore campaign CTR/CPC/CAC/ROMI and budget comparisons are illustrative; only traffic and conversion findings are observed in the source dataset. CAC is meaningful for paid sources only; zero spend on non-paid channels should not be interpreted as free acquisition.

This project currently focuses on ClickHouse. It does not implement a PostgreSQL CRM source, dbt models, or mobile attribution integrations.

---

### Repository Structure

```text
marketing-funnel-roi-clickhouse/
├── docker-compose.yaml                 # Local ClickHouse service
├── datasets/
│   └── visits_v1.tsv                   # Anonymized source dataset (downloaded)
├── scripts/
│   └── download_data.sh                # Downloads and extracts the source TSV
├── etl/
│   ├── load_ad_spend.py                # Generates and loads synthetic campaign metrics
│   └── run_pipeline.py                 # Runs ETL and exports the final mart
├── sql/
│   ├── 01_raw_visits.sql               # RAW table and source data load
│   ├── 02_dds_visits.sql               # Clean visits and funnel layer
│   ├── 03_dm_marketing_roi.sql         # Marketing ROI data mart
│   └── 04_engine_benchmarks.sql        # MergeTree engine benchmark
├── data_marts/
│   └── mart_marketing_roi.csv          # Exported dashboard data source
├── images/
│   └── datalens_dashboard.png          # Dashboard preview
├── requirements.txt
├── README.md
└── README_RU.md
```

---

### How to Run Locally

Prerequisites: Docker Desktop (or Docker Engine with Compose), Python 3.10+, and Bash with `curl` and `xz`. On Windows, run the download step in **Git Bash** or **WSL**.

From the repository root:

1. **Download and extract the source dataset:**
   ```bash
   bash scripts/download_data.sh
   ```
2. **Start ClickHouse and wait until it is ready:**
   ```bash
   docker compose up -d
   ```
3. **Install dependencies and run the complete pipeline:**
   ```bash
   python -m pip install -r requirements.txt
   python etl/run_pipeline.py
   ```

The pipeline creates the RAW, DDS, and DM tables, generates the sample campaign-spend table, and writes `data_marts/mart_marketing_roi.csv`. The source dataset is large; allow time and disk space for download and extraction.

To run the engine benchmark separately after loading RAW data:



Linux / macOS / Git Bash:
```bash
docker exec -i ch-marketing-analytics clickhouse-client --multiquery < sql/04_engine_benchmarks.sql
```
Windows PowerShell:
```powershell
Get-Content sql/04_engine_benchmarks.sql | docker exec -i ch-marketing-analytics clickhouse-client --multiquery
  ```
