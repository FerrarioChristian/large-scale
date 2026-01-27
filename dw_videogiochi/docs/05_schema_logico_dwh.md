# 5. Schema Logico Data Warehouse

## 5.1 Overview dello Star Schema

Lo schema logico del Data Warehouse segue il modello **Star Schema** con:

- **2 Fact Tables**: `fact_sales` e `fact_purchases`
- **5 Dimension Tables**: `dim_tempo`, `dim_prodotto`, `dim_cliente`, `dim_piattaforma`, `dim_geografia`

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
│     DIM_PRODOTTO        │   │                        │   │    DIM_CLIENTE      │
├─────────────────────────┤   │    FACT_SALES          │   ├─────────────────────┤
│ PK product_sk           │◄──┤                        ├──►│ PK customer_sk      │
│    product_id           │   │ PK sale_line_sk        │   │    customer_id      │
│    product_name         │   │                        │   │    username         │
│    category_id          │   │ FK date_sk             │   │    email            │
│    category_name        │   │ FK product_sk          │   │    customer_segment │
│    sku                  │   │ FK customer_sk         │   │    first_purchase   │
│    shop_price           │   │ FK platform_sk         │   │    lifetime_value   │
│    cex_cash_price       │   │ FK geography_sk        │   │    total_orders     │
│    cex_sell_price       │   │                        │   │                     │
│ -- SCD Type 2 --        │   │ Degenerate Dims:       │   │ -- SCD Type 2 --    │
│    effective_date       │   │    sale_id             │   │    effective_date   │
│    expiration_date      │   │    sale_item_id        │   │    expiration_date  │
│    is_current           │   │                        │   │    is_current       │
└─────────────────────────┘   │ Misure:                │   └─────────────────────┘
                              │    sale_price          │
                              │    unit_cost           │
┌─────────────────────────┐   │    gross_profit        │   ┌─────────────────────┐
│   DIM_PIATTAFORMA       │   │    fees                │   │   DIM_GEOGRAFIA     │
├─────────────────────────┤   │    packaging_cost      │   ├─────────────────────┤
│ PK platform_sk          │◄──┤    shipping_cost       ├──►│ PK geography_sk     │
│    platform_id          │   │    net_profit          │   │    country_code     │
│    platform_name        │   │    quantity            │   │    country_name     │
│    platform_type        │   │    days_in_inventory   │   │    city             │
│    commission_rate      │   │                        │   │    postal_code      │
└─────────────────────────┘   └────────────────────────┘   │    shipping_zone    │
                                                            └─────────────────────┘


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
                              │ FK supplier_geo_sk     │
                              │                        │
┌─────────────────────────┐   │ Degenerate Dims:       │
│   DIM_GEOGRAFIA         │   │    purchase_id         │
│   (stessa tabella)      │◄──┤    item_id             │
└─────────────────────────┘   │    order_number        │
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
    full_date           DATE NOT NULL UNIQUE,

    -- Attributi Giorno
    day_of_week         SMALLINT NOT NULL,          -- 0=Domenica, 6=Sabato
    day_name            VARCHAR(15) NOT NULL,       -- Lunedì, Martedì, ...
    day_of_month        SMALLINT NOT NULL,          -- 1-31
    day_of_year         SMALLINT NOT NULL,          -- 1-366

    -- Attributi Settimana
    week_of_year        SMALLINT NOT NULL,          -- 1-53

    -- Attributi Mese
    month_number        SMALLINT NOT NULL,          -- 1-12
    month_name          VARCHAR(15) NOT NULL,       -- Gennaio, Febbraio, ...
    month_abbr          VARCHAR(3) NOT NULL,        -- Gen, Feb, ...

    -- Attributi Trimestre
    quarter             SMALLINT NOT NULL,          -- 1-4
    quarter_name        VARCHAR(10) NOT NULL,       -- Q1, Q2, Q3, Q4

    -- Attributi Anno
    year                SMALLINT NOT NULL,          -- 2020-2027

    -- Flag Speciali
    is_weekend          BOOLEAN NOT NULL,           -- TRUE se sabato/domenica
    is_holiday          BOOLEAN NOT NULL,           -- TRUE se festivo
    is_working_day      BOOLEAN NOT NULL,           -- TRUE se lavorativo

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indici per performance
CREATE INDEX idx_dim_tempo_year_month ON main_dwh.dim_tempo(year, month_number);
CREATE INDEX idx_dim_tempo_quarter ON main_dwh.dim_tempo(year, quarter);
CREATE INDEX idx_dim_tempo_full_date ON main_dwh.dim_tempo(full_date);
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
    product_sk          SERIAL PRIMARY KEY,

    -- Business Key
    product_id          INTEGER NOT NULL,

    -- Attributi Prodotto
    product_name        VARCHAR(255) NOT NULL,
    sku                 VARCHAR(50),

    -- Categoria (denormalizzata - Star Schema)
    category_id         INTEGER NOT NULL,
    category_name       VARCHAR(100) NOT NULL,

    -- Prezzi Riferimento
    shop_price          DECIMAL(10,2),              -- Nostro prezzo vendita "ufficiale"
    cex_cash_price      DECIMAL(10,2),              -- Prezzo ritiro CEX
    cex_sell_price      DECIMAL(10,2),              -- Prezzo vendita CEX

    -- SCD Type 2 Fields
    effective_date      DATE NOT NULL,
    expiration_date     DATE NOT NULL,
    is_current          BOOLEAN NOT NULL DEFAULT TRUE,

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indici per performance
CREATE INDEX idx_dim_prodotto_id_current ON main_dwh.dim_prodotto(product_id, is_current);
CREATE INDEX idx_dim_prodotto_category ON main_dwh.dim_prodotto(category_name);
CREATE INDEX idx_dim_prodotto_effective ON main_dwh.dim_prodotto(effective_date, expiration_date);

-- Constraint: solo una versione current per product_id
CREATE UNIQUE INDEX idx_dim_prodotto_current_unique
    ON main_dwh.dim_prodotto(product_id)
    WHERE is_current = TRUE;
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

### 5.2.3 DIM_CLIENTE (SCD Type 2)

```sql
CREATE TABLE main_dwh.dim_cliente (
    -- Surrogate Key
    customer_sk         SERIAL PRIMARY KEY,

    -- Business Key
    customer_id         INTEGER NOT NULL,

    -- Attributi Anagrafici
    username            VARCHAR(100) NOT NULL,
    email               VARCHAR(255),
    phone               VARCHAR(50),
    source_platform     VARCHAR(50),                -- Prima piattaforma di registrazione

    -- Segmentazione
    customer_segment    VARCHAR(20) NOT NULL,       -- NEW, RETURNING, VIP
    first_purchase_date DATE,
    lifetime_value      DECIMAL(12,2) DEFAULT 0,    -- Totale speso
    total_orders        INTEGER DEFAULT 0,
    avg_order_value     DECIMAL(10,2) DEFAULT 0,

    -- SCD Type 2 Fields
    effective_date      DATE NOT NULL,
    expiration_date     DATE NOT NULL,
    is_current          BOOLEAN NOT NULL DEFAULT TRUE,

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indici
CREATE INDEX idx_dim_cliente_id_current ON main_dwh.dim_cliente(customer_id, is_current);
CREATE INDEX idx_dim_cliente_segment ON main_dwh.dim_cliente(customer_segment);
CREATE INDEX idx_dim_cliente_ltv ON main_dwh.dim_cliente(lifetime_value DESC);

CREATE UNIQUE INDEX idx_dim_cliente_current_unique
    ON main_dwh.dim_cliente(customer_id)
    WHERE is_current = TRUE;
```

**Cardinalità stimata**: ~500 clienti × 1.2 versioni = ~600 righe

**Regole di Segmentazione**:
```sql
customer_segment =
    CASE
        WHEN total_orders = 0 THEN 'NEW'
        WHEN total_orders < 10 AND lifetime_value < 500 THEN 'RETURNING'
        WHEN total_orders >= 10 OR lifetime_value >= 500 THEN 'VIP'
    END
```

**SCD Type 2 - Esempio**:
```
customer_sk | customer_id | username    | segment   | lifetime_value | total_orders | is_current
------------+-------------+-------------+-----------+----------------+--------------+-----------
201         | 1           | mario_rossi | NEW       | 0.00           | 0            | FALSE
202         | 1           | mario_rossi | RETURNING | 150.00         | 3            | FALSE
203         | 1           | mario_rossi | VIP       | 520.00         | 11           | TRUE
```

---

### 5.2.4 DIM_PIATTAFORMA

```sql
CREATE TABLE main_dwh.dim_piattaforma (
    -- Surrogate Key
    platform_sk         SERIAL PRIMARY KEY,

    -- Business Key
    platform_id         INTEGER NOT NULL UNIQUE,

    -- Attributi Piattaforma
    platform_name       VARCHAR(50) NOT NULL,
    platform_type       VARCHAR(20) NOT NULL,       -- MARKETPLACE, DIRECT, STORE

    -- Metriche Platform
    commission_rate     DECIMAL(5,4),               -- Es. 0.1200 = 12%
    avg_shipping_days   INTEGER,

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

-- Indici
CREATE INDEX idx_dim_piattaforma_type ON main_dwh.dim_piattaforma(platform_type);
```

**Cardinalità stimata**: ~10 righe (poche piattaforme)

**Esempio dati**:
```
platform_sk | platform_id | platform_name | platform_type | commission_rate
------------+-------------+---------------+---------------+----------------
1           | 1           | Vinted        | MARKETPLACE   | 0.0500
2           | 2           | eBay          | MARKETPLACE   | 0.1300
3           | 3           | Subito        | DIRECT        | 0.0000
```

**Note**: Dimensione piccola, no SCD necessario (cambiamenti rari)

---

### 5.2.5 DIM_GEOGRAFIA

```sql
CREATE TABLE main_dwh.dim_geografia (
    -- Surrogate Key
    geography_sk        SERIAL PRIMARY KEY,

    -- Attributi Geografia (denormalizzati - Star Schema)
    country_code        CHAR(2) NOT NULL,
    country_name        VARCHAR(100) NOT NULL,
    city                VARCHAR(100),
    postal_code         VARCHAR(20),

    -- Zona Spedizione (denormalizzata)
    shipping_zone       VARCHAR(20) NOT NULL,       -- NAZIONALE, EU, EXTRA_EU

    -- Metriche Zone
    avg_shipping_cost   DECIMAL(10,2),
    avg_delivery_days   INTEGER,

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- Constraint
    UNIQUE(country_code, city, postal_code)
);

-- Indici
CREATE INDEX idx_dim_geografia_country ON main_dwh.dim_geografia(country_code);
CREATE INDEX idx_dim_geografia_zone ON main_dwh.dim_geografia(shipping_zone);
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
1            | IT           | Italia       | Milano  | NAZIONALE
2            | IT           | Italia       | Roma    | NAZIONALE
3            | FR           | Francia      | Parigi  | EU
4            | US           | Stati Uniti  | NULL    | EXTRA_EU
```

---

## 5.3 DDL Fact Tables

### 5.3.1 FACT_SALES

```sql
CREATE TABLE main_dwh.fact_sales (
    -- Surrogate Key
    sale_line_sk        BIGSERIAL PRIMARY KEY,

    -- Foreign Keys to Dimensions
    date_sk             INTEGER NOT NULL,
    product_sk          INTEGER NOT NULL,
    customer_sk         INTEGER NOT NULL,
    platform_sk         INTEGER NOT NULL,
    geography_sk        INTEGER NOT NULL,

    -- Degenerate Dimensions
    sale_id             INTEGER NOT NULL,
    sale_item_id        INTEGER NOT NULL,

    -- Misure Additive
    sale_price          DECIMAL(10,2) NOT NULL,
    unit_cost           DECIMAL(10,2) NOT NULL,
    gross_profit        DECIMAL(10,2) NOT NULL,     -- sale_price - unit_cost
    fees                DECIMAL(10,2) NOT NULL,     -- Commissioni allocate
    packaging_cost      DECIMAL(10,2) NOT NULL,     -- Costo packaging allocato
    shipping_cost       DECIMAL(10,2) NOT NULL,     -- Costo spedizione allocato
    net_profit          DECIMAL(10,2) NOT NULL,     -- Profitto finale
    quantity            INTEGER NOT NULL DEFAULT 1,  -- Sempre 1 (granularità item)

    -- Misure Semi-Additive
    days_in_inventory   INTEGER,                     -- Giorni giacenza magazzino

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- Foreign Key Constraints
    CONSTRAINT fk_fs_date FOREIGN KEY (date_sk)
        REFERENCES main_dwh.dim_tempo(date_sk),
    CONSTRAINT fk_fs_product FOREIGN KEY (product_sk)
        REFERENCES main_dwh.dim_prodotto(product_sk),
    CONSTRAINT fk_fs_customer FOREIGN KEY (customer_sk)
        REFERENCES main_dwh.dim_cliente(customer_sk),
    CONSTRAINT fk_fs_platform FOREIGN KEY (platform_sk)
        REFERENCES main_dwh.dim_piattaforma(platform_sk),
    CONSTRAINT fk_fs_geography FOREIGN KEY (geography_sk)
        REFERENCES main_dwh.dim_geografia(geography_sk)
);

-- Indici per Performance
CREATE INDEX idx_fs_date ON main_dwh.fact_sales(date_sk);
CREATE INDEX idx_fs_product ON main_dwh.fact_sales(product_sk);
CREATE INDEX idx_fs_customer ON main_dwh.fact_sales(customer_sk);
CREATE INDEX idx_fs_platform ON main_dwh.fact_sales(platform_sk);
CREATE INDEX idx_fs_geography ON main_dwh.fact_sales(geography_sk);

-- Indici Composti per Query Comuni
CREATE INDEX idx_fs_date_product ON main_dwh.fact_sales(date_sk, product_sk);
CREATE INDEX idx_fs_date_platform ON main_dwh.fact_sales(date_sk, platform_sk);
CREATE INDEX idx_fs_platform_product ON main_dwh.fact_sales(platform_sk, product_sk);
```

**Cardinalità stimata**: ~100.000 righe/anno

**Granularità**: 1 riga = 1 item venduto

**Formula Misure Calcolate**:
```sql
-- Allocazione costi proporzionale al numero di item nella vendita
fees_allocati = sale.fees / COUNT(items_in_sale)
packaging_allocato = sale.packaging_cost / COUNT(items_in_sale)
shipping_allocato = shipping.price / COUNT(items_in_sale)

-- Profitto netto
net_profit = sale_price - unit_cost - fees - packaging_cost - shipping_cost

-- Giorni giacenza
days_in_inventory = DATEDIFF('day', purchase_date, sale_date)
```

---

### 5.3.2 FACT_PURCHASES

```sql
CREATE TABLE main_dwh.fact_purchases (
    -- Surrogate Key
    purchase_line_sk    BIGSERIAL PRIMARY KEY,

    -- Foreign Keys to Dimensions (Role-Playing Time Dimension)
    purchase_date_sk    INTEGER NOT NULL,
    arrival_date_sk     INTEGER,                     -- Nullable (può non essere arrivato)
    product_sk          INTEGER NOT NULL,
    platform_sk         INTEGER NOT NULL,
    supplier_geo_sk     INTEGER,                     -- Geografia fornitore

    -- Degenerate Dimensions
    purchase_id         INTEGER NOT NULL,
    item_id             INTEGER NOT NULL,
    order_number        VARCHAR(100) NOT NULL,

    -- Misure Additive
    unit_price          DECIMAL(10,2) NOT NULL,
    quantity            INTEGER NOT NULL DEFAULT 1,

    -- Misure Semi-Additive
    days_to_arrival     INTEGER,                     -- Giorni dalla data acquisto
    arrival_delay       INTEGER,                     -- Ritardo vs atteso

    -- Attributi Snapshot
    purchase_status     VARCHAR(20) NOT NULL,        -- INCOMING, ARRIVED, CANCELED
    item_status         VARCHAR(20) NOT NULL,        -- INCOMING, IN_STOCK, SOLD, REFUNDED

    -- Audit
    created_at          TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    -- Foreign Key Constraints
    CONSTRAINT fk_fp_purchase_date FOREIGN KEY (purchase_date_sk)
        REFERENCES main_dwh.dim_tempo(date_sk),
    CONSTRAINT fk_fp_arrival_date FOREIGN KEY (arrival_date_sk)
        REFERENCES main_dwh.dim_tempo(date_sk),
    CONSTRAINT fk_fp_product FOREIGN KEY (product_sk)
        REFERENCES main_dwh.dim_prodotto(product_sk),
    CONSTRAINT fk_fp_platform FOREIGN KEY (platform_sk)
        REFERENCES main_dwh.dim_piattaforma(platform_sk),
    CONSTRAINT fk_fp_geography FOREIGN KEY (supplier_geo_sk)
        REFERENCES main_dwh.dim_geografia(geography_sk)
);

-- Indici
CREATE INDEX idx_fp_purchase_date ON main_dwh.fact_purchases(purchase_date_sk);
CREATE INDEX idx_fp_arrival_date ON main_dwh.fact_purchases(arrival_date_sk);
CREATE INDEX idx_fp_product ON main_dwh.fact_purchases(product_sk);
CREATE INDEX idx_fp_platform ON main_dwh.fact_purchases(platform_sk);
CREATE INDEX idx_fp_status ON main_dwh.fact_purchases(item_status);

-- Indici Composti
CREATE INDEX idx_fp_date_product ON main_dwh.fact_purchases(purchase_date_sk, product_sk);
CREATE INDEX idx_fp_date_platform ON main_dwh.fact_purchases(purchase_date_sk, platform_sk);
```

**Cardinalità stimata**: ~80.000 righe/anno

**Granularità**: 1 riga = 1 item acquistato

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

-- Verifica segmenti validi
ALTER TABLE main_dwh.dim_cliente
    ADD CONSTRAINT chk_customer_segment
    CHECK (customer_segment IN ('NEW', 'RETURNING', 'VIP'));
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
| `dim_cliente` | 600 | +300 | +25 | Include versioni SCD |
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
| **SCD Type 2** | Tracciare evoluzione prezzi e segmenti cliente |
| **Role-Playing Dimension** | Riutilizzo dim_tempo per purchase/arrival date |
| **Degenerate Dimensions** | sale_id, order_number non meritano tabelle separate |
| **Misure Pre-Calcolate** | net_profit, gross_profit per evitare calcoli runtime |
| **Granularità Item-Level** | Massima flessibilità per drill-down analisi |
| **Conformed Dimensions** | Abilitano drill-across tra sales e purchases |
