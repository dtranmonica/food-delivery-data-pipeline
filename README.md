# Food Delivery Data Engineering Pipeline

An end-to-end, containerized data engineering pipeline simulating a food delivery platform. Built with **PostgreSQL**, **Python**, **dbt**, **Docker**, and **GitHub Actions**, this project demonstrates how raw transactional (OLTP) records are incrementally ingested, transformed into an analytics-ready Star Schema, and validated through automated data quality testing.

> **Project Disclaimer:** This repository was built for portfolio and learning purposes following a structured, guided workflow. All customer, restaurant, order, and payment records are generated (using Faker) to simulate real-world operational scenarios and edge cases.

---

## Architecture & Data Flow

The pipeline follows a layered warehouse design separating transactional ingestion, incremental state tracking, and analytical transformations:

```text
+----------------------------------------------------------------------------+
|  1. OLTP Source Layer (PostgreSQL - schema: `public`)                      |
|       users | restaurants | orders | order_items | payments                |
|       - Generate data via Python (`Faker`)                                 |
|       - Automated `updated_at` audit triggers for change tracking          |
+----------------------------------------------------------------------------+
                                |
                                V   Python Incremental ETL (`main.py`)
                                    Watermark & Metadata Tracking (`dw.etl_metadata`)
+----------------------------------------------------------------------------+
|  2. Data Warehouse & Transformation Layer (dbt Core)                       |
|                                                                            |
|  [Staging Layer - Views (`analytics`)]                                     |
|   ├── 01_stg_users        (standardization & signup cohort derivation)     |
|   ├── 02_stg_restaurants  (text trimming & attribute normalization)        |
|   ├── 03_stg_orders       (null handling & timestamp anomaly cleanup)      |
|   └── 04_stg_payments     (deduplication & successful payment filter)      |
|                                   |                                        |
|                                   v                                        |
|  [Marts Layer - Star Schema Tables (`analytics`)]                          |
|   ├── dim_users           (customer dimension)                             |
|   ├── dim_restaurants     (partner restaurant dimension)                   |
|   └── fact_orders         (net revenue, commission, delivery metrics)      |
+-----------------------------------+----------------------------------------+
                                    |
                                    v  Automated Quality & CI/CD
+-----------------------------------+---------------------------------------+
|  3. Data Governance & Orchestration                                       |
|     - dbt Source Freshness (`updated_at` SLA monitoring)                  |
|     - 11 automated dbt tests (`unique`, `not_null`, `relationships`)      |
|     - Docker Compose multi-container orchestration & GitHub Actions       |
+---------------------------------------------------------------------------

### Reports and Additional Diagrams
* [dbt Data Lineage Graph](reports/dbt_data_lineage.png)
* [System Architecture] (reports/architect_diagram.png)
* [Star Schema ERD] (reports/star_schema_erd.png)
* [Exploratory & Business Analytics Charts](reports/figures/)

