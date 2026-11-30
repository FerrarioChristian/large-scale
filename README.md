# E-Commerce Data Warehouse (ELT & Kimball Star Schema)

End-to-end **ELT pipeline** and **Data Warehouse** built with **DuckDB** and **dbt (data build tool)** to unify and analyze multi-channel secondary-market video game sales, purchases, and inventory catalogs.

## Documentation & Report
- **[Read Full Project Report (PDF)](https://ferrariochristian.github.io/large-scale/report.pdf)**

## Architecture
1. **Sources:** Vinted (nested JSON), eBay (CSV), live PostgreSQL (`postgres_scanner`), and CeX price benchmarks (CSV).
2. **Layer 1 — Staging (`dbt`):** JSON unnesting, type casting, regex cleaning, and schema standardization.
3. **Layer 2 — ODS (3NF):** Normalized Operational Data Store with deterministic MD5 surrogate hash keys and incremental materializations.
4. **Layer 3 — Data Warehouse (Star Schema):** `fact_sales`, `fact_purchases`, and conformed dimensions (SCD Type 2) with proportional cost allocation for multi-item orders.
5. **Business Intelligence:** Tableau executive dashboards for monthly P&L, revenue trends, inventory turnover, and arbitrage benchmarking.

## Tech Stack
- **Engine & Modeling:** DuckDB, dbt, SQL
- **Sources:** PostgreSQL, JSON, CSV
- **BI & Visualization:** Tableau
