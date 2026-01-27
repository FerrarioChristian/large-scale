# Query di Analisi

Questa directory contiene query SQL per analizzare i dati del Data Warehouse.

## File disponibili

### `sample_queries.sql`
Query con sintassi dbt (Jinja). Per usarle:
```bash
# Compila le query
dbt compile

# Le query compilate si trovano in:
# target/compiled/dw_videogiochi/analyses/sample_queries.sql
```

### `sample_queries_pure.sql` ⭐
Query SQL pure eseguibili **direttamente** in DuckDB senza compilazione.

## Come eseguire le query

### Opzione 1: DuckDB CLI

```bash
# Connettiti al database
duckdb warehouse/dw_videogiochi/warehouse.duckdb

# Esegui una query specifica
.read warehouse/dw_videogiochi/analyses/sample_queries_pure.sql
```

### Opzione 2: Copia-incolla nella UI

1. Apri il file `sample_queries_pure.sql`
2. Copia la query che ti interessa
3. Incollala nella UI di DuckDB ed esegui

### Opzione 3: Python con DuckDB

```python
import duckdb

conn = duckdb.connect('warehouse.duckdb')

# Esegui una query
result = conn.execute("""
    SELECT
        pl.platform_name,
        SUM(f.net_profit) AS profit
    FROM main_dwh.fact_sales f
    JOIN main_dwh.dim_piattaforma pl ON f.platform_sk = pl.platform_sk
    GROUP BY pl.platform_name
    ORDER BY profit DESC
""").fetchdf()

print(result)
```

## Query disponibili

| # | Nome | Descrizione |
|---|------|-------------|
| Q1 | Profitto per categoria e mese | Analisi profittabilità per categoria nel tempo |
| Q2 | Performance per piattaforma | Confronto tra Vinted, eBay, Shopify, ecc. |
| Q3 | Analisi geografica | Vendite per zona di spedizione |
| Q4 | Segmentazione clienti | Analisi per segmento (NEW, RETURNING, VIP) |
| Q5 | Rotazione magazzino | Giorni medi di giacenza per categoria |
| Q6 | Top 10 prodotti | Prodotti più profittevoli |
| Q7 | Ciclo acquisto-vendita | Drill-across tra purchases e sales |
| Q8 | Trend mensile YoY | Crescita anno su anno |
| Q9 | Confronto prezzi CEX | Differenza tra prezzi vendita e CEX |
| Q10 | KPI Dashboard | Metriche aggregate globali |
| Q11 | Integrità dati | Verifica conteggi per layer |

## Prerequisiti

Prima di eseguire le query, assicurati di aver popolato il DW:

```bash
cd warehouse/dw_videogiochi
dbt seed  # Carica i seed
dbt run   # Popola tutte le tabelle
```

## Schema del DW

Le query accedono a questi schema:
- `main_dwh.fact_sales` - Tabella fatti vendite
- `main_dwh.fact_purchases` - Tabella fatti acquisti
- `main_dwh.dim_tempo` - Dimensione tempo
- `main_dwh.dim_prodotto` - Dimensione prodotto
- `main_dwh.dim_cliente` - Dimensione cliente
- `main_dwh.dim_piattaforma` - Dimensione piattaforma
- `main_dwh.dim_geografia` - Dimensione geografia

**Nota:** dbt crea gli schemi con il prefisso `main_` (es: `main_dwh`, `main_ods`, `main_staging`)
