# 5. Schema Logico Data Warehouse

## 5.1 Overview dello Star Schema

Lo schema logico del Data Warehouse segue il modello **Star Schema** con:

- **2 Fact Tables**: `fact_sales` e `fact_purchases`
- **4 Dimension Tables**: `dim_tempo`, `dim_prodotto`, `dim_piattaforma`, `dim_geografia`

> **Note:** Il cliente è gestito come **Degenerate Dimension** (`customer_id` in `fact_sales`) invece di una dimensione separata.

### 5.1.1 Vantaggi dello Star Schema Scelto

| Aspetto | Vantaggio |
|---------|-----------|
| **Performance Query** | Join semplici (1 livello), query più veloci |
| **Semplicità** | Modello facile da comprendere per utenti business |
| **Tool BI** | Compatibilità ottimale con Tableau, Power BI, Looker |
| **Manutenzione** | Struttura stabile, meno complessa da aggiornare |

### 5.1.2 Diagramma Star Schema Completo

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                         STAR SCHEMA - DATA WAREHOUSE                         │
└──────────────────────────────────────────────────────────────────────────────┘

                          ┌─────────────────────────┐
                          │      DIM_TEMPO          │
                          ├─────────────────────────┤
                          │ PK date_sk (YYYYMMDD)   │
                          │    full_date            │
                          │    day_of_week          │
                          │    day_name             │
                          │    week_of_year         │
                          │    month_number         │
                          │    month_name           │
                          │    quarter              │
                          │    year                 │
                          │    is_weekend           │
                          │    is_holiday           │
                          └────────────┬────────────┘
                                       │
                                       │
┌─────────────────────────┐   ┌───────▼────────────────┐   ┌─────────────────────┐
│     DIM_PRODOTTO        │   │                        │   │   DIM_GEOGRAFIA     │
├─────────────────────────┤   │    FACT_SALES          │   ├─────────────────────┤
│ PK product_sk           │◄──┤                        ├──►│ PK geography_sk     │
│    product_id           │   │ PK sale_line_sk        │   │    country_code     │
│    product_name         │   │                        │   │    country_name     │
│    category_id          │   │ FK date_sk             │   │    city             │
│    category_name        │   │ FK product_sk          │   │    postal_code      │
│    sku                  │   │ FK platform_sk         │   │    shipping_zone    │
│    cex_box_id           │   │ FK geography_sk        │   └─────────────────────┘
│    shop_price           │   │                        │
│    cex_cash_price       │   │ Degenerate Dims:       │
│    cex_exchange_price   │   │    sale_id             │
│    cex_sell_price       │   │    sale_item_id        │
│ -- SCD Type 2 --        │   │    customer_id         │
│    effective_date       │   │                        │
│    expiration_date      │   │ Misure:                │
│    is_current           │   │    sale_price          │
└─────────────────────────┘   │    unit_cost           │
                              │    gross_profit        │
┌─────────────────────────┐   │    fees                │
│   DIM_PIATTAFORMA       │   │    packaging_cost      │
├─────────────────────────┤   │    sponsorship_cost    │
│ PK platform_sk          │◄──┤    shipping_cost       │
│    platform_id          │   │    net_profit          │
│    platform_name        │   │    quantity            │
│    platform_type        │   │    days_in_inventory   │
└─────────────────────────┘   └────────────────────────┘


                          ┌─────────────────────────┐
                          │      DIM_TEMPO          │
                          │   (Role-Playing Dim)    │
                          └────────────┬────────────┘
                                       │
                                       │
┌─────────────────────────┐   ┌───────▼────────────────┐
│     DIM_PRODOTTO        │   │                        │
│   (stessa tabella)      │◄──┤   FACT_PURCHASES       │
└─────────────────────────┘   │                        │
                              │ PK purchase_line_sk    │
                              │                        │
┌─────────────────────────┐   │ FK purchase_date_sk    │
│   DIM_PIATTAFORMA       │   │ FK arrival_date_sk     │
│   (stessa tabella)      │◄──┤ FK product_sk          │
└─────────────────────────┘   │ FK platform_sk         │
                              │                        │
                              │ Degenerate Dims:       │
                              │    purchase_id         │
                              │    item_id             │
                              │    order_number        │
                              │                        │
                              │ Misure:                │
                              │    unit_price          │
                              │    quantity            │
                              │    days_to_arrival     │
                              │    arrival_delay       │
                              │                        │
                              │ Attributi Snapshot:    │
                              │    purchase_status     │
                              │    item_status         │
                              └────────────────────────┘
```

---

## 5.2 DDL Completo delle Dimensioni

### 5.2.1 DIM_TEMPO

```sql
CREATE TABLE main_dwh.dim_tempo (
    -- Surrogate Key (formato YYYYMMDD per facilità)
    date_sk             INTEGER PRIMARY KEY,

    -- Attributi Data
    full_date           DATE NOT NULL,

    -- Attributi Giorno
    day_of_week         BIGINT,                     -- 0=Domenica, 6=Sabato
    day_name            VARCHAR,                    -- Monday, Tuesday, ...
    day_of_month        BIGINT,                     -- 1-31

    -- Attributi Settimana
    week_of_year        BIGINT,                     -- 1-53

    -- Attributi Mese
    month_number        BIGINT,                     -- 1-12
    month_name          VARCHAR,                    -- January, February, ...

    -- Attributi Trimestre
    quarter             BIGINT,                     -- 1-4

    -- Attributi Anno
    year                BIGINT,                     -- 2020-2027

    -- Flag Speciali
    is_weekend          BOOLEAN,                    -- TRUE se sabato/domenica
    is_holiday          BOOLEAN                     -- TRUE se festivo (predisposto)
);
```

**Cardinalità stimata**: ~2.922 righe (2020-2027)

**Note implementative**:
- `date_sk` formato YYYYMMDD facilita il debug e la leggibilità
- Gerarchia: Anno → Trimestre → Mese → Settimana → Giorno
- `is_holiday` può essere popolato con un seed esterno per festività italiane

---

### 5.2.2 DIM_PRODOTTO (SCD Type 2)

```sql
CREATE TABLE main_dwh.dim_prodotto (
    -- Surrogate Key
    product_sk          BIGINT PRIMARY KEY,

    -- Business Key
    product_id          INTEGER NOT NULL,

    -- Attributi Prodotto
    product_name        VARCHAR NOT NULL,
    category_id         INTEGER,
    category_name       VARCHAR,                    -- Denormalizzato (Star Schema)
    sku                 VARCHAR,
    cex_box_id          VARCHAR,                    -- Identificativo CEX

    -- Prezzi Riferimento
    shop_price          DECIMAL(10,2),              -- Predisposto, non ancora popolato
    cex_cash_price      DECIMAL(10,2),              -- Prezzo ritiro CEX (ultimo)
    cex_exchange_price  DECIMAL(10,2),              -- Prezzo permuta CEX (ultimo)
    cex_sell_price      DECIMAL(10,2),              -- Prezzo vendita CEX (ultimo)
    cex_last_recorded_at    TIMESTAMP,              -- Ultimo check prezzi CEX
    cex_price_last_changed  TIMESTAMP,              -- Ultimo cambio prezzo CEX

    -- SCD Type 2 Fields (predisposto)
    effective_date      DATE NOT NULL,
    expiration_date     DATE NOT NULL,
    is_current          BOOLEAN NOT NULL
);
```

**Cardinalità stimata**: ~800 prodotti × 1.5 versioni = ~1.200 righe

**SCD Type 2 - Esempio di storicizzazione**:
```
product_sk | product_id | product_name | cex_sell_price | effective_date | expiration_date | is_current
-----------+------------+--------------+----------------+----------------+-----------------+-----------
101        | 1          | FIFA 24 PS5  | 35.00          | 2024-01-01     | 2024-03-15      | FALSE
102        | 1          | FIFA 24 PS5  | 30.00          | 2024-03-16     | 9999-12-31      | TRUE
```

**Note implementative**:
- Quando `cex_sell_price` cambia, si crea una nuova riga con nuovo `product_sk`
- Le fact table usano sempre `product_sk` (non `product_id`) per puntare alla versione corretta
- `category_name` è denormalizzato (Star Schema) per evitare join aggiuntivi

---

### 5.2.3 DIM_PIATTAFORMA

```sql
CREATE TABLE main_dwh.dim_piattaforma (
    -- Surrogate Key
    platform_sk         BIGINT PRIMARY KEY,

    -- Business Key
    platform_id         INTEGER NOT NULL,

    -- Attributi Piattaforma
    platform_name       VARCHAR NOT NULL,
    platform_type       VARCHAR                     -- MARKETPLACE, DIRECT, STORE
);
```

**Cardinalità stimata**: ~10 righe (poche piattaforme)

**Esempio dati**:
```
platform_sk | platform_id | platform_name    | platform_type
------------+-------------+------------------+---------------
1           | 1           | Vinted           | MARKETPLACE
2           | 2           | CEX              | MARKETPLACE
3           | 3           | Ebay             | MARKETPLACE
4           | 4           | Diretto          | DIRECT
5           | 5           | Weloco           | MARKETPLACE
6           | 6           | Le Magliettine   | STORE
```

**Note**: Dimensione piccola (~10 righe), no SCD necessario (cambiamenti rari)

---

### 5.2.4 DIM_GEOGRAFIA

```sql
CREATE TABLE main_dwh.dim_geografia (
    -- Surrogate Key
    geography_sk        BIGINT PRIMARY KEY,

    -- Chiave Naturale
    country_code        VARCHAR NOT NULL,            -- ISO 2-letter code

    -- Attributi Geografia
    country_name        VARCHAR,
    city                VARCHAR,
    postal_code         VARCHAR,

    -- Zona Spedizione (denormalizzata)
    shipping_zone       VARCHAR                      -- NAZIONALE, EU, EXTRA_EU
);
```

**Cardinalità stimata**: ~200 righe (combinazioni paese-città)

**Gerarchia Geografia**:
```
Shipping Zone → Paese → Città
     ↓             ↓       ↓
  NAZIONALE      IT      Milano
     EU          FR      Parigi
   EXTRA_EU      US     New York
```

**Esempio dati**:
```
geography_sk | country_code | country_name | city    | shipping_zone
-------------+--------------+--------------+---------+--------------
-1           | NA           | Unknown      | Unknown | Unknown        ← Sentinella
 1           | AT           | Austria      | NULL    | EU
15           | IT           | Italia       | NULL    | NAZIONALE
31           | US           | Stati Uniti  | NULL    | EXTRA_EU
```

> **Nota:** Include un record sentinella (geography_sk = -1) per gestire FK con valore sconosciuto.

---

## 5.3 DDL Fact Tables

### 5.3.1 FACT_SALES

```sql
CREATE TABLE main_dwh.fact_sales (
    -- Surrogate Key
    sale_line_sk        BIGINT PRIMARY KEY,

    -- Foreign Keys to Dimensions
    date_sk             INTEGER NOT NULL REFERENCES dim_tempo(date_sk),
    product_sk          BIGINT NOT NULL REFERENCES dim_prodotto(product_sk),
    platform_sk         BIGINT NOT NULL REFERENCES dim_piattaforma(platform_sk),
    geography_sk        BIGINT REFERENCES dim_geografia(geography_sk),

    -- Degenerate Dimensions
    sale_id             BIGINT,
    sale_item_id        BIGINT,
    customer_id         BIGINT,                      -- Degenerate dimension

    -- Misure Additive
    sale_price          DECIMAL(10,2) NOT NULL,
    unit_cost           DECIMAL(12,2),
    gross_profit        DECIMAL(13,2),               -- sale_price - unit_cost
    fees                DOUBLE,                      -- Commissioni allocate per item
    packaging_cost      DOUBLE,                      -- Costo packaging allocato per item
    sponsorship_cost    DOUBLE,                      -- Costo sponsorizzazione allocato per item
    shipping_cost       DOUBLE,                      -- Costo spedizione allocato per item
    net_profit          DOUBLE,                      -- Profitto netto finale
    quantity            INTEGER,                     -- Sempre 1 (granularità item)

    -- Misure Semi-Additive
    days_in_inventory   BIGINT,                      -- Giorni giacenza magazzino

    -- Audit
    updated_at          TIMESTAMP
);
```

**Cardinalità stimata**: ~100.000 righe/anno

**Granularità**: 1 riga = 1 item venduto

**Formula Misure Calcolate**:
```sql
-- Allocazione costi proporzionale al numero di item nella vendita
fees_allocati = sale.fees / COUNT(items_in_sale)
packaging_allocato = sale.packaging_cost / COUNT(items_in_sale)
sponsorship_allocato = sale.sponsorship_cost / COUNT(items_in_sale)
shipping_allocato = shipping.price / COUNT(items_in_sale)

-- Profitto netto
net_profit = sale_price - unit_cost - fees - packaging_cost - sponsorship_cost - shipping_cost

-- Giorni giacenza
days_in_inventory = DATEDIFF('day', purchase_date, sale_date)
```

---

### 5.3.2 FACT_PURCHASES

```sql
CREATE TABLE main_dwh.fact_purchases (
    -- Surrogate Key
    purchase_line_sk    BIGINT PRIMARY KEY,

    -- Foreign Keys to Dimensions (Role-Playing Time Dimension)
    purchase_date_sk    INTEGER NOT NULL REFERENCES dim_tempo(date_sk),
    arrival_date_sk     INTEGER REFERENCES dim_tempo(date_sk),  -- Nullable
    product_sk          BIGINT NOT NULL REFERENCES dim_prodotto(product_sk),
    platform_sk         BIGINT NOT NULL REFERENCES dim_piattaforma(platform_sk),

    -- Degenerate Dimensions
    purchase_id         BIGINT,
    item_id             BIGINT,
    order_number        VARCHAR,

    -- Misure Additive
    unit_price          DECIMAL(10,2) NOT NULL,
    quantity            INTEGER,                     -- Sempre 1

    -- Misure Semi-Additive
    days_to_arrival     BIGINT,                      -- Giorni da ordine a consegna
    arrival_delay       BIGINT,                      -- Ritardo (negativo = anticipo)

    -- Attributi Snapshot
    purchase_status     VARCHAR,                     -- INCOMING, AVAILABLE, CANCELED
    item_status         VARCHAR,                     -- INCOMING, AVAILABLE, SOLD

    -- Audit
    updated_at          TIMESTAMP
);
```

**Cardinalità stimata**: ~80.000 righe/anno

**Granularità**: 1 riga = 1 item acquistato

> **Nota:** La DIM_GEOGRAFIA non è referenziata in FACT_PURCHASES perché le sorgenti dati (Vinted, acquisti manuali) non forniscono il paese del fornitore.

**Role-Playing Dimension (DIM_TEMPO)**:
- `purchase_date_sk` → Data acquisto
- `arrival_date_sk` → Data arrivo effettivo (può essere NULL)

**Formula Misure**:
```sql
-- Giorni consegna effettivi
days_to_arrival = DATEDIFF('day', purchase_date, actual_arrival_date)

-- Ritardo consegna
arrival_delay = DATEDIFF('day', expected_arrival_date, actual_arrival_date)
```

---

## 5.4 Indici e Ottimizzazioni

### 5.4.1 Strategia di Indicizzazione

| Tipo Indice | Quando Usarlo | Esempio |
|-------------|---------------|---------|
| **Single-Column** | Filtri frequenti su singola colonna | `CREATE INDEX idx_fs_date ON fact_sales(date_sk)` |
| **Composite** | Query con filtri multipli | `CREATE INDEX idx_fs_date_product ON fact_sales(date_sk, product_sk)` |
| **Covering** | Include colonne SELECT | `CREATE INDEX idx_fs_profit ON fact_sales(date_sk, product_sk) INCLUDE (net_profit)` |
| **Partial** | Filtri su subset specifici | `CREATE INDEX idx_prod_current ON dim_prodotto(product_id) WHERE is_current = TRUE` |

### 5.4.2 Statistiche e Manutenzione

```sql
-- Analizza statistiche tabelle (DuckDB)
ANALYZE main_dwh.fact_sales;
ANALYZE main_dwh.fact_purchases;
ANALYZE main_dwh.dim_prodotto;

-- Verifica dimensioni tabelle
SELECT
    table_schema,
    table_name,
    estimated_size
FROM duckdb_tables()
WHERE table_schema = 'main_dwh';
```

---

## 5.5 Integrità Referenziale e Vincoli

### 5.5.1 Foreign Key Constraints

Tutte le fact table hanno vincoli di integrità referenziale verso le dimensioni:

```sql
-- Esempio: fact_sales
CONSTRAINT fk_fs_date FOREIGN KEY (date_sk)
    REFERENCES main_dwh.dim_tempo(date_sk)
    ON DELETE RESTRICT  -- Impedisce cancellazione date con vendite
    ON UPDATE CASCADE;  -- Propaga aggiornamenti (raro per SK)
```

### 5.5.2 Check Constraints

```sql
-- Verifica misure positive
ALTER TABLE main_dwh.fact_sales
    ADD CONSTRAINT chk_fs_prices_positive
    CHECK (sale_price >= 0 AND unit_cost >= 0);

-- Verifica coerenza date SCD
ALTER TABLE main_dwh.dim_prodotto
    ADD CONSTRAINT chk_prod_scd_dates
    CHECK (effective_date <= expiration_date);
```

---

## 5.6 Gestione SCD Type 2

### 5.6.1 Pattern di Query per SCD Type 2

**Lettura versione corrente**:
```sql
SELECT *
FROM main_dwh.dim_prodotto
WHERE product_id = 123
  AND is_current = TRUE;
```

**Lettura versione storica (a una certa data)**:
```sql
SELECT *
FROM main_dwh.dim_prodotto
WHERE product_id = 123
  AND '2024-02-15' BETWEEN effective_date AND expiration_date;
```

**Storico completo di un prodotto**:
```sql
SELECT
    product_sk,
    product_name,
    cex_sell_price,
    effective_date,
    expiration_date,
    is_current
FROM main_dwh.dim_prodotto
WHERE product_id = 123
ORDER BY effective_date;
```

### 5.6.2 Procedura di Aggiornamento SCD Type 2

```sql
-- Step 1: Chiudi la riga corrente
UPDATE main_dwh.dim_prodotto
SET
    expiration_date = CURRENT_DATE - INTERVAL 1 DAY,
    is_current = FALSE,
    updated_at = CURRENT_TIMESTAMP
WHERE product_id = 123
  AND is_current = TRUE;

-- Step 2: Inserisci nuova versione
INSERT INTO main_dwh.dim_prodotto (
    product_id, product_name, category_id, category_name,
    cex_sell_price, effective_date, expiration_date, is_current
)
VALUES (
    123, 'FIFA 24 PS5', 1, 'PS5 Software',
    28.00, CURRENT_DATE, DATE '9999-12-31', TRUE
);
```

---

## 5.7 Cardinalità e Stime di Crescita

### 5.7.1 Tabella di Cardinalità

| Tabella | Righe Iniziali | Crescita/Anno | Crescita/Mese | Note |
|---------|----------------|---------------|---------------|------|
| `dim_tempo` | 2.922 | 365 | 30 | Pre-popolata 2020-2027 |
| `dim_prodotto` | 1.200 | +200 | +15 | Include versioni SCD |
| `dim_piattaforma` | 10 | +1 | 0 | Stabile |
| `dim_geografia` | 200 | +50 | +4 | Nuove città |
| `fact_sales` | 50.000 | +100.000 | +8.000 | ~300 vendite/giorno |
| `fact_purchases` | 40.000 | +80.000 | +6.500 | ~250 acquisti/giorno |

### 5.7.2 Stima Spazio Disco

```
Dimensioni: ~5 MB
Fatti (anno 1): ~50 MB
Fatti (anno 5): ~250 MB
Totale DWH (5 anni): ~300 MB
```

**Conclusione**: Volume gestibile, non servono strategie di partizionamento.

---

## 5.8 Confronto Schema Logico vs Schema ODS

| Aspetto | ODS (3NF) | DWH (Star Schema) |
|---------|-----------|-------------------|
| **Normalizzazione** | Terza Forma Normale | Denormalizzato |
| **Join per Query** | Multipli (5-8 tabelle) | Pochi (2-3 tabelle) |
| **Ridondanza** | Minima | Elevata (es. category_name ripetuto) |
| **Performance** | Ottimizzata per OLTP | Ottimizzata per OLAP |
| **Manutenzione** | Complessa (cascading update) | Semplice (dimensioni stabili) |
| **Storicizzazione** | Via trigger/audit table | SCD Type 2 integrato |
| **Uso** | ETL intermedio | Query analitiche finali |

---

## 5.9 Query Pattern Ottimizzati

### 5.9.1 Query su Singola Fact (Performance Ottimale)

```sql
-- Vendite per categoria e mese (2 join)
SELECT
    t.year, t.month_name,
    p.category_name,
    SUM(f.sale_price) AS revenue,
    SUM(f.net_profit) AS profit
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
WHERE t.year = 2024
GROUP BY t.year, t.month_name, t.month_number, p.category_name
ORDER BY t.month_number, revenue DESC;
```

**Performance**: ~100ms su 100K righe

### 5.9.2 Drill-Across Query (Conformed Dimensions)

```sql
-- Comparazione vendite vs acquisti per prodotto
WITH vendite AS (
    SELECT p.product_id, p.product_name, SUM(f.net_profit) AS profit
    FROM main_dwh.fact_sales f
    JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
    WHERE p.is_current = TRUE
    GROUP BY p.product_id, p.product_name
),
acquisti AS (
    SELECT p.product_id, SUM(f.unit_price) AS costo
    FROM main_dwh.fact_purchases f
    JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
    WHERE p.is_current = TRUE
    GROUP BY p.product_id
)
SELECT v.product_name, a.costo, v.profit
FROM vendite v
JOIN acquisti a ON v.product_id = a.product_id;
```

**Performance**: ~200ms su 100K righe

---

## 5.10 Riepilogo Scelte Progettuali

| Decisione | Motivazione |
|-----------|-------------|
| **Star Schema** | Performance query, semplicità per business user |
| **Denormalizzazione** | Categorie piccole (~10), non giustifica snowflake |
| **SCD Type 2** | Predisposto su dim_prodotto per tracciare variazioni prezzi CEX (struttura presente, attivazione via dbt snapshots in produzione) |
| **Role-Playing Dimension** | Riutilizzo dim_tempo per purchase/arrival date |
| **Degenerate Dimensions** | sale_id, order_number non meritano tabelle separate |
| **Misure Pre-Calcolate** | net_profit, gross_profit per evitare calcoli runtime |
| **Granularità Item-Level** | Massima flessibilità per drill-down analisi |
| **Conformed Dimensions** | Abilitano drill-across tra sales e purchases |
