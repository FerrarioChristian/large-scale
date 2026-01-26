# Progetto Data Warehouse - Gestione Videogiochi Usati

## Indice

1. [Overview del Progetto](#1-overview-del-progetto)
2. [Sorgenti Dati (Artificiali)](#2-sorgenti-dati-artificiali)
3. [Schema Riconciliato (ODS)](#3-schema-riconciliato-ods)
4. [ETL #1: Sorgenti → Schema Riconciliato](#4-etl-1-sorgenti--schema-riconciliato)
5. [Progettazione Concettuale DW](#5-progettazione-concettuale-dw)
6. [Star Schema vs Snowflake Schema](#6-star-schema-vs-snowflake-schema)
7. [Schema Logico DW](#7-schema-logico-dw)
8. [ETL #2: Schema Riconciliato → DW](#8-etl-2-schema-riconciliato--dw)
9. [Glossario dei Requisiti](#9-glossario-dei-requisiti)
10. [Analisi e Query](#10-analisi-e-query)

---

## 1. Overview del Progetto

### 1.1 Architettura Generale

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                      ARCHITETTURA DATA WAREHOUSE (ELT)                          │
│                           DuckDB + dbt                                          │
└─────────────────────────────────────────────────────────────────────────────────┘

  SORGENTI                 LOAD (DuckDB)          TRANSFORM (dbt)

┌──────────────┐                              ┌─────────────────────────────────┐
│ PostgreSQL   │──┐       ┌──────────────┐    │  models/                        │
│ (Operazionale)│  │      │              │    │                                 │
│ - Products   │  │       │   DuckDB     │    │  staging/        ods/      dwh/ │
│ - Categories │  │       │              │    │  stg_vinted  →  sale    → fact_ │
│ - Platforms  │  │       │  ┌────────┐  │    │  stg_ebay    →  purchase   sales│
│ - Customers  │  ├──────►│  │ raw_*  │  │───►│  stg_products→  product → dim_* │
│ - CEX Data   │  │       │  └────────┘  │dbt │  stg_cex     →  customer        │
└──────────────┘  │       │              │    │               →  platform        │
                  │       │  (Warehouse) │    │               →  geography       │
┌──────────────┐  │       │              │    │                                 │
│ Vinted API   │──┤       └──────────────┘    │  (3NF)           (Star Schema)  │
│ (JSON)       │  │                           └─────────────────────────────────┘
└──────────────┘  │
                  │
┌──────────────┐  │
│ eBay Export  │──┤
│ (CSV)        │  │
└──────────────┘  │
                  │
┌──────────────┐  │
│ Shopify      │──┘
│ (da PostgreSQL)│
└──────────────┘
```

### 1.2 Stack Tecnologico

| Componente | Tecnologia | Ruolo |
|------------|------------|-------|
| **Warehouse** | DuckDB | Database analitico embedded, legge direttamente da PostgreSQL/JSON/CSV |
| **Trasformazioni** | dbt (data build tool) | Modelli SQL per staging → ODS → DWH |
| **Orchestrazione** | dbt CLI | Esecuzione pipeline ELT |
| **Versionamento** | Git | Versioning dei modelli dbt |

### 1.3 Approccio Metodologico

**Metodologia: Kimball (Bottom-Up)**

| Aspetto | Kimball | Inmon |
|---------|---------|-------|
| Approccio | Parte dai requisiti di analisi | Parte dal modello enterprise |
| Schema DW | Star/Snowflake direttamente | 3NF centralizzato, poi data mart |
| Tempo | Risultati incrementali | Richiede modello completo prima |

**Motivazione scelta Kimball:**
- Requisiti di analisi già definiti (Sales, Purchases)
- 4 sorgenti con overlap gestibile
- Dimensioni naturalmente conformi (Prodotto, Tempo, Piattaforma)
- Adatto a progetto con scope definito

---

## 2. Sorgenti Dati

Le sorgenti provengono da 4 canali diversi: API esterne, export manuali e database operazionale.

### 2.1 Sorgente: VINTED

**File: `vinted_sales.json`**
```json
{
  "transactions": [
    {
      "transaction_id": 123456789,
      "conversation_id": 987654321,
      "transaction_date": "2024-03-15T14:30:00Z",
      "status": "completed",
      "buyer": {
        "user_id": 111222333,
        "username": "mario_rossi",
        "country_code": "IT",
        "city": "Milano",
        "feedback_score": 4.8
      },
      "items": [
        {
          "item_id": 555666777,
          "title": "FIFA 24 PS5",
          "price": 45.00,
          "currency": "EUR"
        }
      ],
      "shipping": {
        "tracking_code": "BRT123456789",
        "carrier": "BRT",
        "price": 0.00,
        "destination_country": "IT",
        "destination_city": "Roma"
      },
      "fees": {
        "marketplace_fee": 2.25,
        "service_fee": 0.70
      },
      "total_amount": 45.00,
      "seller_payout": 42.05
    }
  ]
}
```

**File: `vinted_purchases.json`**
```json
{
  "orders": [
    {
      "order_id": 111222333,
      "transaction_id": 444555666,
      "order_date": "2024-03-10T10:00:00Z",
      "status": "delivered",
      "seller": {
        "user_id": 777888999,
        "username": "game_seller",
        "country_code": "DE",
        "city": "Berlin"
      },
      "items": [
        {
          "item_id": 888999000,
          "title": "The Legend of Zelda TOTK Switch",
          "price": 35.00,
          "currency": "EUR"
        }
      ],
      "shipping": {
        "tracking_code": "DHL987654321",
        "carrier": "DHL",
        "expected_delivery": "2024-03-15",
        "actual_delivery": "2024-03-14"
      },
      "total_paid": 38.50
    }
  ]
}
```

### 2.2 Sorgente: CEX

**File: `cex_products.csv`**
```csv
box_id,box_name,category_id,category_name,platform,cash_price,exchange_price,sell_price,image_url,last_updated
5060020476792,"FIFA 24 PS5",1094,"PS5 Software","PS5",18.00,22.00,30.00,"https://...",2024-03-20
5060016747011,"Zelda TOTK Switch",1037,"Switch Software","Switch",25.00,30.00,40.00,"https://...",2024-03-20
```

**File: `cex_prices_history.csv`**
```csv
box_id,cash_price,exchange_price,sell_price,recorded_at
5060020476792,18.00,22.00,30.00,2024-03-20
5060020476792,20.00,24.00,32.00,2024-03-15
5060020476792,22.00,26.00,35.00,2024-03-10
```

### 2.3 Sorgente: EBAY

**File: `ebay_orders.json`**
```json
{
  "orders": [
    {
      "order_id": "12-34567-89012",
      "legacy_order_id": "123456789012",
      "creation_date": "2024-03-18T16:45:00Z",
      "order_status": "COMPLETED",
      "buyer": {
        "username": "ebay_buyer_123",
        "email": "buyer@email.com",
        "shipping_address": {
          "country_code": "FR",
          "city": "Paris",
          "postal_code": "75001"
        }
      },
      "line_items": [
        {
          "line_item_id": "9876543210",
          "title": "God of War Ragnarok PS5",
          "sku": "GOW-RAG-PS5",
          "quantity": 1,
          "price": {
            "value": 40.00,
            "currency": "EUR"
          }
        }
      ],
      "pricing_summary": {
        "subtotal": 40.00,
        "shipping_cost": 8.50,
        "ebay_fee": 5.20,
        "total": 48.50
      },
      "fulfillment": {
        "tracking_number": "LX123456789FR",
        "carrier": "La Poste",
        "ship_date": "2024-03-19",
        "delivery_date": "2024-03-22"
      }
    }
  ]
}
```

### 2.4 Sorgente: SHOPIFY

**File: `shopify_orders.json`**
```json
{
  "orders": [
    {
      "id": 5678901234,
      "order_number": "#1001",
      "created_at": "2024-03-20T09:30:00Z",
      "financial_status": "paid",
      "fulfillment_status": "fulfilled",
      "customer": {
        "id": 1234567890,
        "email": "cliente@email.com",
        "first_name": "Marco",
        "last_name": "Bianchi",
        "phone": "+39123456789"
      },
      "shipping_address": {
        "country_code": "IT",
        "city": "Torino",
        "zip": "10100",
        "address1": "Via Roma 1"
      },
      "line_items": [
        {
          "id": 11111222223,
          "product_id": 7777888899,
          "variant_id": 44445555666,
          "title": "Super Mario Wonder Switch",
          "sku": "SMW-SWITCH-EU",
          "quantity": 1,
          "price": "42.00"
        }
      ],
      "total_price": "47.90",
      "subtotal_price": "42.00",
      "total_shipping_price": "5.90",
      "total_tax": "0.00",
      "shipping_lines": [
        {
          "title": "Spedizione Standard",
          "price": "5.90",
          "carrier_identifier": "poste_italiane"
        }
      ],
      "transactions": [
        {
          "kind": "sale",
          "status": "success",
          "gateway": "stripe",
          "amount": "47.90"
        }
      ]
    }
  ]
}
```

### 2.5 Sorgenti Master Data (da PostgreSQL Operazionale)

Queste sorgenti vengono estratte direttamente dal database operazionale PostgreSQL tramite DuckDB.

**Tabella: products (da ProductModel + Category)**
```
product_id | product_name              | category_id | category_name    | cex_box_id
-----------+---------------------------+-------------+------------------+---------------
1          | FIFA 24 PS5               | 1           | PS5 Software     | 5060020476792
2          | Zelda TOTK Switch         | 2           | Switch Software  | 5060016747011
3          | God of War Ragnarok PS5   | 1           | PS5 Software     | 5060020476800
```

**Tabella: categories (da Category)**
```
category_id | category_name
------------+------------------
1           | PS5 Software
2           | Switch Software
3           | PS4 Software
4           | Xbox Software
```

**Tabella: platforms (da Platform)**
```
platform_id | platform_name | platform_type
------------+---------------+--------------
1           | Vinted        | MARKETPLACE
2           | eBay          | MARKETPLACE
3           | Shopify       | STORE
4           | Wallapop      | MARKETPLACE
```

**Tabella: customers (da Customer)**
```
customer_id | username      | email              | phone
------------+---------------+--------------------+------------
1           | mario_rossi   | mario@email.com    | +39123456789
2           | buyer_123     | buyer@email.com    | NULL
```

### 2.6 Riepilogo Sorgenti

| # | Sorgente | Tipo | Formato | Provenienza |
|---|----------|------|---------|-------------|
| 1 | vinted_sales | Transazionale | JSON | API Vinted |
| 2 | vinted_purchases | Transazionale | JSON | API Vinted |
| 3 | ebay_orders | Transazionale | CSV | Export eBay Seller Hub |
| 4 | shopify_orders | Transazionale | PostgreSQL | DB Operazionale |
| 5 | cex_products | Master Data | PostgreSQL | DB Operazionale |
| 6 | cex_prices | Storico | PostgreSQL | DB Operazionale |
| 7 | products | Master Data | PostgreSQL | DB Operazionale |
| 8 | categories | Master Data | PostgreSQL | DB Operazionale |
| 9 | platforms | Master Data | PostgreSQL | DB Operazionale |
| 10 | customers | Master Data | PostgreSQL | DB Operazionale |

#### Tipologie di Dati Sorgente

| Tipo | Definizione | Caratteristiche | Esempio |
|------|-------------|-----------------|---------|
| **Transazionale** | Dati che registrano eventi/operazioni nel tempo | Ogni riga = un'azione avvenuta; crescono continuamente; hanno timestamp | Vendite, Acquisti, Ordini |
| **Master Data** | Dati anagrafici/di riferimento | Descrivono entità stabili; cambiano raramente; fonte di verità | Catalogo prodotti, Categorie |
| **Storico** | Dati che tracciano l'evoluzione temporale di attributi | Permettono analisi temporali; snapshot periodici; utili per trend | Storico prezzi CEX |

### 2.7 Struttura Progetto dbt

```
dw_videogiochi/
├── dbt_project.yml
├── profiles.yml                 # Configurazione connessione DuckDB
│
├── models/
│   ├── staging/                 # Layer 1: Raw → Staging (pulizia base)
│   │   ├── _staging.yml         # Schema e test
│   │   ├── stg_vinted_sales.sql
│   │   ├── stg_vinted_purchases.sql
│   │   ├── stg_ebay_orders.sql
│   │   ├── stg_shopify_orders.sql
│   │   ├── stg_products.sql
│   │   ├── stg_categories.sql
│   │   ├── stg_platforms.sql
│   │   ├── stg_customers.sql
│   │   ├── stg_cex_products.sql
│   │   └── stg_cex_prices.sql
│   │
│   ├── ods/                     # Layer 2: Schema Riconciliato (3NF)
│   │   ├── _ods.yml
│   │   ├── category.sql
│   │   ├── product.sql
│   │   ├── platform.sql
│   │   ├── customer.sql
│   │   ├── geography.sql
│   │   ├── purchase.sql
│   │   ├── purchase_item.sql
│   │   ├── sale.sql
│   │   ├── sale_item.sql
│   │   ├── shipping.sql
│   │   └── cex_price.sql
│   │
│   └── dwh/                     # Layer 3: Data Warehouse (Star Schema)
│       ├── _dwh.yml
│       ├── dim_tempo.sql
│       ├── dim_prodotto.sql
│       ├── dim_cliente.sql
│       ├── dim_piattaforma.sql
│       ├── dim_geografia.sql
│       ├── fact_sales.sql
│       └── fact_purchases.sql
│
├── seeds/                       # Dati statici
│   ├── exchange_rates.csv
│   └── country_codes.csv
│
├── macros/                      # Funzioni riutilizzabili
│   ├── parse_date.sql
│   └── convert_currency.sql
│
└── tests/                       # Test custom
    └── assert_positive_prices.sql
```

---

## 3. Schema Riconciliato (ODS)

Lo schema riconciliato è in **Terza Forma Normale (3NF)** e integra tutte le sorgenti.

### 3.1 Diagramma ER

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                         SCHEMA RICONCILIATO (ODS - 3NF)                         │
└─────────────────────────────────────────────────────────────────────────────────┘

┌─────────────┐       ┌─────────────┐       ┌─────────────┐
│  PLATFORM   │       │  CATEGORY   │       │  CUSTOMER   │
├─────────────┤       ├─────────────┤       ├─────────────┤
│PK platform_id│      │PK category_id│      │PK customer_id│
│   name      │       │   name      │       │   username  │
│   type      │       └──────┬──────┘       │   email     │
└──────┬──────┘              │              │   phone     │
       │              ┌──────▼──────┐       │   source    │
       │              │   PRODUCT   │       └──────┬──────┘
       │              ├─────────────┤              │
       │              │PK product_id│              │
       │              │   name      │              │
       │              │FK category_id│             │
       │              │   sku       │              │
       │              │   cex_box_id│              │
       │              └──────┬──────┘              │
       │                     │                     │
       │         ┌───────────┴───────────┐        │
       │         │                       │        │
       │  ┌──────▼──────┐         ┌──────▼──────┐ │
       │  │   PURCHASE  │         │    SALE     │ │
       │  ├─────────────┤         ├─────────────┤ │
       └─►│FK platform_id│        │FK platform_id│◄┘
          │PK purchase_id│        │PK sale_id   │
          │   order_num │         │FK customer_id├─┘
          │   date      │         │   date      │
          │   total     │         │   total     │
          │   status    │         │   fees      │
          │FK source_geo│         │   packaging │
          └──────┬──────┘         └──────┬──────┘
                 │                       │
          ┌──────▼──────┐         ┌──────▼──────┐
          │PURCHASE_ITEM│         │  SALE_ITEM  │
          ├─────────────┤         ├─────────────┤
          │PK item_id   │         │PK sale_item_id│
          │FK purchase_id│        │FK sale_id   │
          │FK product_id│◄────────│FK item_id   │
          │   unit_price│         │   sale_price│
          │   status    │         └─────────────┘
          └─────────────┘
                                  ┌─────────────┐
          ┌─────────────┐         │  SHIPPING   │
          │ CEX_PRICE   │         ├─────────────┤
          ├─────────────┤         │PK shipping_id│
          │PK price_id  │         │FK sale_id   │
          │FK product_id│         │   tracking  │
          │   cash_price│         │   carrier   │
          │   sell_price│         │FK dest_geo_id│
          │   date      │         │   price     │
          └─────────────┘         └─────────────┘

                                  ┌─────────────┐
                                  │  GEOGRAPHY  │
                                  ├─────────────┤
                                  │PK geo_id    │
                                  │country_code │
                                  │country_name │
                                  │   city      │
                                  │   zone      │
                                  └─────────────┘
```

### 3.2 DDL Schema Riconciliato

```sql
-- ============================================
-- SCHEMA RICONCILIATO (ODS) - 3NF
-- ============================================

CREATE SCHEMA ods;

-- Tabelle Master

CREATE TABLE ods.platform (
    platform_id     SERIAL PRIMARY KEY,
    name            VARCHAR(50) NOT NULL UNIQUE,
    type            VARCHAR(20) NOT NULL,  -- MARKETPLACE, DIRECT, STORE
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ods.category (
    category_id     SERIAL PRIMARY KEY,
    name            VARCHAR(100) NOT NULL UNIQUE,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ods.product (
    product_id      SERIAL PRIMARY KEY,
    name            VARCHAR(255) NOT NULL,
    category_id     INTEGER NOT NULL REFERENCES ods.category(category_id),
    sku             VARCHAR(50),
    cex_box_id      VARCHAR(50) UNIQUE,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ods.customer (
    customer_id     SERIAL PRIMARY KEY,
    username        VARCHAR(100) NOT NULL,
    email           VARCHAR(255),
    phone           VARCHAR(50),
    source_platform VARCHAR(50),  -- Da quale piattaforma proviene
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(username, source_platform)
);

CREATE TABLE ods.geography (
    geo_id          SERIAL PRIMARY KEY,
    country_code    CHAR(2) NOT NULL,
    country_name    VARCHAR(100) NOT NULL,
    city            VARCHAR(100),
    postal_code     VARCHAR(20),
    shipping_zone   VARCHAR(20) NOT NULL,  -- NAZIONALE, EU, EXTRA_EU
    UNIQUE(country_code, city, postal_code)
);

-- Tabelle Transazionali

CREATE TABLE ods.purchase (
    purchase_id     SERIAL PRIMARY KEY,
    platform_id     INTEGER NOT NULL REFERENCES ods.platform(platform_id),
    order_number    VARCHAR(100) NOT NULL,
    purchase_date   TIMESTAMP NOT NULL,
    total_amount    DECIMAL(10,2) NOT NULL,
    status          VARCHAR(20) NOT NULL,
    tracking_code   VARCHAR(100),
    expected_arrival DATE,
    actual_arrival  DATE,
    source_geo_id   INTEGER REFERENCES ods.geography(geo_id),
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(platform_id, order_number)
);

CREATE TABLE ods.purchase_item (
    item_id         SERIAL PRIMARY KEY,
    purchase_id     INTEGER NOT NULL REFERENCES ods.purchase(purchase_id),
    product_id      INTEGER NOT NULL REFERENCES ods.product(product_id),
    unit_price      DECIMAL(10,2) NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'INCOMING',
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ods.sale (
    sale_id         SERIAL PRIMARY KEY,
    platform_id     INTEGER NOT NULL REFERENCES ods.platform(platform_id),
    customer_id     INTEGER REFERENCES ods.customer(customer_id),
    sale_date       TIMESTAMP NOT NULL,
    total_amount    DECIMAL(10,2) NOT NULL,
    fees            DECIMAL(10,2) DEFAULT 0,
    packaging_cost  DECIMAL(10,2) DEFAULT 0,
    sponsorship_cost DECIMAL(10,2) DEFAULT 0,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE ods.sale_item (
    sale_item_id    SERIAL PRIMARY KEY,
    sale_id         INTEGER NOT NULL REFERENCES ods.sale(sale_id),
    item_id         INTEGER NOT NULL REFERENCES ods.purchase_item(item_id),
    sale_price      DECIMAL(10,2) NOT NULL,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE(sale_id, item_id)
);

CREATE TABLE ods.shipping (
    shipping_id     SERIAL PRIMARY KEY,
    sale_id         INTEGER NOT NULL UNIQUE REFERENCES ods.sale(sale_id),
    tracking_code   VARCHAR(100),
    carrier         VARCHAR(50),
    dest_geo_id     INTEGER REFERENCES ods.geography(geo_id),
    price           DECIMAL(10,2) DEFAULT 0,
    shipped_at      TIMESTAMP,
    delivered_at    TIMESTAMP
);

CREATE TABLE ods.cex_price (
    price_id        SERIAL PRIMARY KEY,
    product_id      INTEGER NOT NULL REFERENCES ods.product(product_id),
    cash_price      DECIMAL(10,2) NOT NULL,
    exchange_price  DECIMAL(10,2) NOT NULL,
    sell_price      DECIMAL(10,2) NOT NULL,
    recorded_at     DATE NOT NULL,
    UNIQUE(product_id, recorded_at)
);

-- Indici per performance
CREATE INDEX idx_purchase_date ON ods.purchase(purchase_date);
CREATE INDEX idx_sale_date ON ods.sale(sale_date);
CREATE INDEX idx_item_status ON ods.purchase_item(status);
CREATE INDEX idx_product_category ON ods.product(category_id);
```

---

## 4. ELT #1: Sorgenti → Schema Riconciliato (dbt)

### 4.1 Overview del Processo

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                        ELT #1: SORGENTI → ODS (dbt)                             │
└─────────────────────────────────────────────────────────────────────────────────┘

EXTRACT/LOAD (DuckDB)              TRANSFORM (dbt models)
─────────────────────────────────────────────────────────────────────────────────

┌──────────────┐                   ┌─────────────────────────────────────────────┐
│ PostgreSQL   │──┐                │  models/staging/          models/ods/       │
│ JSON Files   │  │  ┌──────────┐  │                                             │
│ CSV Files    │──┼─►│ DuckDB   │  │  stg_vinted_sales    ──►  sale              │
└──────────────┘  │  │ (raw_*)  │──►  stg_vinted_purchases ──►  purchase         │
                  │  └──────────┘  │  stg_ebay_orders     ──►  sale_item         │
                  │                │  stg_products        ──►  product           │
                  │                │  stg_categories      ──►  category          │
                  │                │  stg_cex_prices      ──►  cex_price         │
                  │                │  ...                 ──►  geography         │
                  │                │                                             │
                  │                │  Trasformazioni:                            │
                  │                │  • Parsing date                             │
                  │                │  • Conversione valute                       │
                  │                │  • Matching prodotti                        │
                  │                │  • Dedup clienti                            │
                  │                │  • Risoluzione geography                    │
                  │                └─────────────────────────────────────────────┘
```

### 4.2 Modelli Staging (dbt)

I modelli staging leggono direttamente dalle sorgenti raw e applicano trasformazioni base.

**models/staging/stg_vinted_sales.sql**
```sql
{{ config(materialized='view') }}

with source as (
    select * from {{ source('raw', 'vinted_sales_json') }}
),

flattened as (
    select
        transaction_id::bigint as transaction_id,
        conversation_id::bigint as conversation_id,
        transaction_date::timestamp as transaction_date,
        buyer.user_id::bigint as buyer_user_id,
        buyer.username as buyer_username,
        buyer.country_code as buyer_country,
        buyer.city as buyer_city,
        item.item_id::bigint as item_id,
        item.title as item_title,
        item.price::decimal(10,2) as item_price,
        item.currency as currency,
        shipping.tracking_code as tracking_code,
        shipping.carrier as carrier,
        shipping.price::decimal(10,2) as shipping_price,
        shipping.destination_country as dest_country,
        shipping.destination_city as dest_city,
        fees.marketplace_fee::decimal(10,2) as marketplace_fee,
        fees.service_fee::decimal(10,2) as service_fee,
        total_amount::decimal(10,2) as total_amount,
        seller_payout::decimal(10,2) as seller_payout,
        current_timestamp as loaded_at
    from source,
    unnest(source.transactions) as t,
    unnest(t.items) as item
)

select * from flattened
```

**models/staging/stg_products.sql**
```sql
{{ config(materialized='view') }}

-- Legge direttamente da PostgreSQL operazionale via DuckDB
select
    id as product_id,
    name as product_name,
    "categoryId" as category_id,
    "cexBoxId" as cex_box_id,
    "createdAt" as created_at,
    "updatedAt" as updated_at
from {{ source('postgres_operational', 'ProductModel') }}
```

**models/staging/stg_categories.sql**
```sql
{{ config(materialized='view') }}

select
    id as category_id,
    name as category_name,
    "createdAt" as created_at
from {{ source('postgres_operational', 'Category') }}
```

**models/staging/stg_ebay_orders.sql**
```sql
{{ config(materialized='view') }}

-- Legge da CSV esportato da eBay
select
    "Order ID" as order_id,
    "Order Date"::timestamp as order_date,
    "Buyer Username" as buyer_username,
    "Buyer Email" as buyer_email,
    "Ship To Country" as ship_country,
    "Ship To City" as ship_city,
    "Ship To Postal Code" as ship_postal_code,
    "Item Title" as item_title,
    "Custom Label" as item_sku,
    "Quantity"::int as quantity,
    "Item Price"::decimal(10,2) as item_price,
    "Shipping Cost"::decimal(10,2) as shipping_cost,
    "eBay Fee"::decimal(10,2) as ebay_fee,
    "Total"::decimal(10,2) as total,
    "Tracking Number" as tracking_number,
    current_timestamp as loaded_at
from {{ source('raw', 'ebay_orders_csv') }}
```

### 4.3 Macro dbt per Trasformazioni

Le trasformazioni riutilizzabili sono implementate come macro dbt.

#### 4.3.1 Conversione Valute
**macros/convert_to_eur.sql**
```sql
{% macro convert_to_eur(amount, currency) %}
    {{ amount }} * (
        case {{ currency }}
            when 'EUR' then 1.0
            when 'GBP' then 1.17
            when 'USD' then 0.92
            else 1.0
        end
    )
{% endmacro %}
```

#### 4.3.2 Risoluzione Shipping Zone
**macros/get_shipping_zone.sql**
```sql
{% macro get_shipping_zone(country_code) %}
    case
        when {{ country_code }} = 'IT' then 'NAZIONALE'
        when {{ country_code }} in ('FR','DE','ES','NL','BE','AT','PT','PL','IE','LU') then 'EU'
        else 'EXTRA_EU'
    end
{% endmacro %}
```

#### 4.3.3 Mapping Country Name
**macros/get_country_name.sql**
```sql
{% macro get_country_name(country_code) %}
    case {{ country_code }}
        when 'IT' then 'Italia'
        when 'FR' then 'Francia'
        when 'DE' then 'Germania'
        when 'ES' then 'Spagna'
        when 'NL' then 'Paesi Bassi'
        when 'BE' then 'Belgio'
        when 'AT' then 'Austria'
        when 'PT' then 'Portogallo'
        when 'PL' then 'Polonia'
        when 'GB' then 'Regno Unito'
        when 'US' then 'Stati Uniti'
        else {{ country_code }}
    end
{% endmacro %}
```

#### 4.3.4 Seeds per Dati Statici
**seeds/exchange_rates.csv**
```csv
currency_code,rate_to_eur,valid_from
EUR,1.000000,2024-01-01
GBP,1.170000,2024-01-01
USD,0.920000,2024-01-01
```

**seeds/country_codes.csv**
```csv
country_code,country_name,shipping_zone
IT,Italia,NAZIONALE
FR,Francia,EU
DE,Germania,EU
ES,Spagna,EU
GB,Regno Unito,EXTRA_EU
US,Stati Uniti,EXTRA_EU
```

### 4.4 Modelli ODS (dbt)

I modelli ODS integrano i dati staging nello schema riconciliato 3NF.

**models/ods/category.sql**
```sql
{{ config(materialized='table') }}

select distinct
    category_id,
    category_name,
    current_timestamp as created_at
from {{ ref('stg_categories') }}
```

**models/ods/product.sql**
```sql
{{ config(materialized='table') }}

select
    p.product_id,
    p.product_name,
    p.category_id,
    p.cex_box_id,
    p.created_at,
    p.updated_at
from {{ ref('stg_products') }} p
```

**models/ods/geography.sql**
```sql
{{ config(materialized='table') }}

-- Unione di tutte le geography da vendite e acquisti
with all_geographies as (
    -- Da Vinted Sales
    select distinct
        dest_country as country_code,
        dest_city as city,
        null as postal_code
    from {{ ref('stg_vinted_sales') }}
    where dest_country is not null

    union

    -- Da eBay
    select distinct
        ship_country as country_code,
        ship_city as city,
        ship_postal_code as postal_code
    from {{ ref('stg_ebay_orders') }}
    where ship_country is not null
)

select
    row_number() over () as geo_id,
    country_code,
    {{ get_country_name('country_code') }} as country_name,
    city,
    postal_code,
    {{ get_shipping_zone('country_code') }} as shipping_zone
from all_geographies
```

**models/ods/sale.sql**
```sql
{{ config(materialized='table') }}

with vinted_sales as (
    select
        'VINTED-' || transaction_id::varchar as sale_source_id,
        p.platform_id,
        c.customer_id,
        transaction_date as sale_date,
        total_amount,
        marketplace_fee + service_fee as fees,
        0 as packaging_cost,
        0 as sponsorship_cost
    from {{ ref('stg_vinted_sales') }} v
    join {{ ref('platform') }} p on p.platform_name = 'Vinted'
    left join {{ ref('customer') }} c on c.username = v.buyer_username
),

ebay_sales as (
    select
        'EBAY-' || order_id as sale_source_id,
        p.platform_id,
        c.customer_id,
        order_date as sale_date,
        total as total_amount,
        ebay_fee as fees,
        0 as packaging_cost,
        0 as sponsorship_cost
    from {{ ref('stg_ebay_orders') }} e
    join {{ ref('platform') }} p on p.platform_name = 'eBay'
    left join {{ ref('customer') }} c on c.username = e.buyer_username
)

select
    row_number() over () as sale_id,
    *
from (
    select * from vinted_sales
    union all
    select * from ebay_sales
)
```

---

## 5. Progettazione Concettuale DW

### 5.1 Identificazione Fatti

| Fatto | Granularità | Descrizione |
|-------|-------------|-------------|
| **FACT_SALES** | Singolo item venduto | Una riga per ogni prodotto venduto |
| **FACT_PURCHASES** | Singolo item acquistato | Una riga per ogni prodotto acquistato |

### 5.2 Schema di Fatto: SALES

#### Misure

| Misura | Descrizione | Additività | Formula |
|--------|-------------|------------|---------|
| `sale_price` | Prezzo vendita item | Additiva | sale_item.sale_price |
| `unit_cost` | Costo acquisto item | Additiva | purchase_item.unit_price |
| `gross_profit` | Margine lordo | Additiva | sale_price - unit_cost |
| `fees` | Commissioni (allocate) | Additiva | sale.fees / num_items |
| `packaging_cost` | Costo packaging (allocato) | Additiva | sale.packaging / num_items |
| `shipping_cost` | Costo spedizione (allocato) | Additiva | shipping.price / num_items |
| `net_profit` | Profitto netto | Additiva | gross - fees - packaging - shipping |
| `quantity` | Quantità (sempre 1) | Additiva | 1 |
| `days_in_inventory` | Giorni giacenza | Semi-additiva | sale_date - purchase_date |

#### Dimensioni

| Dimensione | Ruolo | Gerarchia |
|------------|-------|-----------|
| DIM_TEMPO | Data vendita | Anno → Trim → Mese → Sett → Giorno |
| DIM_PRODOTTO | Prodotto venduto | Categoria → Prodotto |
| DIM_CLIENTE | Acquirente | Segmento → Cliente |
| DIM_PIATTAFORMA | Canale vendita | Tipo → Piattaforma |
| DIM_GEOGRAFIA | Destinazione | Zona → Paese → Città |

#### Albero degli Attributi

```
                                FACT_SALES
                                    │
       ┌────────────┬───────────────┼───────────────┬────────────┐
       │            │               │               │            │
   DIM_TEMPO    DIM_PRODOTTO   DIM_CLIENTE    DIM_PIATTAFORMA  DIM_GEOGRAFIA
       │            │               │               │            │
   ┌───┴───┐    ┌───┴───┐      ┌───┴───┐      ┌───┴───┐    ┌───┴───┐
  Anno  Mese  Categoria       Segmento       Tipo         Zona
   │       │      │               │            │            │
Trim    Sett   Prodotto       Cliente     Piattaforma    Paese
   │       │                                               │
 Mese   Giorno                                           Città
   │
Giorno
```

### 5.3 Schema di Fatto: PURCHASES

#### Misure

| Misura | Descrizione | Additività |
|--------|-------------|------------|
| `unit_price` | Prezzo acquisto | Additiva |
| `quantity` | Quantità (1) | Additiva |
| `days_to_arrival` | Giorni consegna | Semi-additiva |
| `arrival_delay` | Ritardo | Semi-additiva |

#### Dimensioni

| Dimensione | Ruolo | Note |
|------------|-------|------|
| DIM_TEMPO (acquisto) | Data acquisto | Stessa dimensione, ruolo diverso |
| DIM_TEMPO (arrivo) | Data arrivo | Può essere NULL |
| DIM_PRODOTTO | Prodotto acquistato | Conforme con SALES |
| DIM_PIATTAFORMA | Canale acquisto | Conforme con SALES |
| DIM_GEOGRAFIA | Origine fornitore | Conforme con SALES |

### 5.4 Dimensioni Conformi

Le seguenti dimensioni sono **conformi** (condivise tra i fatti):

```
                    ┌─────────────────┐
                    │   DIM_TEMPO     │
                    │   (CONFORME)    │
                    └────────┬────────┘
                             │
              ┌──────────────┼──────────────┐
              │              │              │
              ▼              ▼              ▼
       ┌────────────┐  ┌────────────┐  ┌────────────┐
       │FACT_SALES  │  │DIM_PRODOTTO│  │FACT_       │
       │            │  │ (CONFORME) │  │PURCHASES   │
       └─────┬──────┘  └────────────┘  └──────┬─────┘
             │                                │
             │         ┌────────────┐         │
             └────────►│DIM_PIATTAF.│◄────────┘
                       │ (CONFORME) │
                       └────────────┘
                              │
                       ┌────────────┐
                       │DIM_GEOGRAF.│
                       │ (CONFORME) │
                       └────────────┘
```

---

## 6. Star Schema vs Snowflake Schema

### 6.1 Confronto

| Aspetto | Star Schema | Snowflake Schema |
|---------|-------------|------------------|
| **Struttura** | Dimensioni denormalizzate | Dimensioni normalizzate (gerarchie separate) |
| **Complessità query** | JOIN semplici (1 livello) | JOIN multipli (gerarchie) |
| **Performance** | Migliore (meno JOIN) | Peggiore |
| **Spazio disco** | Maggiore (ridondanza) | Minore |
| **Manutenzione** | Più semplice | Più complessa |
| **Flessibilità** | Minore | Maggiore per gerarchie |

### 6.2 Scelta: STAR SCHEMA

**Motivazione:**

1. **Performance query**: Le query analitiche sono più veloci con meno JOIN
2. **Semplicità**: Dimensioni con pochi livelli gerarchici (max 3)
3. **Cardinalità limitata**:
   - Categorie: ~10
   - Piattaforme: ~4
   - Zone geografiche: ~3
   - Non giustifica tabelle separate
4. **Tool BI**: La maggior parte dei tool funziona meglio con star schema
5. **Dimensione dati**: Volume gestibile, la ridondanza non è critica

**Quando useremmo Snowflake:**
- Se Category avesse sottocategorie multiple (es. Console → Brand → Serie → Modello)
- Se Geography fosse molto granulare (Continente → Paese → Regione → Provincia → Città)
- Per normalizzare attributi condivisi tra dimensioni

### 6.3 Schema Star Finale

```
                              ┌──────────────────┐
                              │    DIM_TEMPO     │
                              ├──────────────────┤
                              │ PK date_sk       │
                              │    full_date     │
                              │    day_name      │
                              │    month_name    │
                              │    quarter       │
                              │    year          │
                              │    is_weekend    │
                              └────────┬─────────┘
                                       │
┌──────────────────┐          ┌────────▼─────────┐          ┌──────────────────┐
│   DIM_PRODOTTO   │          │                  │          │   DIM_CLIENTE    │
├──────────────────┤          │   FACT_SALES     │          ├──────────────────┤
│ PK product_sk    │◄─────────┤                  ├─────────►│ PK customer_sk   │
│    product_id    │          │ PK sale_line_sk  │          │    username      │
│    product_name  │          │ FK date_sk       │          │    segment       │
│    category_name │          │ FK product_sk    │          │    lifetime_value│
│    shop_price    │          │ FK customer_sk   │          └──────────────────┘
│    cex_sell_price│          │ FK platform_sk   │
└──────────────────┘          │ FK geography_sk  │
                              │                  │
                              │    sale_price    │
┌──────────────────┐          │    unit_cost     │          ┌──────────────────┐
│  DIM_PIATTAFORMA │          │    net_profit    │          │  DIM_GEOGRAFIA   │
├──────────────────┤          │    quantity      │          ├──────────────────┤
│ PK platform_sk   │◄─────────┤                  ├─────────►│ PK geography_sk  │
│    platform_name │          └──────────────────┘          │    country_code  │
│    platform_type │                                        │    country_name  │
└──────────────────┘                                        │    city          │
                                                            │    shipping_zone │
                                                            └──────────────────┘
```

---

## 7. Schema Logico DW

### 7.1 DDL Dimensioni

```sql
CREATE SCHEMA dwh;

-- DIM_TEMPO
CREATE TABLE dwh.dim_tempo (
    date_sk             INTEGER PRIMARY KEY,  -- YYYYMMDD
    full_date           DATE NOT NULL,
    day_of_week         SMALLINT NOT NULL,
    day_name            VARCHAR(15) NOT NULL,
    day_of_month        SMALLINT NOT NULL,
    week_of_year        SMALLINT NOT NULL,
    month_number        SMALLINT NOT NULL,
    month_name          VARCHAR(15) NOT NULL,
    quarter             SMALLINT NOT NULL,
    year                SMALLINT NOT NULL,
    is_weekend          BOOLEAN NOT NULL,
    is_holiday          BOOLEAN NOT NULL
);

-- DIM_PRODOTTO (denormalizzata - Star)
CREATE TABLE dwh.dim_prodotto (
    product_sk          SERIAL PRIMARY KEY,
    product_id          INTEGER NOT NULL,
    product_name        VARCHAR(255) NOT NULL,
    category_id         INTEGER NOT NULL,
    category_name       VARCHAR(100) NOT NULL,  -- Denormalizzato
    sku                 VARCHAR(50),
    shop_price          DECIMAL(10,2),
    cex_cash_price      DECIMAL(10,2),
    cex_sell_price      DECIMAL(10,2),
    -- SCD Type 2
    effective_date      DATE NOT NULL,
    expiration_date     DATE NOT NULL,
    is_current          BOOLEAN NOT NULL
);

-- DIM_CLIENTE
CREATE TABLE dwh.dim_cliente (
    customer_sk         SERIAL PRIMARY KEY,
    customer_id         INTEGER NOT NULL,
    username            VARCHAR(100) NOT NULL,
    email               VARCHAR(255),
    customer_segment    VARCHAR(20) NOT NULL,  -- NEW, RETURNING, VIP
    first_purchase_date DATE,
    lifetime_value      DECIMAL(12,2) DEFAULT 0,
    total_orders        INTEGER DEFAULT 0,
    -- SCD Type 2
    effective_date      DATE NOT NULL,
    expiration_date     DATE NOT NULL,
    is_current          BOOLEAN NOT NULL
);

-- DIM_PIATTAFORMA
CREATE TABLE dwh.dim_piattaforma (
    platform_sk         SERIAL PRIMARY KEY,
    platform_id         INTEGER NOT NULL,
    platform_name       VARCHAR(50) NOT NULL,
    platform_type       VARCHAR(20) NOT NULL,
    commission_rate     DECIMAL(5,4)
);

-- DIM_GEOGRAFIA (denormalizzata - Star)
CREATE TABLE dwh.dim_geografia (
    geography_sk        SERIAL PRIMARY KEY,
    country_code        CHAR(2) NOT NULL,
    country_name        VARCHAR(100) NOT NULL,  -- Denormalizzato
    city                VARCHAR(100),
    postal_code         VARCHAR(20),
    shipping_zone       VARCHAR(20) NOT NULL    -- Denormalizzato
);
```

### 7.2 DDL Fatti

```sql
-- FACT_SALES
CREATE TABLE dwh.fact_sales (
    sale_line_sk        BIGSERIAL PRIMARY KEY,
    -- Chiavi dimensioni
    date_sk             INTEGER NOT NULL REFERENCES dwh.dim_tempo(date_sk),
    product_sk          INTEGER NOT NULL REFERENCES dwh.dim_prodotto(product_sk),
    customer_sk         INTEGER NOT NULL REFERENCES dwh.dim_cliente(customer_sk),
    platform_sk         INTEGER NOT NULL REFERENCES dwh.dim_piattaforma(platform_sk),
    geography_sk        INTEGER NOT NULL REFERENCES dwh.dim_geografia(geography_sk),
    -- Degenerate dimensions
    sale_id             INTEGER NOT NULL,
    sale_item_id        INTEGER NOT NULL,
    -- Misure
    sale_price          DECIMAL(10,2) NOT NULL,
    unit_cost           DECIMAL(10,2) NOT NULL,
    gross_profit        DECIMAL(10,2) NOT NULL,
    fees                DECIMAL(10,2) NOT NULL,
    packaging_cost      DECIMAL(10,2) NOT NULL,
    shipping_cost       DECIMAL(10,2) NOT NULL,
    net_profit          DECIMAL(10,2) NOT NULL,
    quantity            INTEGER NOT NULL DEFAULT 1,
    days_in_inventory   INTEGER
);

-- FACT_PURCHASES
CREATE TABLE dwh.fact_purchases (
    purchase_line_sk    BIGSERIAL PRIMARY KEY,
    -- Chiavi dimensioni
    purchase_date_sk    INTEGER NOT NULL REFERENCES dwh.dim_tempo(date_sk),
    arrival_date_sk     INTEGER REFERENCES dwh.dim_tempo(date_sk),
    product_sk          INTEGER NOT NULL REFERENCES dwh.dim_prodotto(product_sk),
    platform_sk         INTEGER NOT NULL REFERENCES dwh.dim_piattaforma(platform_sk),
    supplier_geo_sk     INTEGER REFERENCES dwh.dim_geografia(geography_sk),
    -- Degenerate dimensions
    purchase_id         INTEGER NOT NULL,
    item_id             INTEGER NOT NULL,
    order_number        VARCHAR(100) NOT NULL,
    -- Misure
    unit_price          DECIMAL(10,2) NOT NULL,
    quantity            INTEGER NOT NULL DEFAULT 1,
    days_to_arrival     INTEGER,
    arrival_delay       INTEGER,
    -- Attributi snapshot
    purchase_status     VARCHAR(20) NOT NULL,
    item_status         VARCHAR(20) NOT NULL
);

-- Indici per performance
CREATE INDEX idx_fs_date ON dwh.fact_sales(date_sk);
CREATE INDEX idx_fs_product ON dwh.fact_sales(product_sk);
CREATE INDEX idx_fs_platform ON dwh.fact_sales(platform_sk);
CREATE INDEX idx_fs_date_product ON dwh.fact_sales(date_sk, product_sk);

CREATE INDEX idx_fp_date ON dwh.fact_purchases(purchase_date_sk);
CREATE INDEX idx_fp_product ON dwh.fact_purchases(product_sk);
CREATE INDEX idx_fp_platform ON dwh.fact_purchases(platform_sk);
```

---

## 8. ELT #2: Schema Riconciliato → DW (dbt)

### 8.1 Overview

```
┌─────────────────────────────────────────────────────────────────────────────────┐
│                        ELT #2: ODS → DWH (dbt)                                  │
└─────────────────────────────────────────────────────────────────────────────────┘

     models/ods/                  TRANSFORM                    models/dwh/
────────────────────────────────────────────────────────────────────────────────

┌─────────────┐            ┌──────────────────────┐           ┌─────────────────┐
│ sale        │            │                      │           │ fact_sales      │
│ sale_item   │───────────►│ • Denormalizzazione  │──────────►│                 │
│ purchase    │            │ • Lookup surrogate   │           │ fact_purchases  │
│ purchase_   │            │   keys               │           │                 │
│   item      │            │ • Calcolo misure     │           │ dim_tempo       │
│ shipping    │            │ • SCD Type 2         │           │ dim_prodotto    │
└─────────────┘            └──────────────────────┘           │ dim_cliente     │
                                                              │ dim_piattaforma │
┌─────────────┐                                               │ dim_geografia   │
│ product     │                                               └─────────────────┘
│ category    │───────────────────────────────────────────────────────►
│ customer    │
│ platform    │
│ geography   │
└─────────────┘
```

### 8.2 Dimensione Tempo (dbt)

**models/dwh/dim_tempo.sql**
```sql
{{ config(materialized='table') }}

-- Genera calendario dal 2020 al 2026
with date_spine as (
    {{ dbt_utils.date_spine(
        datepart="day",
        start_date="cast('2020-01-01' as date)",
        end_date="cast('2026-12-31' as date)"
    ) }}
)

select
    cast(strftime(date_day, '%Y%m%d') as integer) as date_sk,
    date_day as full_date,
    dayofweek(date_day) as day_of_week,
    dayname(date_day) as day_name,
    day(date_day) as day_of_month,
    weekofyear(date_day) as week_of_year,
    month(date_day) as month_number,
    monthname(date_day) as month_name,
    quarter(date_day) as quarter,
    year(date_day) as year,
    dayofweek(date_day) in (0, 6) as is_weekend,
    false as is_holiday  -- Gestire festività con seed separato
from date_spine
```

### 8.3 Dimensione Prodotto con SCD Type 2 (dbt)

**models/dwh/dim_prodotto.sql**
```sql
{{ config(materialized='table') }}

with products_with_prices as (
    select
        p.product_id,
        p.product_name,
        c.category_id,
        c.category_name,
        p.cex_box_id as sku,
        null as shop_price,
        cp.cash_price as cex_cash_price,
        cp.sell_price as cex_sell_price
    from {{ ref('product') }} p
    join {{ ref('category') }} c on p.category_id = c.category_id
    left join (
        select product_id, cash_price, sell_price,
               row_number() over (partition by product_id order by recorded_at desc) as rn
        from {{ ref('cex_price') }}
    ) cp on p.product_id = cp.product_id and cp.rn = 1
)

select
    row_number() over () as product_sk,
    product_id,
    product_name,
    category_id,
    category_name,
    sku,
    shop_price,
    cex_cash_price,
    cex_sell_price,
    current_date as effective_date,
    cast('9999-12-31' as date) as expiration_date,
    true as is_current
from products_with_prices
```

> **Nota SCD Type 2**: Per una gestione completa dello storico, usare il package `dbt-scd` o implementare snapshot dbt.

### 8.4 Fact Sales (dbt)

**models/dwh/fact_sales.sql**
```sql
{{ config(materialized='table') }}

with sales_with_items as (
    select
        s.sale_id,
        si.sale_item_id,
        s.sale_date,
        si.sale_price,
        pi.unit_price as unit_cost,
        pi.product_id,
        s.customer_id,
        s.platform_id,
        sh.dest_geo_id,
        s.fees,
        s.packaging_cost,
        coalesce(sh.price, 0) as shipping_price,
        p.purchase_date,
        count(*) over (partition by s.sale_id) as items_in_sale
    from {{ ref('sale') }} s
    join {{ ref('sale_item') }} si on s.sale_id = si.sale_id
    join {{ ref('purchase_item') }} pi on si.item_id = pi.item_id
    join {{ ref('purchase') }} p on pi.purchase_id = p.purchase_id
    left join {{ ref('shipping') }} sh on s.sale_id = sh.sale_id
)

select
    row_number() over () as sale_line_sk,
    -- Lookup dimensioni (surrogate keys)
    cast(strftime(sale_date, '%Y%m%d') as integer) as date_sk,
    dp.product_sk,
    dc.customer_sk,
    dpl.platform_sk,
    dg.geography_sk,
    -- Degenerate dimensions
    sale_id,
    sale_item_id,
    -- Misure
    sale_price,
    unit_cost,
    sale_price - unit_cost as gross_profit,
    fees / items_in_sale as fees,
    packaging_cost / items_in_sale as packaging_cost,
    shipping_price / items_in_sale as shipping_cost,
    sale_price - unit_cost
        - (fees / items_in_sale)
        - (packaging_cost / items_in_sale)
        - (shipping_price / items_in_sale) as net_profit,
    1 as quantity,
    datediff('day', purchase_date, sale_date) as days_in_inventory
from sales_with_items s
join {{ ref('dim_prodotto') }} dp on s.product_id = dp.product_id and dp.is_current = true
join {{ ref('dim_cliente') }} dc on s.customer_id = dc.customer_id and dc.is_current = true
join {{ ref('dim_piattaforma') }} dpl on s.platform_id = dpl.platform_id
left join {{ ref('dim_geografia') }} dg on s.dest_geo_id = dg.geography_sk
```

---

## 9. Glossario dei Requisiti

### 9.1 Termini di Business

| Termine | Definizione |
|---------|-------------|
| **Vendita (Sale)** | Transazione di cessione prodotti a un cliente con incasso |
| **Acquisto (Purchase)** | Transazione di approvvigionamento da marketplace |
| **Item** | Singola unità fisica di un prodotto |
| **Prodotto** | Modello/tipologia di articolo (es. "FIFA 24 PS5") |
| **Piattaforma** | Canale vendita/acquisto (Vinted, eBay, Shopify) |
| **Giacenza** | Tempo che un item rimane in magazzino |

### 9.2 Metriche e KPI

| Metrica | Formula | Additività |
|---------|---------|------------|
| **Prezzo vendita** | sale_item.sale_price | Additiva |
| **Costo acquisto** | purchase_item.unit_price | Additiva |
| **Margine lordo** | sale_price - unit_cost | Additiva |
| **Profitto netto** | gross - fees - packaging - shipping | Additiva |
| **Giorni giacenza** | sale_date - purchase_date | Semi-additiva |
| **Sell-through rate** | qty_venduta / qty_acquistata * 100 | Non additiva |

### 9.3 Regole di Business

| ID | Regola |
|----|--------|
| RB-01 | Un item può essere venduto una sola volta |
| RB-02 | I costi vengono allocati equamente tra gli item della transazione |
| RB-03 | Cliente NEW al primo ordine, RETURNING dopo, VIP con 10+ ordini o LTV alto |
| RB-04 | Le dimensioni Prodotto e Cliente usano SCD Type 2 |

### 9.4 Requisiti di Analisi

| ID | Requisito | Priorità |
|----|-----------|----------|
| RA-01 | Profitto netto per categoria/mese/piattaforma | Alta |
| RA-02 | Confronto performance tra piattaforme | Alta |
| RA-03 | Rotazione magazzino per categoria | Media |
| RA-04 | Segmentazione clienti per valore | Media |
| RA-05 | Analisi stagionalità vendite | Media |

---

## 10. Analisi e Query

### 10.1 Query Base

```sql
-- Profitto per categoria e mese
SELECT
    t.year, t.month_name, p.category_name,
    SUM(f.sale_price) AS revenue,
    SUM(f.net_profit) AS profit,
    ROUND(SUM(f.net_profit) / NULLIF(SUM(f.sale_price), 0) * 100, 2) AS margin_pct
FROM dwh.fact_sales f
JOIN dwh.dim_tempo t ON f.date_sk = t.date_sk
JOIN dwh.dim_prodotto p ON f.product_sk = p.product_sk
GROUP BY t.year, t.month_name, t.month_number, p.category_name
ORDER BY t.year, t.month_number;
```

### 10.2 Query Drill-Across

```sql
-- Ciclo completo: acquisto → vendita per prodotto
WITH acquisti AS (
    SELECT p.category_name, SUM(fp.unit_price) AS costo_totale, SUM(fp.quantity) AS qty_acquistata
    FROM dwh.fact_purchases fp
    JOIN dwh.dim_prodotto p ON fp.product_sk = p.product_sk
    GROUP BY p.category_name
),
vendite AS (
    SELECT p.category_name, SUM(fs.sale_price) AS ricavo_totale, SUM(fs.net_profit) AS profitto,
           SUM(fs.quantity) AS qty_venduta, AVG(fs.days_in_inventory) AS avg_giacenza
    FROM dwh.fact_sales fs
    JOIN dwh.dim_prodotto p ON fs.product_sk = p.product_sk
    GROUP BY p.category_name
)
SELECT
    COALESCE(a.category_name, v.category_name) AS categoria,
    a.qty_acquistata, v.qty_venduta,
    a.qty_acquistata - COALESCE(v.qty_venduta, 0) AS giacenza,
    a.costo_totale, v.ricavo_totale, v.profitto,
    ROUND(v.qty_venduta::DECIMAL / NULLIF(a.qty_acquistata, 0) * 100, 2) AS sell_through_pct,
    ROUND(v.avg_giacenza, 1) AS giorni_medi_giacenza
FROM acquisti a
FULL OUTER JOIN vendite v ON a.category_name = v.category_name;
```
