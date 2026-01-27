# Data Warehouse Videogiochi Usati

Data Warehouse per l'analisi di vendite e acquisti di videogiochi usati da multiple piattaforme.

## Architettura

```
PostgreSQL (Operazionale) ──┐
                             │
Vinted CSV ─────────────────┤
eBay CSV ───────────────────┼──► DuckDB + dbt ──► Star Schema (DWH)
Manual CSV ─────────────────┤
CEX CSV ────────────────────┘
```

### Layer

1. **Sources** - Dati raw da CSV e PostgreSQL
2. **Staging** - Pulizia e normalizzazione
3. **ODS** - Schema riconciliato (3NF)
4. **DWH** - Star Schema per analisi

## Setup

### 1. Installazione dipendenze

```bash
pip install -r requirements.txt
```

### 2. Export dati da PostgreSQL

```bash
cd warehouse/scripts

# Esporta dati eBay
./export_ebay.sh

# Esporta dati manuali/direct
./export_manual.sh
```

**Output:**
- `sources/ebay/` - sales, purchases, items, shipping
- `sources/manual/` - sales, purchases, items, shipping
- `sources/vinted/` - già presente (sales, purchases)
- `sources/cex/` - già presente (products, price_history)

### 3. Esegui dbt

```bash
cd warehouse/dw_videogiochi

# Carica seed (country_codes)
dbt seed

# Esegui tutti i modelli
dbt run

# Esegui i test
dbt test
```

## Struttura Progetto

```
dw_videogiochi/
├── models/
│   ├── staging/          # Layer 1: Raw → Staging
│   │   ├── stg_vinted_*
│   │   ├── stg_ebay_*
│   │   ├── stg_manual_*
│   │   ├── stg_cex_*
│   │   └── stg_platforms/categories/etc (PostgreSQL)
│   │
│   ├── ods/              # Layer 2: Schema Riconciliato (3NF)
│   │   ├── sale
│   │   ├── sale_item
│   │   ├── purchase
│   │   ├── purchase_item
│   │   ├── shipping
│   │   ├── product
│   │   ├── customer
│   │   ├── platform
│   │   └── geography
│   │
│   └── dwh/              # Layer 3: Star Schema
│       ├── dim_tempo
│       ├── dim_prodotto
│       ├── dim_cliente
│       ├── dim_piattaforma
│       ├── dim_geografia
│       ├── fact_sales
│       └── fact_purchases
│
├── seeds/                # Dati statici
│   └── country_codes.csv
│
├── macros/               # Funzioni riutilizzabili
├── tests/                # Test custom
└── analyses/             # Query di esempio
    ├── sample_queries.sql        (dbt syntax)
    └── sample_queries_pure.sql   (SQL puro)
```

## Piattaforme Supportate

| Piattaforma | Tipo | Sorgente | Status |
|-------------|------|----------|--------|
| **Vinted** | MARKETPLACE | CSV export | ✅ Integrato |
| **eBay** | MARKETPLACE | PostgreSQL | ✅ Integrato |
| **Manual/Direct** | DIRECT | PostgreSQL | ✅ Integrato |
| **CEX** | Reference | CSV scraping | ✅ Prezzi |

## Schema DW

### Fact Tables

**fact_sales** - Vendite al livello di singolo item
- Misure: sale_price, unit_cost, gross_profit, net_profit, fees, shipping_cost
- Dimensioni: tempo, prodotto, cliente, piattaforma, geografia

**fact_purchases** - Acquisti al livello di singolo item
- Misure: unit_price, days_to_arrival, arrival_delay
- Dimensioni: tempo (acquisto), tempo (arrivo), prodotto, piattaforma, geografia

### Dimensions

- **dim_tempo** - Calendario 2020-2027
- **dim_prodotto** - Catalogo prodotti (SCD Type 2)
- **dim_cliente** - Anagrafica clienti con segmentazione (SCD Type 2)
- **dim_piattaforma** - Canali vendita/acquisto
- **dim_geografia** - Destinazioni spedizione con zone

## Query di Analisi

Le query sono in `analyses/sample_queries_pure.sql`:

1. Profitto per categoria/mese/piattaforma
2. Performance per piattaforma
3. Analisi geografica
4. Segmentazione clienti (NEW/RETURNING/VIP)
5. Rotazione magazzino
6. Top prodotti per profitto
7. Drill-across acquisti→vendite
8. Trend YoY
9. Confronto prezzi vs CEX
10. KPI Dashboard

## Connessione Database

Gli schemi DuckDB sono prefissati con `main_`:
- `main_staging.*`
- `main_ods.*`
- `main_dwh.*`

Esempio query:
```sql
SELECT * FROM main_dwh.fact_sales LIMIT 10;
```

## Aggiornamento Dati

```bash
# 1. Export nuovi dati da PostgreSQL
cd warehouse/scripts
./export_ebay.sh
./export_manual.sh

# 2. Riesegui dbt
cd ../dw_videogiochi
dbt run

# 3. Verifica
dbt test
```

## Note

- I dati Vinted vengono esportati separatamente (vedi warehouse.txt per dettagli)
- Il database PostgreSQL deve essere configurato in `profiles.yml`
- Per modificare la connessione PostgreSQL, edita `profiles.yml` → `attach` section
