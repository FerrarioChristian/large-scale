# 2. Trasformazioni ELT

## 2.1 Approccio: ELT vs ETL

**Scelta:** ELT (Extract-Load-Transform) con DuckDB + dbt

### Perché ELT invece di ETL?

| Aspetto | ETL (Tradizionale) | ELT (Scelto) |
|---------|-------------------|--------------|
| **Trasformazione** | Prima del caricamento | Dopo il caricamento |
| **Strumenti** | Talend, Informatica | dbt + SQL |
| **Dove** | Server ETL separato | Nel database (DuckDB) |
| **Versionamento** | Difficile | Git-based (SQL as code) |
| **Scalabilità** | Limitata dalla CPU ETL | Sfrutta DB engine |
| **Debug** | Log complessi | Query SQL ispezionabili |

**Vantaggi nel nostro caso:**
- ✅ DuckDB legge direttamente CSV e PostgreSQL
- ✅ dbt permette versioning SQL in Git
- ✅ Trasformazioni incrementali (dbt run --select modified)
- ✅ Test automatici integrati (dbt test)
- ✅ Documentazione autogenerata

---

## 2.2 Architettura a 3 Layer

```
┌─────────────────────────────────────────────────────────────────┐
│                     PIPELINE ELT (dbt)                          │
└─────────────────────────────────────────────────────────────────┘

[SOURCES]          [LAYER 1]          [LAYER 2]         [LAYER 3]
CSV/PostgreSQL  →  STAGING (Views)  →  ODS (Tables)  →  DWH (Tables)
                   ┌─────────────┐    ┌───────────┐    ┌──────────┐
Raw Data           │ Pulizia     │    │ 3NF       │    │ Star     │
Formati misti      │ Casting     │    │ Integrato │    │ Schema   │
                   │ Parsing     │    │           │    │          │
                   └─────────────┘    └───────────┘    └──────────┘
                   Materialized:      Materialized:    Materialized:
                   VIEW               TABLE            TABLE
```

### Layer 1: Staging (Views)
**Scopo:** Pulizia e normalizzazione base

**Trasformazioni:**
- Casting tipi di dato
- Parsing JSON nested
- Rinomina colonne
- NULL handling

**Materializzazione:** `VIEW` (calcolato on-demand, nessuno storage)

### Layer 2: ODS - Operational Data Store (Tables)
**Scopo:** Schema riconciliato in 3NF

**Trasformazioni:**
- UNION tra sorgenti multiple
- Join con master data
- Deduplicazione
- Risoluzione chiavi esterne

**Materializzazione:** `TABLE` (fisico, indicizzato)

### Layer 3: DWH - Data Warehouse (Tables)
**Scopo:** Star schema per analisi

**Trasformazioni:**
- Denormalizzazione dimensioni
- Calcolo misure derivate
- Generazione surrogate keys
- SCD Type 2 per dimensioni storiche

**Materializzazione:** `TABLE` (fisico, indicizzato)

---

## 2.3 Layer 1: Staging

### 2.3.1 Vinted - Esplosione JSON

**Problema:** Items nested in array JSON

**Input (`sources/vinted/sales.json`):**
```json
{
  "sales": [{
    "sale_id": 997,
    "sale_items": [
      {"product_item_id":1909, "sale_price":2.50},
      {"product_item_id":1910, "sale_price":5.00}
    ]
  }]
}
```

**Trasformazione (`stg_vinted_sale_items.sql`):**
```sql
with sales as (
    select * from {{ ref('stg_vinted_sales') }}
    where sale_items_json is not null and sale_items_json != '[]'
),

-- ESPLOSIONE: 1 riga → N righe (una per item)
items_exploded as (
    select
        s.sale_id,
        unnest(from_json(s.sale_items_json, '["JSON"]')) as item_json
    from sales s
),

-- PARSING: Estrazione campi da JSON
items_parsed as (
    select
        sale_id,
        json_extract_string(item_json, '$.product_item_id')::int as product_item_id,
        json_extract_string(item_json, '$.product_model_id')::int as product_model_id,
        json_extract_string(item_json, '$.sale_price')::decimal(10,2) as sale_price,
        json_extract_string(item_json, '$.unit_price')::decimal(10,2) as unit_cost
    from items_exploded
)

select * from items_parsed
```

**Output:**
```
sale_id | product_item_id | sale_price
--------|-----------------|------------
997     | 1909            | 2.50
997     | 1910            | 5.00
```

### 2.3.2 eBay/Manual - Casting e Rinomina

**Input (`sources/ebay/sales.csv`):** CSV esportato da PostgreSQL

**Trasformazione (`stg_ebay_sales.sql`):**
```sql
with source as (
    select * from {{ source('raw', 'ebay_sales') }}
),

renamed as (
    select
        -- Casting esplicito per type safety
        sale_id::int as sale_id,
        sale_date::timestamp as sale_date,
        sale_price::decimal(10,2) as sale_price,

        -- Handling NULL per campi opzionali
        coalesce(fees, 0)::decimal(10,2) as fees,

        -- Standardizzazione nomi
        customer_username as customer_username,
        platform_name as platform_name,

        -- Timestamp di load
        current_timestamp as loaded_at
    from source
)

select * from renamed
```

### 2.3.3 PostgreSQL - Lettura Diretta

**Trasformazione (`stg_platforms.sql`):**
```sql
-- DuckDB legge direttamente da PostgreSQL via attach
select
    id::int as platform_id,
    name as platform_name,
    type as platform_type,
    "createdAt"::timestamp as created_at
from postgres_db.public."Platform"  -- Database attaccato in profiles.yml
```

**Configurazione (profiles.yml):**
```yaml
attach:
  - path: 'postgresql://user:pass@host:5432/db'
    alias: postgres_db
    type: postgres
```

---

## 2.4 Layer 2: ODS (Schema Riconciliato)

### 2.4.1 Integrazione Multi-Sorgente: Sale

**Obiettivo:** Unificare vendite da Vinted, eBay, Manual

**Trasformazione (`ods/sale.sql`):**
```sql
with vinted_sales as (
    select
        sale_id,
        customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name
    from {{ ref('stg_vinted_sales') }}
    where sale_id is not null
),

ebay_sales as (
    select
        sale_id,
        customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name
    from {{ ref('stg_ebay_sales') }}
    where sale_id is not null
),

manual_sales as (
    select
        sale_id,
        customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name
    from {{ ref('stg_manual_sales') }}
    where sale_id is not null
),

-- UNION: Combina tutte le sorgenti
all_sales as (
    select * from vinted_sales
    union all
    select * from ebay_sales
    union all
    select * from manual_sales
),

-- JOIN con master data per risolvere platform_id
final as (
    select
        s.sale_id,
        pl.platform_id,  -- FK risolta
        s.customer_id,
        s.sale_date,
        s.total_amount,
        s.fees,
        s.packaging_cost,
        s.sponsorship_cost,
        current_timestamp as created_at
    from all_sales s
    left join {{ ref('platform') }} pl on s.platform_name = pl.platform_name
)

select * from final
```

**Risultato:**
```
sale_id | platform_id | customer_id | sale_date  | total_amount
--------|-------------|-------------|------------|-------------
997     | 1           | 922         | 2025-12-12 | 2.50         (Vinted)
996     | 1           | 921         | 2025-12-12 | 19.50        (Vinted)
450     | 2           | 150         | 2025-11-10 | 45.00        (eBay)
230     | 4           | NULL        | 2025-10-05 | 30.00        (Manual)
```

### 2.4.2 Risoluzione Tracciabilità: Purchase → Sale

**Problema:** Collegare item acquistato → item venduto

**Chiave:** `product_item_id` (PK in ProductItem, rappresenta l'unità fisica)

```sql
-- In purchase_item
item_id = 1909  (l'item fisico acquistato)

-- In sale_item
item_id = 1909  (lo stesso item, ora venduto)
```

**Join tracciabilità:**
```sql
select
    pi.purchase_id,
    pi.product_id,
    pi.unit_price as cost,
    si.sale_id,
    si.sale_price as revenue,
    si.sale_price - pi.unit_price as profit
from ods.purchase_item pi
join ods.sale_item si on pi.item_id = si.item_id
```

### 2.4.3 Geografia - Estrazione Codice Paese

**Problema:** `destination` ha formati misti
- "IT" (Vinted)
- "Italia, Milano, Via Roma 1" (Manual)
- "FR" (eBay)

**Strategia:**
1. Estrai country_code dalle sorgenti
2. Lookup su seed `country_codes.csv` per country_name e shipping_zone

**Trasformazione (`ods/geography.sql`):**
```sql
with geographies_from_vinted as (
    select distinct
        shipping_country_code as country_code,  -- Già codice ISO
        null as city,
        null as postal_code
    from {{ ref('stg_vinted_sales') }}
    where shipping_country_code is not null
),

geographies_from_ebay as (
    select distinct
        destination as country_code,  -- Assumiamo sia codice paese
        null as city,
        null as postal_code
    from {{ ref('stg_ebay_shipping') }}
    where destination is not null
),

all_geographies as (
    select * from geographies_from_vinted
    union
    select * from geographies_from_ebay
    union
    select * from geographies_from_manual
),

-- Lookup su seed per arricchire
enriched as (
    select
        row_number() over (order by g.country_code) as geo_id,
        g.country_code,
        coalesce(cc.country_name, g.country_code) as country_name,
        coalesce(cc.shipping_zone, 'EXTRA_EU') as shipping_zone
    from all_geographies g
    left join {{ ref('country_codes') }} cc on g.country_code = cc.country_code
)

select * from enriched
```

---

## 2.5 Layer 3: DWH (Star Schema)

### 2.5.1 Dimensione Tempo - Date Spine

**Obiettivo:** Creare calendario completo 2020-2027

**Trasformazione (`dwh/dim_tempo.sql`):**
```sql
with date_spine as (
    select
        -- Genera sequenza di date
        unnest(generate_series(
            date '2020-01-01',
            date '2027-12-31',
            interval '1 day'
        ))::date as date_day
),

dates_enriched as (
    select
        -- Surrogate key: YYYYMMDD
        cast(strftime(date_day, '%Y%m%d') as integer) as date_sk,

        date_day as full_date,

        -- Attributi gerarchici
        dayofweek(date_day) as day_of_week,
        dayname(date_day) as day_name,
        month(date_day) as month_number,
        monthname(date_day) as month_name,
        quarter(date_day) as quarter,
        year(date_day) as year,

        -- Attributi descrittivi
        dayofweek(date_day) in (0, 6) as is_weekend,
        false as is_holiday  -- Da arricchire con seed festività
    from date_spine
)

select * from dates_enriched
```

**Risultato:**
```
date_sk  | full_date  | day_name | month_name | quarter | year | is_weekend
---------|------------|----------|------------|---------|------|------------
20250101 | 2025-01-01 | Wednesday| January    | 1       | 2025 | false
20250102 | 2025-01-02 | Thursday | January    | 1       | 2025 | false
20250104 | 2025-01-04 | Saturday | January    | 1       | 2025 | true
```

### 2.5.2 Dimensione Prodotto - Denormalizzazione

**Obiettivo:** Dimensione STAR denormalizzata (categoria inclusa)

**Trasformazione (`dwh/dim_prodotto.sql`):**
```sql
with products as (
    select
        p.product_id,
        p.product_name,
        p.category_id,
        c.category_name,  -- Denormalizzazione
        p.cex_box_id
    from {{ ref('product') }} p
    left join {{ ref('category') }} c on p.category_id = c.category_id
),

-- Arricchimento con ultimi prezzi CEX
latest_cex_prices as (
    select
        product_id,
        cash_price as cex_cash_price,
        sell_price as cex_sell_price,
        row_number() over (partition by product_id order by recorded_at desc) as rn
    from {{ ref('cex_price') }}
),

enriched as (
    select
        row_number() over (order by p.product_id) as product_sk,  -- Surrogate key
        p.product_id,  -- Natural key
        p.product_name,
        p.category_id,
        p.category_name,  -- Denormalizzato!
        p.cex_box_id,
        cp.cex_cash_price,
        cp.cex_sell_price,
        -- SCD Type 2
        current_date as effective_date,
        date '9999-12-31' as expiration_date,
        true as is_current
    from products p
    left join latest_cex_prices cp on p.product_id = cp.product_id and cp.rn = 1
)

select * from enriched
```

**Perché denormalizzare?**
- ✅ Riduce JOIN in query analitiche
- ✅ Category ha bassa cardinalità (~10 categorie)
- ✅ Category cambia raramente
- ❌ Snowflake richiederebbe JOIN aggiuntivo

### 2.5.3 Fact Sales - Calcolo Misure Derivate

**Obiettivo:** Creare fatto granulare (1 riga = 1 item venduto)

**Trasformazione (`dwh/fact_sales.sql`):**
```sql
with sales_with_items as (
    select
        s.sale_id,
        si.sale_item_id,
        s.sale_date,

        -- Misure base
        si.sale_price,
        pi.unit_price as unit_cost,

        -- Chiavi dimensioni
        pi.product_id,
        s.customer_id,
        s.platform_id,
        sh.dest_geo_id,

        -- Costi da allocare
        s.fees,
        s.packaging_cost,
        coalesce(sh.price, 0) as shipping_price,

        -- Per allocazione proporzionale
        count(*) over (partition by s.sale_id) as items_in_sale,

        -- Per calcolo giacenza
        p.purchase_date
    from {{ ref('sale') }} s
    join {{ ref('sale_item') }} si on s.sale_id = si.sale_id
    join {{ ref('purchase_item') }} pi on si.item_id = pi.item_id
    join {{ ref('purchase') }} p on pi.purchase_id = p.purchase_id
    left join {{ ref('shipping') }} sh on s.sale_id = sh.sale_id
),

facts as (
    select
        -- Lookup surrogate keys
        cast(strftime(s.sale_date, '%Y%m%d') as integer) as date_sk,
        dp.product_sk,
        dc.customer_sk,
        dpl.platform_sk,
        coalesce(dg.geography_sk, -1) as geography_sk,

        -- Degenerate dimensions
        s.sale_id,
        s.sale_item_id,

        -- Misure base
        s.sale_price,
        coalesce(s.unit_cost, 0) as unit_cost,

        -- Misure derivate
        s.sale_price - coalesce(s.unit_cost, 0) as gross_profit,

        -- Allocazione costi proporzionale
        s.fees / s.items_in_sale as fees,
        s.packaging_cost / s.items_in_sale as packaging_cost,
        s.shipping_price / s.items_in_sale as shipping_cost,

        -- Profitto netto
        s.sale_price
            - coalesce(s.unit_cost, 0)
            - (s.fees / s.items_in_sale)
            - (s.packaging_cost / s.items_in_sale)
            - (s.shipping_price / s.items_in_sale) as net_profit,

        1 as quantity,

        -- Giorni in inventario
        case
            when s.purchase_date is not null
            then date_diff('day', s.purchase_date::date, s.sale_date::date)
            else null
        end as days_in_inventory

    from sales_with_items s
    left join {{ ref('dim_prodotto') }} dp on s.product_id = dp.product_id and dp.is_current
    left join {{ ref('dim_cliente') }} dc on s.customer_id = dc.customer_id and dc.is_current
    left join {{ ref('dim_piattaforma') }} dpl on s.platform_id = dpl.platform_id
    left join {{ ref('dim_geografia') }} dg on s.dest_geo_id = dg.geo_id
)

select
    row_number() over () as sale_line_sk,
    *
from facts
where product_sk is not null
```

**Logica allocazione costi:**
```
Esempio: 1 sale con 2 items, fees totali = 10€

Item 1: fees = 10 / 2 = 5€
Item 2: fees = 10 / 2 = 5€
```

---

## 2.6 Macro dbt Riutilizzabili

### 2.6.1 Conversione Date → Surrogate Key

**Macro (`macros/generate_surrogate_key.sql`):**
```sql
{% macro date_to_sk(date_field) %}
    cast(strftime({{ date_field }}, '%Y%m%d') as integer)
{% endmacro %}
```

**Uso:**
```sql
select
    {{ date_to_sk('sale_date') }} as date_sk,
    sale_id
from sales
```

**Output:**
```sql
select
    cast(strftime(sale_date, '%Y%m%d') as integer) as date_sk,
    sale_id
from sales
```

### 2.6.2 Mapping Shipping Zone

**Macro (`macros/get_shipping_zone.sql`):**
```sql
{% macro get_shipping_zone(country_code) %}
    case
        when {{ country_code }} = 'IT' then 'NAZIONALE'
        when {{ country_code }} in ('FR', 'DE', 'ES', 'NL', ...) then 'EU'
        else 'EXTRA_EU'
    end
{% endmacro %}
```

---

## 2.7 Execution Flow

```
$ dbt run

1. dbt compila template Jinja → SQL puro
2. Esegue modelli in ordine dipendenze (DAG)
3. Materializza secondo config (VIEW/TABLE)

DAG Esempio:
stg_vinted_sales ─┐
stg_ebay_sales   ─┤
stg_manual_sales ─┼──► ods.sale ──► dwh.fact_sales
                  │
dim_prodotto  ────┘
dim_cliente   ────┘
```

---

## 2.8 Riepilogo Trasformazioni

| Layer | Trasformazione | Strumento | Complessità |
|-------|----------------|-----------|-------------|
| Staging | Parsing JSON | DuckDB `unnest`, `json_extract` | Media |
| Staging | Casting tipi | SQL `::type` | Bassa |
| Staging | Lettura PostgreSQL | DuckDB `postgres_scanner` | Bassa |
| ODS | UNION multi-sorgente | SQL `UNION ALL` | Bassa |
| ODS | Join master data | SQL `LEFT JOIN` | Media |
| ODS | Estrazione geography | SQL pattern + seed lookup | Media |
| DWH | Date spine | DuckDB `generate_series` | Bassa |
| DWH | Denormalizzazione | SQL `LEFT JOIN` | Bassa |
| DWH | Calcolo misure | SQL aritmetica + window func | Alta |
| DWH | Allocazione costi | SQL window `count() over ()` | Alta |
| DWH | Lookup surrogate keys | SQL `LEFT JOIN` | Media |
