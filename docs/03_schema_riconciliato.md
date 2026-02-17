# 3. Schema Riconciliato (ODS)

## 3.1 Che cos'è l'ODS?

**ODS = Operational Data Store**

È un **livello intermedio** tra le sorgenti raw e il Data Warehouse che:
- ✅ Integra dati da sorgenti eterogenee
- ✅ Risolve conflitti e inconsistenze
- ✅ Mantiene la **Terza Forma Normale (3NF)**
- ✅ Funge da "single source of truth" per i dati operazionali

### ODS vs DWH

| Aspetto | ODS (3NF) | DWH (Star Schema) |
|---------|-----------|-------------------|
| **Scopo** | Integrazione operativa | Analisi decisionale |
| **Schema** | Normalizzato (no ridondanza) | Denormalizzato (ottimizzato query) |
| **Granularità** | Dettaglio transazionale | Varia (spesso aggregato) |
| **Storicità** | Snapshot corrente (o breve) | Storico completo |
| **Query** | OLTP-like (join multipli) | OLAP (pochi join) |

---

## 3.2 Progettazione Schema 3NF

### 3.2.1 Regole della Terza Forma Normale

**1NF:** Ogni campo atomico (no array, no gruppi ripetuti)
✅ FATTO: JSON esplo so in tabelle separate (`sale_item`, `purchase_item`)

**2NF:** Nessuna dipendenza parziale (tutti gli attributi dipendono dalla PK completa)
✅ FATTO: Ogni tabella ha PK singola o composita ben definita

**3NF:** Nessuna dipendenza transitiva (attributi dipendono solo dalla PK, non da altri attributi)
✅ FATTO: `category_name` non in `sale`, ma in tabella `category` separata

---

## 3.3 Diagramma ER Completo

```
┌─────────────────────────────────────────────────────────────────┐
│                   SCHEMA RICONCILIATO (ODS - 3NF)               │
└─────────────────────────────────────────────────────────────────┘

                    ┌─────────────┐
                    │  PLATFORM   │
                    ├─────────────┤
                    │PK platform_id│
                    │   name      │
                    │   type      │
                    └──────┬──────┘
                           │
              ┌────────────┴────────────┐
              │                         │
       ┌──────▼──────┐           ┌──────▼──────┐
       │  PURCHASE   │           │    SALE     │
       ├─────────────┤           ├─────────────┤
       │PK purchase_id│          │PK sale_id   │
       │FK platform_id│          │FK platform_id│
       │   order_num │           │FK customer_id├───┐
       │   date      │           │   date      │   │
       │   total     │           │   total     │   │
       │   status    │           │   fees      │   │
       │   tracking  │           │   packaging │   │
       └──────┬──────┘           └──────┬──────┘   │
              │                         │           │
       ┌──────▼──────┐           ┌──────▼──────┐   │
       │PURCHASE_ITEM│           │  SALE_ITEM  │   │
       ├─────────────┤           ├─────────────┤   │
       │PK item_id   │◄──────────│FK item_id   │   │
       │FK purchase_id│          │PK sale_item_id│  │
       │FK product_id│           │FK sale_id   │   │
       │   unit_price│           │   sale_price│   │
       │   status    │           └─────────────┘   │
       └──────┬──────┘                              │
              │                                     │
              │           ┌─────────────┐          │
              │           │  CUSTOMER   │◄─────────┘
              │           ├─────────────┤
              │           │PK customer_id│
              │           │   username  │
              │           │   email     │
              │           │   phone     │
              │           └─────────────┘
              │
              │           ┌─────────────┐
              └──────────►│  PRODUCT    │
                          ├─────────────┤
                          │PK product_id│
                          │FK category_id├───┐
                          │   name      │   │
                          │   cex_box_id│   │
                          └─────────────┘   │
                                            │
                          ┌─────────────┐   │
                          │  CATEGORY   │◄──┘
                          ├─────────────┤
                          │PK category_id│
                          │   name      │
                          └─────────────┘

       ┌─────────────┐           ┌──────────────┐
       │  SHIPPING   │           │  GEOGRAPHY   │
       ├─────────────┤           ├──────────────┤
       │PK shipping_id│          │PK country_code│
       │FK sale_id   │           │country_name  │
       │FK dest_cc   ├──────────►│   city       │
       │   tracking  │           │   zone       │
       │   carrier   │           └──────────────┘
       │   price     │
       └─────────────┘

       ┌─────────────┐
       │  CEX_PRICE  │
       ├─────────────┤
       │PK price_id  │
       │FK product_id│
       │   cash_price│
       │   sell_price│
       │   date      │
       └─────────────┘
```

> **Nota:** Lo SCD Type 2 (Slowly Changing Dimension) è implementato solo nel layer DWH (`dim_prodotto`), non nell'ODS.

---

## 3.4 Tabelle Master

### 3.4.1 PLATFORM

**Scopo:** Anagrafiche piattaforme di vendita/acquisto

**Schema:**
```sql
CREATE TABLE ods.platform (
    platform_id     INTEGER PRIMARY KEY,
    name            VARCHAR(50) NOT NULL UNIQUE,
    type            VARCHAR(20) NOT NULL,  -- MARKETPLACE, DIRECT, STORE
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
platform_id | name             | type
------------|------------------|------------
1           | Vinted           | MARKETPLACE
2           | CEX              | MARKETPLACE
3           | Ebay             | MARKETPLACE
4           | Diretto          | DIRECT
5           | Weloco           | MARKETPLACE
6           | Le Magliettine   | STORE
```

**Fonte:** PostgreSQL operativo (`Platform` table)

---

### 3.4.2 CATEGORY

**Scopo:** Categorie prodotti

**Schema:**
```sql
CREATE TABLE ods.category (
    category_id     INTEGER PRIMARY KEY,
    name            VARCHAR(100) NOT NULL UNIQUE,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
category_id | name
------------|-------------
1           | Videogiochi
2           | Controller
3           | Console
4           | Tastiere
5           | Accessori
```

**Fonte:** PostgreSQL operativo (`Category` table)

---

### 3.4.3 PRODUCT

**Scopo:** Catalogo prodotti (modelli, non item fisici)

**Schema:**
```sql
CREATE TABLE ods.product (
    product_id      INTEGER PRIMARY KEY,
    name            VARCHAR(255) NOT NULL,
    category_id     INTEGER NOT NULL REFERENCES ods.category(category_id),
    sku             VARCHAR(50),
    cex_box_id      VARCHAR(50) UNIQUE,  -- Link a CEX per confronto prezzi
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
product_id | name                  | category_id | cex_box_id
-----------|-----------------------|-------------|-------------
757        | Tastiera USB          | 4           | NULL
178        | FC 24 (PS4)           | 1           | 5030940125186
18         | GTA 5 (PS4)           | 1           | 5026555417020
636        | Taxi Driver Ps5       | 1           | NULL
```

**Fonte:** PostgreSQL operativo (`ProductModel` table)

---

### 3.4.4 CUSTOMER

**Scopo:** Anagrafica clienti (acquirenti)

**Schema:**
```sql
CREATE TABLE ods.customer (
    customer_id     BIGINT PRIMARY KEY,
    username        VARCHAR(100) NOT NULL,
    email           VARCHAR(255),
    phone           VARCHAR(50),
    source_platform VARCHAR(50),  -- Piattaforma di provenienza
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
customer_id  | username          | email           | source_platform
-------------|-------------------|-----------------|----------------
117880304    | prisoner60l       | NULL            | Vinted
62474385     | jessicageorgel    | NULL            | Vinted
31           | ca_431172         | ca@email.com    | eBay
```

**Fonte:**
- Estratto direttamente dalle transazioni di vendita (stessa logica dell'applicativo gestionale)
- `stg_vinted_sales` → `buyer.id` e `buyer.login`
- `stg_ebay_sales` → `customer_id`, `customer_username`, `customer_email`

**Note:**
- Il `customer_id` corrisponde al buyer ID della piattaforma
- Per Vinted: sono BIGINT (es. 117880304)
- Per eBay: sono INTEGER dal database PostgreSQL
- Email/phone sono disponibili solo per clienti eBay

---

### 3.4.5 GEOGRAPHY

**Scopo:** Location geografiche per spedizioni

**Schema:**
```sql
CREATE TABLE ods.geography (
    country_code    VARCHAR PRIMARY KEY,  -- ISO 2-letter (es. IT, FR, DE)
    country_name    VARCHAR(100) NOT NULL,
    city            VARCHAR(100),
    postal_code     VARCHAR(20),
    shipping_zone   VARCHAR(20) NOT NULL,  -- NAZIONALE, EU, EXTRA_EU
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
country_code | country_name | city   | shipping_zone
-------------|--------------|--------|---------------
IT           | Italia       | NULL   | NAZIONALE
FR           | Francia      | NULL   | EU
DE           | Germania     | NULL   | EU
US           | Stati Uniti  | NULL   | EXTRA_EU
```

**Fonte:**
- Codici paese da `stg_vinted_sales.shipping_country_code` (già ISO)
- Nomi completi da `stg_ebay_shipping.destination` (risolti in codici ISO via seed)
- Arricchito con seed `country_codes.csv` (country_name, shipping_zone)

**Risoluzione nomi → codici:**
- Vinted fornisce direttamente codici ISO (IT, FR, DE...)
- eBay fornisce nomi in italiano ("Italia", "Francia", "Germania"...)
- Il match avviene case-insensitive su `country_code` o `country_name` del seed

**Logica shipping_zone:**
```
NAZIONALE: IT
EU: FR, DE, ES, NL, BE, AT, PT, PL, IE, LU, GR, ...
EXTRA_EU: US, GB, CH, IL, AR, ...
```

---

## 3.5 Tabelle Transazionali

### 3.5.1 PURCHASE

**Scopo:** Ordini di acquisto da fornitori

**Schema:**
```sql
CREATE TABLE ods.purchase (
    purchase_id     BIGINT PRIMARY KEY,
    platform_id     INTEGER NOT NULL REFERENCES ods.platform(platform_id),
    order_number    VARCHAR(100),
    purchase_date   TIMESTAMP NOT NULL,
    total_amount    DECIMAL(10,2) NOT NULL,
    status          VARCHAR(20) NOT NULL,  -- INCOMING, ARRIVED, CANCELED
    tracking_code   VARCHAR(100),
    expected_arrival DATE,
    actual_arrival  DATE,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
purchase_id   | platform_id | order_number   | purchase_date | total_amount | status
--------------|-------------|----------------|---------------|--------------|----------
17220241143   | 1           | 17220241143    | 2025-12-26    | 25.99        | INCOMING
17219654311   | 1           | 17219654311    | 2025-12-26    | 10.20        | INCOMING
450           | 4           | MAN-2025-001   | 2025-11-10    | 100.00       | ARRIVED
```

**Fonte:** UNION di:
- `stg_vinted_purchases`
- `stg_manual_purchases`

> ⚠️ **Nota:** Non esiste `stg_ebay_purchases` — eBay è utilizzato solo per le vendite.

---

### 3.5.2 PURCHASE_ITEM

**Scopo:** Singoli item acquistati (granularità: item fisico)

**Schema:**
```sql
CREATE TABLE ods.purchase_item (
    item_id         BIGINT PRIMARY KEY,   -- ID item fisico in magazzino
    purchase_id     BIGINT NOT NULL REFERENCES ods.purchase(purchase_id),
    product_id      INTEGER NOT NULL REFERENCES ods.product(product_id),
    unit_price      DECIMAL(10,2) NOT NULL,
    status          VARCHAR(20) NOT NULL DEFAULT 'INCOMING',  -- INCOMING, IN_STOCK, SOLD
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
item_id | purchase_id   | product_id | unit_price | status
--------|---------------|------------|------------|----------
2254    | 17220241143   | 178        | 25.99      | INCOMING
2255    | 17219654311   | 174        | 10.20      | INCOMING
1909    | 17039293579   | 757        | 0.00       | SOLD
1265    | 1450          | 636        | 11.00      | SOLD
```

**Chiave di tracciabilità:** `item_id` collega purchase → sale

**Fonte:** UNION di:
- `stg_vinted_purchase_items`
- `stg_manual_purchase_items`

> ⚠️ **Nota:** Non esiste `stg_ebay_purchase_items` — eBay è utilizzato solo per le vendite.

Include un record sentinella `item_id = -1` per gestire sale_items senza corrispondenza.

---

### 3.5.3 SALE

**Scopo:** Transazioni di vendita

**Schema:**
```sql
CREATE TABLE ods.sale (
    sale_id         BIGINT PRIMARY KEY,
    platform_id     INTEGER NOT NULL REFERENCES ods.platform(platform_id),
    customer_id     BIGINT REFERENCES ods.customer(customer_id),
    sale_date       TIMESTAMP NOT NULL,
    total_amount    DECIMAL(10,2) NOT NULL,
    fees            DECIMAL(10,2) DEFAULT 0,
    packaging_cost  DECIMAL(10,2) DEFAULT 0,
    sponsorship_cost DECIMAL(10,2) DEFAULT 0,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
sale_id       | platform_id | customer_id | sale_date  | total_amount | fees
--------------|-------------|-------------|------------|--------------|------
17039293579   | 1           | 117880304   | 2025-12-12 | 2.50         | 0.25
17038827651   | 1           | 62474385    | 2025-12-12 | 19.50        | 1.95
450           | 2           | 150         | 2025-11-10 | 45.00        | 5.85
```

**Fonte:** UNION di:
- `stg_vinted_sales`
- `stg_ebay_sales`

> ⚠️ **Nota:** Non esiste `stg_manual_sales` — il canale Manual/Direct è utilizzato solo per gli acquisti.

---

### 3.5.4 SALE_ITEM

**Scopo:** Singoli item venduti

**Schema:**
```sql
CREATE TABLE ods.sale_item (
    sale_item_id    INTEGER PRIMARY KEY,   -- Surrogate (row_number)
    sale_id         BIGINT NOT NULL REFERENCES ods.sale(sale_id),
    item_id         BIGINT NOT NULL REFERENCES ods.purchase_item(item_id),
    sale_price      DECIMAL(10,2) NOT NULL,
    sold_at         TIMESTAMP,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
sale_item_id | sale_id | item_id | sale_price | sold_at
-------------|---------|---------|------------|-------------------
1            | 997     | 1909    | 2.50       | 2025-12-12 09:35:04
2            | 996     | 1265    | 19.50      | 2025-12-12 08:47:05
3            | 450     | 1100    | 45.00      | 2025-11-10 15:30:00
```

**Join tracciabilità:**
```sql
-- Da acquisto a vendita
SELECT
    pi.item_id,
    pi.unit_price as cost,
    si.sale_price as revenue,
    si.sale_price - pi.unit_price as profit
FROM ods.purchase_item pi
JOIN ods.sale_item si ON pi.item_id = si.item_id
```

**Fonte:** UNION di:
- `stg_vinted_sale_items`
- `stg_ebay_sale_items`

> ⚠️ **Nota:** Non esiste `stg_manual_sale_items` — il canale Manual/Direct è utilizzato solo per gli acquisti.

---

### 3.5.5 SHIPPING

**Scopo:** Informazioni spedizione

**Schema:**
```sql
CREATE TABLE ods.shipping (
    shipping_id       BIGINT PRIMARY KEY,
    sale_id           BIGINT NOT NULL REFERENCES ods.sale(sale_id),
    tracking_code     VARCHAR(100),
    carrier           VARCHAR(50),
    dest_country_code VARCHAR REFERENCES ods.geography(country_code),
    price             DECIMAL(10,2) DEFAULT 0,
    shipped_at        TIMESTAMP,
    delivered_at      TIMESTAMP,
    created_at        TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Relazione:** 1:1 con Sale (una spedizione per vendita)

**Dati Esempio:**
```
shipping_id   | sale_id       | tracking_code | dest_country_code | price | delivered_at
--------------|---------------|---------------|-------------------|-------|-------------------
23301575323   | 17039293579   | NULL          | IT                | 0.00  | NULL
23301082615   | 17038827651   | NULL          | FR                | 0.00  | 2025-12-12
```

**Fonte:** UNION di:
- `stg_vinted_sales` (shipping info embedded nella transazione)
- `stg_ebay_shipping`

> ⚠️ **Nota:** Non esiste `stg_manual_shipping` — il canale Manual/Direct è utilizzato solo per gli acquisti.

---

### 3.5.6 CEX_PRICE

**Scopo:** Storico prezzi CEX (riferimento mercato)

**Schema:**
```sql
CREATE TABLE ods.cex_price (
    price_id        INTEGER PRIMARY KEY,
    product_id      INTEGER NOT NULL REFERENCES ods.product(product_id),
    cash_price      DECIMAL(10,2) NOT NULL,
    exchange_price  DECIMAL(10,2) NOT NULL,
    sell_price      DECIMAL(10,2) NOT NULL,
    recorded_at     DATE NOT NULL,
    price_last_changed TIMESTAMP,
    created_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    updated_at      TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
```

**Dati Esempio:**
```
price_id | product_id | cash_price | sell_price | recorded_at
---------|------------|------------|------------|-------------
1        | 178        | 12.00      | 18.00      | 2025-12-20
2        | 178        | 13.00      | 19.00      | 2025-12-15
3        | 18         | 8.00       | 12.00      | 2025-12-20
```

**Fonte:** `stg_cex_prices`

**Join con prodotti:**
```sql
-- Match via cex_box_id
SELECT p.product_name, cp.sell_price
FROM ods.product p
JOIN ods.cex_price cp ON p.product_id = cp.product_id
WHERE cp.recorded_at = (
    SELECT MAX(recorded_at) FROM ods.cex_price WHERE product_id = p.product_id
)
```

---

## 3.6 Integrità Referenziale

### 3.6.1 Chiavi Primarie

| Tabella | PK | Tipo | Tipo Dato | Generazione |
|---------|---|------|-----------|-------------|
| platform | platform_id | Natural | INTEGER | Da PostgreSQL |
| category | category_id | Natural | INTEGER | Da PostgreSQL |
| product | product_id | Natural | INTEGER | Da PostgreSQL |
| customer | customer_id | Natural | BIGINT | Da transazioni (buyer ID piattaforma) |
| geography | country_code | Natural | VARCHAR | Da sorgenti (codice ISO 2-letter) |
| purchase | purchase_id | Natural | BIGINT | Da sorgenti (transaction ID Vinted / PK PostgreSQL) |
| purchase_item | item_id | Natural | BIGINT | Da sorgenti (product_item_id) |
| sale | sale_id | Natural | BIGINT | Da sorgenti (transaction ID Vinted / PK PostgreSQL) |
| sale_item | sale_item_id | Surrogate | INTEGER | `row_number()` |
| shipping | shipping_id | Natural | BIGINT | Da sorgenti (shipment ID Vinted / PK PostgreSQL) |
| cex_price | price_id | Natural | INTEGER | Da CEX |

### 3.6.2 Chiavi Esterne

```
purchase.platform_id          → platform.platform_id
purchase_item.purchase_id     → purchase.purchase_id
purchase_item.product_id      → product.product_id

sale.platform_id              → platform.platform_id
sale.customer_id              → customer.customer_id (NULLABLE)
sale_item.sale_id             → sale.sale_id
sale_item.item_id             → purchase_item.item_id

shipping.sale_id              → sale.sale_id
shipping.dest_country_code    → geography.country_code

product.category_id           → category.category_id
cex_price.product_id          → product.product_id
```

---

## 3.7 Vincoli di Integrità

### Check Constraints
```sql
ALTER TABLE ods.purchase_item
ADD CONSTRAINT chk_unit_price CHECK (unit_price >= 0);

ALTER TABLE ods.sale_item
ADD CONSTRAINT chk_sale_price CHECK (sale_price >= 0);

ALTER TABLE ods.purchase
ADD CONSTRAINT chk_dates CHECK (
    expected_arrival IS NULL OR
    expected_arrival >= purchase_date::date
);
```

### Unique Constraints
```sql
-- Evita duplicati cross-platform
ALTER TABLE ods.purchase
ADD CONSTRAINT uq_platform_order UNIQUE (platform_id, order_number);

-- Un item venduto una sola volta
ALTER TABLE ods.sale_item
ADD CONSTRAINT uq_sale_item UNIQUE (sale_id, item_id);
```

---

## 3.8 Normalizzazione Completa

### Verifica 3NF

**PRODUCT:**
- ❓ `product.cex_box_id` → dipende transitivamente?
- ✅ NO: `cex_box_id` è attributo proprio del prodotto, non derivato

**SALE_ITEM:**
- ❓ `sale_price` → dipende da `item_id` e `sale_id` o solo da uno?
- ✅ Dipende da entrambi: stesso item può essere venduto a prezzi diversi (scontato, ecc.)

**GEOGRAPHY:**
- ❓ `country_name` → dipende da `country_code`?
- ✅ Sì, ma `country_code` fa parte della chiave naturale, quindi 3NF rispettata

---

## 3.9 Riepilogo ODS

### Caratteristiche

✅ **Normalizzato 3NF** - No ridondanza, join multipli richiesti
✅ **Integrato** - UNION di Vinted, eBay, Manual
✅ **Consistente** - FK risolte, vincoli applicati
✅ **Tracciabile** - `item_id` collega purchase → sale
✅ **Estensibile** - Facile aggiungere nuove piattaforme (UNION)

### Limiti per Analisi

❌ Query complesse (molti JOIN)
❌ Performance non ottimale per aggregazioni
❌ Non storicizza cambiamenti dimensioni

➡️ **Soluzione:** Layer DWH con Star Schema
