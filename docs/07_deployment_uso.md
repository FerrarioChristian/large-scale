# 7. Deployment e Utilizzo del Data Warehouse

## 7.1 Setup Iniziale

### 7.1.1 Requisiti di Sistema

| Componente | Versione Minima | Raccomandato |
|------------|----------------|--------------|
| **Python** | 3.8+ | 3.11+ |
| **DuckDB** | 0.9.0+ | Latest (1.0+) |
| **dbt-duckdb** | 1.5.0+ | Latest |
| **PostgreSQL** (sorgente) | 12+ | 14+ |
| **Spazio Disco** | 500 MB | 2 GB (con storico 5 anni) |
| **RAM** | 2 GB | 4 GB+ |

### 7.1.2 Installazione Dipendenze

**Step 1: Clonare il repository**
```bash
cd /Users/ferra/Developing/ids-group
git clone <repository-url> warehouse
cd warehouse/dw_videogiochi
```

**Step 2: Creare ambiente virtuale Python**
```bash
python3 -m venv venv
source venv/bin/activate  # macOS/Linux
# oppure
venv\Scripts\activate  # Windows
```

**Step 3: Installare dipendenze**
```bash
pip install -r requirements.txt
```

**Contenuto `requirements.txt`**:
```
dbt-duckdb>=1.8.0
duckdb>=1.0.0
pandas>=2.0.0
```

### 7.1.3 Configurazione Database PostgreSQL

**Verificare connessione PostgreSQL**:
```bash
psql -h localhost -U postgres -d gestionale -c "SELECT COUNT(*) FROM \"Platform\";"
```

**Output atteso**:
```
 count
-------
     4
(1 row)
```

Se la connessione fallisce, verificare:
- PostgreSQL è in esecuzione: `brew services list | grep postgresql` (macOS)
- Credenziali corrette in `profiles.yml`
- Database `gestionale` esiste

---

## 7.2 Processo di Build Completo

### 7.2.1 Workflow di Costruzione DW

```
┌────────────────────────────────────────────────────────────────────┐
│                 WORKFLOW COMPLETO DI BUILD                         │
└────────────────────────────────────────────────────────────────────┘

 1. EXPORT DATI DA POSTGRESQL
    ↓
    cd ../scripts
    ./export_ebay.sh
    ./export_manual.sh
    ↓
    Output: sources/ebay/*.csv, sources/manual/*.csv

 2. DBT SEED (Carica Dati Statici)
    ↓
    cd ../dw_videogiochi
    dbt seed
    ↓
    Output: main_seeds.country_codes

 3. DBT RUN STAGING (Layer 1)
    ↓
    dbt run --select staging.*
    ↓
    Output: main_staging.stg_* (24 views)

 4. DBT RUN ODS (Layer 2)
    ↓
    dbt run --select ods.*
    ↓
    Output: main_ods.* (11 tables in 3NF)

 5. DBT RUN DWH (Layer 3)
    ↓
    dbt run --select dwh.*
    ↓
    Output: main_dwh.* (5 dimensions + 2 facts)

 6. DBT TEST (Validazione)
    ↓
    dbt test
    ↓
    Output: Report test superati/falliti

 7. DBT DOCS (Documentazione)
    ↓
    dbt docs generate
    dbt docs serve
    ↓
    Output: Sito documentazione http://localhost:8080
```

### 7.2.2 Comandi Passo-Passo

**Step 1: Export dati da PostgreSQL**
```bash
cd /Users/ferra/Developing/ids-group/warehouse/scripts

# Export eBay
./export_ebay.sh

# Verifica output
ls -lh ../sources/ebay/
# Atteso: sales.csv, sale_items.csv, purchases.csv, purchase_items.csv, shipping.csv

# Export Manual/Direct
./export_manual.sh

# Verifica output
ls -lh ../sources/manual/
```

**Step 2: Carica seeds**
```bash
cd ../dw_videogiochi
dbt seed
```

**Output atteso**:
```
Running with dbt=1.8.0
Found 1 seed file
Concurrency: 4 threads

01:23:45  1 of 1 START seed file main_seeds.country_codes ..................... [RUN]
01:23:45  1 of 1 OK loaded seed file main_seeds.country_codes ................ [INSERT 50 in 0.12s]

Completed successfully
Done. PASS=1 WARN=0 ERROR=0 SKIP=0 TOTAL=1
```

**Step 3: Esegui tutti i modelli**
```bash
dbt run
```

**Output atteso** (estratto):
```
Running with dbt=1.8.0
Found 35 models, 20 tests, 1 seed file

01:25:10  Concurrency: 4 threads

01:25:11  1 of 35 START sql view model main_staging.stg_vinted_sales ........ [RUN]
01:25:11  1 of 35 OK created sql view model main_staging.stg_vinted_sales ... [SUCCESS in 0.18s]

...

01:25:45  34 of 35 START sql table model main_dwh.fact_sales ................ [RUN]
01:25:46  34 of 35 OK created sql table model main_dwh.fact_sales ........... [SUCCESS 12450 in 2.3s]
01:25:46  35 of 35 START sql table model main_dwh.fact_purchases ............ [RUN]
01:25:48  35 of 35 OK created sql table model main_dwh.fact_purchases ....... [SUCCESS 9870 in 1.8s]

Completed successfully
Done. PASS=35 WARN=0 ERROR=0 SKIP=0 TOTAL=35
```

**Step 4: Esegui i test**
```bash
dbt test
```

**Output atteso**:
```
Running with dbt=1.8.0
Found 20 tests

01:26:00  1 of 20 START test not_null_fact_sales_date_sk .................... [RUN]
01:26:00  1 of 20 PASS not_null_fact_sales_date_sk .......................... [PASS in 0.05s]

...

Completed successfully
Done. PASS=20 WARN=0 ERROR=0 SKIP=0 TOTAL=20
```

---

## 7.3 Verifica del Deployment

### 7.3.1 Checklist Post-Build

| # | Verifica | Comando | Risultato Atteso |
|---|----------|---------|------------------|
| 1 | Seeds caricati | `SELECT COUNT(*) FROM main_seeds.country_codes;` | ~50 righe |
| 2 | Staging views create | `SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'main_staging';` | 24 views |
| 3 | ODS tables create | `SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'main_ods';` | 11 tables |
| 4 | DWH tables create | `SELECT COUNT(*) FROM information_schema.tables WHERE table_schema = 'main_dwh';` | 7 tables |
| 5 | Fact sales popolato | `SELECT COUNT(*) FROM main_dwh.fact_sales;` | > 0 righe |
| 6 | Fact purchases popolato | `SELECT COUNT(*) FROM main_dwh.fact_purchases;` | > 0 righe |
| 7 | Dimensioni popolate | `SELECT COUNT(*) FROM main_dwh.dim_prodotto;` | > 0 righe |

### 7.3.2 Script di Verifica Automatico

**File: `scripts/verify_deployment.sh`**
```bash
#!/bin/bash

echo "===== VERIFICA DEPLOYMENT DATA WAREHOUSE ====="

# Connetti a DuckDB
duckdb warehouse.duckdb <<SQL

-- Conta righe per schema
.mode markdown
.headers on

SELECT 'Staging Views' AS layer, COUNT(*) AS count
FROM information_schema.tables
WHERE table_schema = 'main_staging'
UNION ALL
SELECT 'ODS Tables', COUNT(*)
FROM information_schema.tables
WHERE table_schema = 'main_ods' AND table_type = 'BASE TABLE'
UNION ALL
SELECT 'DWH Tables', COUNT(*)
FROM information_schema.tables
WHERE table_schema = 'main_dwh' AND table_type = 'BASE TABLE';

-- Conta righe fact tables
SELECT 'Fact Sales' AS table_name, COUNT(*) AS row_count FROM main_dwh.fact_sales
UNION ALL
SELECT 'Fact Purchases', COUNT(*) FROM main_dwh.fact_purchases
UNION ALL
SELECT 'Dim Tempo', COUNT(*) FROM main_dwh.dim_tempo
UNION ALL
SELECT 'Dim Prodotto', COUNT(*) FROM main_dwh.dim_prodotto
UNION ALL
SELECT 'Dim Cliente', COUNT(*) FROM main_dwh.dim_cliente;

SQL

echo "===== VERIFICA COMPLETATA ====="
```

**Esecuzione**:
```bash
chmod +x scripts/verify_deployment.sh
./scripts/verify_deployment.sh
```

---

## 7.4 Manutenzione e Aggiornamenti

### 7.4.1 Refresh Incrementale dei Dati

**Scenario**: Nuove transazioni ogni giorno, aggiornare il DW.

**Opzione 1: Full Refresh (Ricostruzione Completa)**
```bash
# 1. Export nuovi dati
cd /Users/ferra/Developing/ids-group/warehouse/scripts
./export_ebay.sh
./export_manual.sh

# 2. Riesegui dbt (ricostruisce tutto)
cd ../dw_videogiochi
dbt run --full-refresh

# 3. Verifica
dbt test
```

**Tempistiche**: ~5-10 minuti per 100K righe

**Opzione 2: Incremental Models (Solo nuovi dati)**

Modificare `models/dwh/fact_sales.sql`:
```sql
{{ config(
    materialized='incremental',
    unique_key='sale_line_sk'
) }}

SELECT ...
FROM ...
{% if is_incremental() %}
WHERE sale_date > (SELECT MAX(full_date) FROM {{ this }} JOIN main_dwh.dim_tempo ON date_sk = date_sk)
{% endif %}
```

**Esecuzione incrementale**:
```bash
dbt run --select fact_sales  # Solo nuove righe
```

**Tempistiche**: ~30 secondi per 1K nuove righe

### 7.4.2 Gestione SCD Type 2

**Quando aggiornare dimensioni**:
- **Prodotto**: Cambio prezzo CEX → nuova versione
- **Cliente**: Cambio segmento (NEW → RETURNING → VIP) → nuova versione

**Procedura Manuale (esempio dim_prodotto)**:
```sql
-- 1. Chiudi versione corrente
UPDATE main_dwh.dim_prodotto
SET expiration_date = CURRENT_DATE - INTERVAL 1 DAY,
    is_current = FALSE
WHERE product_id = 123 AND is_current = TRUE;

-- 2. Inserisci nuova versione
INSERT INTO main_dwh.dim_prodotto (
    product_id, product_name, category_id, category_name,
    cex_sell_price, effective_date, expiration_date, is_current
) VALUES (
    123, 'FIFA 24 PS5', 1, 'PS5 Software',
    28.00, CURRENT_DATE, DATE '9999-12-31', TRUE
);
```

**Automazione con dbt Snapshots**:
```bash
# File: snapshots/dim_prodotto_snapshot.sql
{% snapshot dim_prodotto_scd %}
{{
    config(
      target_schema='main_dwh',
      unique_key='product_id',
      strategy='timestamp',
      updated_at='updated_at'
    )
}}
SELECT * FROM {{ ref('product') }}
{% endsnapshot %}

# Esecuzione
dbt snapshot
```

### 7.4.3 Calendario di Manutenzione

| Frequenza | Task | Comando |
|-----------|------|---------|
| **Giornaliera** | Export + Refresh incrementale | `dbt run --select +fact_*` |
| **Settimanale** | Full refresh + test | `dbt run --full-refresh && dbt test` |
| **Mensile** | Snapshot dimensioni SCD | `dbt snapshot` |
| **Trimestrale** | Pulizia dati obsoleti | `DELETE FROM fact_sales WHERE date_sk < ...` |
| **Annuale** | Estensione dim_tempo | Aggiungi nuovo anno al seed |

---

## 7.5 Troubleshooting

### 7.5.1 Errori Comuni

#### Errore: "Binder Error: Failed to find attached database"

**Causa**: PostgreSQL non connesso correttamente

**Soluzione**:
```bash
# Verifica profiles.yml
cat ~/.dbt/profiles.yml

# Assicurati che attach sia configurato:
attach:
  - path: 'postgresql://postgres:postgre@localhost:5432/gestionale'
    alias: postgres_db
    type: postgres

# Testa connessione
psql -h localhost -U postgres -d gestionale -c "SELECT 1;"
```

#### Errore: "Table not found: main_staging.stg_vinted_sales"

**Causa**: Modelli staging non eseguiti

**Soluzione**:
```bash
# Esegui solo staging prima
dbt run --select staging.*

# Poi prosegui con ods
dbt run --select ods.*
```

#### Errore: "Compilation Error: source not found"

**Causa**: File CSV mancanti in `sources/`

**Soluzione**:
```bash
# Verifica presenza file
ls -R sources/

# Assicurati che esistano:
sources/vinted/sales.csv
sources/vinted/purchases.csv
sources/ebay/sales.csv
sources/manual/sales.csv
...

# Riesegui export se necessario
cd scripts && ./export_ebay.sh
```

#### Errore: Test fallito "unique_fact_sales_sale_line_sk"

**Causa**: Duplicati in fact table

**Soluzione**:
```sql
-- Identifica duplicati
SELECT sale_line_sk, COUNT(*)
FROM main_dwh.fact_sales
GROUP BY sale_line_sk
HAVING COUNT(*) > 1;

-- Full refresh per ricostruire
dbt run --select fact_sales --full-refresh
```

### 7.5.2 Log e Debug

**Abilitare logging dettagliato**:
```bash
# dbt_project.yml
flags:
  log_level: debug

# Esecuzione con debug
dbt run --debug > dbt_debug.log 2>&1
```

**Visualizzare piano esecuzione**:
```bash
dbt run --select fact_sales --log-level debug | grep "Compiled SQL"
```

---

## 7.6 Utilizzo del Data Warehouse

### 7.6.1 Connessione Interattiva

**DuckDB CLI**:
```bash
duckdb warehouse.duckdb

# Query di esempio
D SELECT * FROM main_dwh.fact_sales LIMIT 5;
D .schema main_dwh.dim_prodotto
D .tables
```

**Python + Pandas**:
```python
import duckdb
import pandas as pd

# Connessione
conn = duckdb.connect('warehouse.duckdb', read_only=True)

# Query
df = conn.execute("""
    SELECT
        t.year, t.month_name,
        SUM(f.net_profit) AS profit
    FROM main_dwh.fact_sales f
    JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
    WHERE t.year = 2024
    GROUP BY t.year, t.month_name
    ORDER BY t.month_name
""").df()

print(df)
conn.close()
```

**Jupyter Notebook**:
```python
%load_ext sql
%sql duckdb:///warehouse.duckdb

%%sql
SELECT category_name, SUM(net_profit) AS profit
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
GROUP BY category_name
ORDER BY profit DESC;
```

### 7.6.2 Esecuzione Query di Analisi

**Query pre-costruite** (in `analyses/sample_queries_pure.sql`):

```bash
# Esegui tutte le query
duckdb warehouse.duckdb < analyses/sample_queries_pure.sql > results.txt

# Esegui singola query (es. Q1 - Profitto per categoria)
duckdb warehouse.duckdb <<SQL
SELECT
    t.year, t.month_name, p.category_name,
    SUM(f.net_profit) AS profit
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk AND p.is_current = TRUE
GROUP BY t.year, t.month_name, t.month_number, p.category_name
ORDER BY t.year, t.month_number;
SQL
```

### 7.6.3 Export Risultati

**CSV Export**:
```sql
COPY (
    SELECT * FROM main_dwh.fact_sales
) TO 'output/sales_export.csv' (HEADER, DELIMITER ',');
```

**Parquet Export** (formato compresso):
```sql
COPY (
    SELECT * FROM main_dwh.fact_sales
) TO 'output/sales_export.parquet' (FORMAT PARQUET);
```

**Excel Export (via Python)**:
```python
import duckdb
import pandas as pd

conn = duckdb.connect('warehouse.duckdb')
df = conn.execute("SELECT * FROM main_dwh.fact_sales").df()
df.to_excel('output/sales_export.xlsx', index=False)
```

---

## 7.7 Integrazione con BI Tools

### 7.7.1 Tableau

**Setup**:
1. Scarica [DuckDB ODBC Driver](https://duckdb.org/docs/api/odbc)
2. Installa driver
3. Tableau → Connect → Other Databases (ODBC)
4. DSN: `duckdb` → Database: `warehouse.duckdb`

**Drag & Drop**:
- Trascinare `fact_sales` come fact table
- Aggiungere dimensioni (dim_tempo, dim_prodotto, ecc.)
- Tableau riconoscerà automaticamente le FK

### 7.7.2 Power BI

**Setup**:
1. Power BI → Get Data → ODBC
2. DSN: `duckdb`
3. Importa tabelle: `main_dwh.*`

**Relazioni**:
Power BI auto-detecta le FK, oppure configurare manualmente:
```
fact_sales.date_sk → dim_tempo.date_sk
fact_sales.product_sk → dim_prodotto.product_sk
...
```

### 7.7.3 Metabase

**Setup**:
1. Metabase → Add Database → DuckDB
2. Path: `/path/to/warehouse.duckdb`
3. Schema: `main_dwh`

**Crea dashboard**:
- Trascina dimensioni e misure
- Metabase supporta SQL custom per query avanzate

### 7.7.4 Apache Superset

**Setup via Docker**:
```bash
docker run -d -p 8088:8088 --name superset apache/superset

# Configurazione
docker exec -it superset superset fab create-admin
docker exec -it superset superset db upgrade
docker exec -it superset superset init

# Aggiungi DuckDB connection
# Database URI: duckdb:////path/to/warehouse.duckdb
```

---

## 7.8 Backup e Disaster Recovery

### 7.8.1 Strategia di Backup

**Backup File DuckDB**:
```bash
# Backup giornaliero
cp warehouse.duckdb backups/warehouse_$(date +%Y%m%d).duckdb

# Compressione
tar -czf backups/warehouse_$(date +%Y%m%d).tar.gz warehouse.duckdb

# Retention: 7 giorni
find backups/ -name "warehouse_*.duckdb" -mtime +7 -delete
```

**Backup Incrementale (Export Parquet)**:
```sql
-- Export fact tables incrementali
COPY (
    SELECT * FROM main_dwh.fact_sales
    WHERE date_sk >= 20241201  -- Solo dicembre 2024
) TO 'backups/incremental/sales_202412.parquet' (FORMAT PARQUET);
```

### 7.8.2 Disaster Recovery

**Scenario: Corruzione database**

**Soluzione 1: Restore da backup**:
```bash
# Ripristina backup
cp backups/warehouse_20241215.duckdb warehouse.duckdb

# Refresh dati mancanti (dal 15/12 a oggi)
dbt run --select +fact_* --vars '{"start_date": "2024-12-15"}'
```

**Soluzione 2: Ricostruzione completa**:
```bash
# Riesegui tutto da zero
rm warehouse.duckdb
dbt seed
dbt run --full-refresh
dbt test
```

**Tempistiche**: ~10 minuti per ricostruzione completa

---

## 7.9 Monitoraggio e Performance

### 7.9.1 Metriche di Performance

**Query Performance**:
```sql
-- Abilita profiling
PRAGMA enable_profiling;

-- Esegui query
SELECT ...;

-- Visualizza statistiche
PRAGMA show_tables_expanded;
```

**Dimensione Tabelle**:
```sql
SELECT
    table_schema,
    table_name,
    estimated_size
FROM duckdb_tables()
WHERE table_schema IN ('main_staging', 'main_ods', 'main_dwh')
ORDER BY estimated_size DESC;
```

### 7.9.2 Ottimizzazioni

**Vacuum Database**:
```sql
VACUUM;  -- Compatta database, recupera spazio
```

**Rebuild Indici**:
```sql
-- DuckDB gestisce automaticamente, ma se necessario:
ANALYZE main_dwh.fact_sales;
```

**Checkpoint**:
```sql
CHECKPOINT;  -- Flush in-memory data a disco
```

---

## 7.10 Automazione con Cron

### 7.10.1 Script di Refresh Automatico

**File: `scripts/daily_refresh.sh`**
```bash
#!/bin/bash

LOG_FILE="/path/to/logs/dw_refresh_$(date +%Y%m%d).log"

{
    echo "===== DW REFRESH START: $(date) ====="

    # 1. Export nuovi dati
    cd /Users/ferra/Developing/ids-group/warehouse/scripts
    ./export_ebay.sh
    ./export_manual.sh

    # 2. Esegui dbt
    cd ../dw_videogiochi
    source venv/bin/activate
    dbt run --select +fact_*
    dbt test

    # 3. Backup
    cp warehouse.duckdb backups/warehouse_$(date +%Y%m%d).duckdb

    echo "===== DW REFRESH END: $(date) ====="
} >> "$LOG_FILE" 2>&1
```

**Crontab (esecuzione giornaliera alle 6:00)**:
```bash
crontab -e

# Aggiungi riga:
0 6 * * * /Users/ferra/Developing/ids-group/warehouse/scripts/daily_refresh.sh
```

### 7.10.2 Notifiche Email su Errori

```bash
# In daily_refresh.sh
if [ $? -ne 0 ]; then
    echo "ERRORE nel refresh DW" | mail -s "DW Refresh Failed" admin@example.com
fi
```

---

## 7.11 Best Practices

### 7.11.1 Sviluppo

- **Testare sempre** prima di commit: `dbt run && dbt test`
- **Usare git** per versionare modelli dbt
- **Documentare** modifiche a schema in `_schema.yml`
- **Usare CTE** per leggibilità query complesse

### 7.11.2 Produzione

- **Backup giornalieri** automatici
- **Monitoring** dimensioni database
- **Full refresh settimanale** per pulizia
- **Retention policy**: 5 anni dati storici, poi archiviazione

### 7.11.3 Sicurezza

- **Read-only** per utenti analisti:
```python
conn = duckdb.connect('warehouse.duckdb', read_only=True)
```

- **Credenziali PostgreSQL** in variabili ambiente:
```yaml
# profiles.yml
attach:
  - path: "postgresql://{{ env_var('DB_USER') }}:{{ env_var('DB_PASS') }}@localhost:5432/gestionale"
```

---

## 7.12 Conclusioni

Il deployment del Data Warehouse richiede:

1. **Setup iniziale** (1 ora): Installazione dipendenze, configurazione
2. **Primo build** (10 min): Export dati + dbt run completo
3. **Manutenzione giornaliera** (5 min): Refresh incrementale automatizzato
4. **Manutenzione settimanale** (15 min): Full refresh + test

**Risorse necessarie**:
- Spazio disco: ~500 MB (anno 1) → ~2 GB (5 anni)
- RAM: 4 GB raccomandato
- CPU: Qualsiasi (DuckDB single-threaded per default)

**Risultato finale**: Data Warehouse pronto per analisi con:
- 100K+ righe di transazioni
- 7 tabelle dimensionali/fact
- 11 query di analisi pre-costruite
- Documentazione completa generata con `dbt docs`
