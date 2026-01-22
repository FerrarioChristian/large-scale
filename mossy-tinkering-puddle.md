# Progettazione Concettuale Data Warehouse - ERP Videogiochi Usati

## 0. Scelte Architetturali

### Approccio: Kimball (Bottom-Up)

**Motivazione della scelta:**

| Aspetto | Kimball (Bottom-Up) | Inmon (Top-Down) |
|---------|---------------------|------------------|
| Approccio | Parti dai requisiti di analisi, crei data mart | Parti da modello enterprise 3NF, poi data mart |
| Schema | Star/Snowflake direttamente | 3NF per DW centrale, poi star per mart |
| Tempo implementazione | Veloce, risultati incrementali | Lungo, richiede modello completo prima |
| Complessità | Minore | Maggiore |

**Perché Kimball è appropriato per questo progetto:**

1. **Requisiti di analisi chiari** - Sappiamo già che vogliamo analizzare Sales e Purchases
2. **Sorgenti limitate** - Solo Vinted API + schema OLTP esistente, non un enterprise complesso
3. **Dimensioni naturalmente conformi** - Prodotto, Tempo, Piattaforma sono già condivisibili tra i fatti
4. **Scope del progetto** - 2 fatti con dimensioni condivise si prestano perfettamente allo schema a stella

### Conformed Dimensions (Dimensioni Conformi)

Le dimensioni **non vengono duplicate** tra i fatti. Si usano **Conformed Dimensions**: dimensioni condivise con stessa chiave, stessi attributi e stesse gerarchie.

**Dimensioni Conformi nel progetto:**
- `DIM_TEMPO` → usata da FACT_SALES e FACT_PURCHASES
- `DIM_PRODOTTO` → usata da FACT_SALES e FACT_PURCHASES
- `DIM_PIATTAFORMA` → usata da FACT_SALES e FACT_PURCHASES
- `DIM_GEOGRAFIA` → usata da entrambi (destinazione in Sales, origine in Purchases)

**Dimensione Specifica:**
- `DIM_CLIENTE` → solo in FACT_SALES (negli acquisti non esiste un "cliente")

**Vantaggio:** Permette **drill-across**, ovvero query che attraversano più fatti usando le stesse dimensioni.

---

## 1. Identificazione Sorgenti Dati

### Sorgenti Esterne (da integrare)

| Sorgente | Tipo | Dati Disponibili |
|----------|------|------------------|
| **Vinted API** | REST API | Transazioni vendita/acquisto, dati buyer/seller, items, spedizioni, fees |
| **CEX API** | Algolia Search | Prezzi di mercato, catalogo prodotti, storico prezzi |

### Sorgenti Interne (schema riconciliato esistente)

| Entità | Ruolo nel DW | Note |
|--------|--------------|------|
| ProductModel, Category | Dimensione Prodotto | Gerarchia categoria→prodotto |
| Platform | Dimensione Piattaforma | MARKETPLACE/DIRECT/STORE |
| Customer | Dimensione Cliente | Username, contatti |
| Shelf | Dimensione Magazzino | Posizione fisica |

---

## 2. Mapping Sorgenti → Schema Riconciliato

### Da Vinted API (Sorgente Principale per Transazioni)

```
VINTED API                          SCHEMA RICONCILIATO
──────────────────────────────────────────────────────────────
transaction.id                  →   VintedTransaction.transactionId
transaction.debit_processed_at  →   Sale.saleDate / Purchase.purchaseDate
transaction.offer.price         →   Sale.salePrice
transaction.buyer_debit.total   →   Purchase.totalPrice

buyer_debit.marketplace_share   →   Sale.fees (commissioni)
buyer_debit.service_fee         →   Sale.fees (parte)
buyer_debit.shipment_price      →   Shipping.price

buyer.country_code, city        →   Geography (nuova dim)
buyer.login                     →   Customer.username
buyer.feedback_reputation       →   Customer (attributo arricchimento)

shipment.carrier                →   Shipping.carrier (nuovo campo)
shipment.tracking_code          →   Shipping.trackingId
shipment.to_address             →   Geography

order.items[]                   →   ProductItem (con fuzzy matching)
  - item.title                  →   ProductModel.name (match)
  - item.price                  →   SaleHistory.salePrice
```

### Da CEX API (Arricchimento Prezzi)

```
CEX API                             SCHEMA RICONCILIATO
──────────────────────────────────────────────────────────────
product.boxId                   →   CexProduct.boxId → ProductModel.cexBoxId
product.cashPriceCalculated     →   CexProduct.cashPriceCalculated
product.sellPrice               →   CexProduct.sellPrice
priceHistory[]                  →   CexPriceHistory (SCD Type 2)
```

---

## 3. Schema di Fatto: SALES

### Granularità
**Una riga per ogni singolo prodotto venduto** (livello SaleHistory, non Sale)

### Misure

| Misura | Descrizione | Additività | Formula/Origine |
|--------|-------------|------------|-----------------|
| `sale_price` | Prezzo vendita item | Additiva | SaleHistory.salePrice |
| `unit_cost` | Costo acquisto item | Additiva | ProductItem.unitPrice |
| `gross_profit` | Margine lordo | Additiva | sale_price - unit_cost |
| `fees` | Commissioni marketplace (allocate) | Additiva | Sale.fees / num_items |
| `packaging_cost` | Costo packaging (allocato) | Additiva | Sale.packagingCost / num_items |
| `sponsorship_cost` | Costo sponsorizzazione (allocato) | Additiva | Sale.sponsorshipCost / num_items |
| `shipping_cost` | Costo spedizione (allocato) | Additiva | Shipping.price / num_items |
| `net_profit` | Profitto netto | Additiva | gross_profit - fees - packaging - sponsorship - shipping |
| `quantity` | Quantità (sempre 1) | Additiva | 1 |
| `days_in_inventory` | Giorni giacenza | Semi-additiva | sale_date - purchase_date |

**Nota su `quantity`:** Anche se sempre = 1 (granularità a singolo item), la misura serve per:
- Uniformità nelle formule: `AVG(sale_price) = SUM(sale_price) / SUM(quantity)` funziona sempre
- Compatibilità con tool BI che si aspettano una misura "contatore"
- Flessibilità futura se la granularità cambiasse (es. bundle)

### Dimensioni Collegate

| Dimensione | Chiave | Cardinalità | Note |
|------------|--------|-------------|------|
| Tempo (Data Vendita) | date_sk | ~365/anno | Quando è avvenuta la vendita |
| Prodotto | product_sk | ~1000 | Quale prodotto è stato venduto |
| Cliente | customer_sk | ~500 | Chi ha comprato |
| Piattaforma | platform_sk | ~5 | Dove è avvenuta la vendita |
| Geografia | geography_sk | ~50 | Destinazione spedizione |

### Albero degli Attributi - SALES

```
                                FACT_SALES
                                    │
       ┌────────────┬───────────────┼───────────────┬────────────┐
       │            │               │               │            │
   DIM_TEMPO    DIM_PRODOTTO   DIM_CLIENTE    DIM_PIATTAFORMA  DIM_GEOGRAFIA
       │            │               │               │            │
       │            │               │               │            │
   ┌───┴───┐    ┌───┴───┐      ┌───┴───┐      ┌───┴───┐    ┌───┴───┐
   │       │    │       │      │       │      │       │    │       │
  Anno  Mese  Categoria Nome  Segmento Nome   Tipo   Nome  Zona   Paese
   │            │              Cliente        Piatt.        Sped.    │
Trimestre    Modello                                              Città
   │            │
  Mese        SKU
   │
Giorno
```

---

## 4. Schema di Fatto: PURCHASES

### Granularità
**Una riga per ogni singolo prodotto acquistato** (livello ProductItem)

### Misure

| Misura | Descrizione | Additività | Formula/Origine |
|--------|-------------|------------|-----------------|
| `unit_price` | Prezzo acquisto item | Additiva | ProductItem.unitPrice |
| `quantity` | Quantità (sempre 1) | Additiva | 1 |
| `days_to_arrival` | Giorni previsti consegna | Semi-additiva | expectedArrival - purchaseDate |
| `arrival_delay` | Ritardo consegna | Semi-additiva | actualArrival - expectedArrival |
| `total_order_value` | Valore totale ordine | Non additiva | Purchase.totalPrice (solo per contesto) |

### Dimensioni Collegate

| Dimensione | Chiave | Cardinalità | Note |
|------------|--------|-------------|------|
| Tempo (Data Acquisto) | purchase_date_sk | ~365/anno | Quando è stato effettuato l'acquisto |
| Tempo (Data Arrivo) | arrival_date_sk | ~365/anno | Quando è arrivato (può essere NULL) |
| Prodotto | product_sk | ~1000 | Quale prodotto è stato acquistato |
| Piattaforma | platform_sk | ~5 | Da dove è stato acquistato |
| Fornitore (Geografia) | supplier_geo_sk | ~50 | Origine del prodotto |
| Status | status_sk | ~5 | Stato dell'ordine/item |

### Albero degli Attributi - PURCHASES

```
                                FACT_PURCHASES
                                      │
       ┌────────────┬─────────────────┼─────────────────┬────────────┐
       │            │                 │                 │            │
   DIM_TEMPO    DIM_TEMPO        DIM_PRODOTTO    DIM_PIATTAFORMA  DIM_GEOGRAFIA
   (Acquisto)   (Arrivo)              │                 │         (Fornitore)
       │            │                 │                 │            │
   ┌───┴───┐    ┌───┴───┐        ┌───┴───┐        ┌───┴───┐    ┌───┴───┐
  Anno  Mese   Anno  Mese      Categoria Nome     Tipo   Nome  Zona   Paese
   │            │                  │              Piatt.        Sped.    │
Trimestre   Trimestre           Modello                              Città
   │            │                  │
  Mese        Mese               SKU
   │            │
Giorno      Giorno
```

---

## 5. Dimensioni e Gerarchie

### DIM_TEMPO (Dimensione Temporale)

```
Attributi:
- date_key (PK): YYYYMMDD
- full_date: data completa
- day_of_week: 1-7
- day_name: Lunedì, Martedì...
- day_of_month: 1-31
- week_of_year: 1-53
- month_number: 1-12
- month_name: Gennaio, Febbraio...
- quarter: 1-4
- year: 2024, 2025...
- is_weekend: boolean
- is_holiday: boolean (festività italiane)

Gerarchia:
Anno → Trimestre → Mese → Settimana → Giorno
```

### DIM_PRODOTTO (Dimensione Prodotto)

```
Attributi:
- product_sk (PK): surrogate key
- product_id (NK): ProductModel.id
- product_name: nome prodotto
- category_id: id categoria
- category_name: nome categoria
- primary_sku: SKU principale
- region: PAL, NTSC-U, NTSC-J
- shop_price: prezzo vendita shop
- cex_cash_price: prezzo CEX contanti
- cex_sell_price: prezzo vendita CEX
- effective_date, expiration_date, is_current (SCD Type 2)

Gerarchia:
Categoria → Modello Prodotto → SKU/Regione
```

### DIM_CLIENTE (Dimensione Cliente)

```
Attributi:
- customer_sk (PK): surrogate key
- customer_id (NK): Customer.id
- username: nome utente piattaforma
- email: email contatto
- customer_segment: NEW, RETURNING, VIP (derivato)
- first_purchase_date: data primo acquisto
- lifetime_value: LTV calcolato
- vinted_reputation: score reputazione (da Vinted API)
- effective_date, expiration_date, is_current (SCD Type 2)

Gerarchia:
Segmento Cliente → Cliente
```

### DIM_PIATTAFORMA (Dimensione Piattaforma)

```
Attributi:
- platform_sk (PK): surrogate key
- platform_id (NK): Platform.id
- platform_name: Vinted, eBay, Shopify, Diretto
- platform_type: MARKETPLACE, DIRECT, STORE
- commission_rate: tasso commissione medio

Gerarchia:
Tipo Piattaforma → Piattaforma
```

### DIM_GEOGRAFIA (Dimensione Geografia)

```
Attributi:
- geography_sk (PK): surrogate key
- country_code: IT, FR, DE, ES...
- country_name: Italia, Francia...
- city: Milano, Roma, Parigi...
- postal_code: CAP
- shipping_zone: NAZIONALE, EU, EXTRA-EU

Gerarchia:
Zona Spedizione → Paese → Città
```

---

## 6. Strategia Dimensioni Dinamiche (SCD)

### SCD Type 2 - Storicizzazione completa

**DIM_PRODOTTO** per:
- `shop_price` - prezzo può cambiare nel tempo
- `cex_cash_price`, `cex_sell_price` - prezzi di mercato volatili

**DIM_CLIENTE** per:
- `customer_segment` - evolve: NEW → RETURNING → VIP
- `lifetime_value` - aumenta ad ogni acquisto

Implementazione:
- Campi: `effective_date`, `expiration_date`, `is_current`
- Quando cambia un attributo tracciato:
  1. Record esistente: `expiration_date = oggi - 1`, `is_current = FALSE`
  2. Nuovo record: `effective_date = oggi`, `expiration_date = 9999-12-31`, `is_current = TRUE`

### SCD Type 1 - Sovrascrittura

**DIM_CLIENTE**:
- `email`, `phone` - sempre il valore più recente

**DIM_PIATTAFORMA**:
- `commission_rate` - solo valore corrente

### SCD Type 0 - Fissi

**DIM_PRODOTTO**: `product_name`, `category_name`
**DIM_GEOGRAFIA**: tutti gli attributi
**DIM_TEMPO**: tutti gli attributi

---

## 7. Schemi Concettuali Finali (Stella)

### 7.1 Schema a Stella - FACT_SALES

```
                              ┌──────────────────┐
                              │    DIM_TEMPO     │
                              │──────────────────│
                              │ PK date_sk       │
                              │ full_date        │
                              │ month_name       │
                              │ quarter          │
                              │ year             │
                              └────────┬─────────┘
                                       │
                                       │
┌──────────────────┐          ┌────────▼─────────┐          ┌──────────────────┐
│   DIM_PRODOTTO   │          │                  │          │   DIM_CLIENTE    │
│──────────────────│          │   FACT_SALES     │          │──────────────────│
│ PK product_sk    │◄─────────┤                  ├─────────►│ PK customer_sk   │
│ product_name     │          │ PK sale_line_sk  │          │ username         │
│ category_name    │          │ FK date_sk       │          │ customer_segment │
│ shop_price       │          │ FK product_sk    │          │ lifetime_value   │
│ cex_sell_price   │          │ FK customer_sk   │          │ is_current       │
│ is_current       │          │ FK platform_sk   │          └──────────────────┘
└──────────────────┘          │ FK geography_sk  │
                              │                  │
                              │ sale_price       │
┌──────────────────┐          │ unit_cost        │          ┌──────────────────┐
│  DIM_PIATTAFORMA │          │ gross_profit     │          │  DIM_GEOGRAFIA   │
│──────────────────│          │ net_profit       │          │──────────────────│
│ PK platform_sk   │◄─────────┤ quantity         ├─────────►│ PK geography_sk  │
│ platform_name    │          │ days_in_inventory│          │ country_name     │
│ platform_type    │          │                  │          │ city             │
│ commission_rate  │          └──────────────────┘          │ shipping_zone    │
└──────────────────┘                                        └──────────────────┘
```

### 7.2 Schema a Stella - FACT_PURCHASES

```
                    ┌──────────────────┐
                    │  DIM_TEMPO       │
                    │  (Acquisto)      │
                    │──────────────────│
                    │ PK date_sk       │
                    │ full_date        │
                    │ month_name       │
                    │ quarter, year    │
                    └────────┬─────────┘
                             │
┌──────────────────┐         │         ┌──────────────────┐
│  DIM_TEMPO       │         │         │   DIM_PRODOTTO   │
│  (Arrivo)        │         │         │──────────────────│
│──────────────────│         │         │ PK product_sk    │
│ PK date_sk       │         │         │ product_name     │
│ full_date        │    ┌────▼────┐    │ category_name    │
│ month_name       │◄───┤         ├───►│ shop_price       │
│ quarter, year    │    │  FACT   │    │ is_current       │
└──────────────────┘    │PURCHASES│    └──────────────────┘
                        │         │
                        │ PK sk   │
┌──────────────────┐    │FK date  │    ┌──────────────────┐
│  DIM_PIATTAFORMA │    │FK arrivo│    │  DIM_GEOGRAFIA   │
│──────────────────│    │FK prod  │    │  (Fornitore)     │
│ PK platform_sk   │◄───┤FK platf ├───►│──────────────────│
│ platform_name    │    │FK geo   │    │ PK geography_sk  │
│ platform_type    │    │         │    │ country_name     │
│ commission_rate  │    │unit_pric│    │ city             │
└──────────────────┘    │quantity │    │ shipping_zone    │
                        │days_arr │    └──────────────────┘
                        │arr_delay│
                        └─────────┘
```

### 7.3 Vista Integrata - Conformed Dimensions

```
                              ┌─────────────────────────────┐
                              │        DIM_TEMPO            │
                              │      (CONFORME)             │
                              └──────────────┬──────────────┘
                                             │
                    ┌────────────────────────┼────────────────────────┐
                    │                        │                        │
                    ▼                        ▼                        ▼
           ┌───────────────┐        ┌───────────────┐        ┌───────────────┐
           │  FACT_SALES   │        │DIM_PRODOTTO   │        │FACT_PURCHASES │
           │───────────────│        │  (CONFORME)   │        │───────────────│
           │ sale_price    │◄───────┤               ├───────►│ unit_price    │
           │ unit_cost     │        └───────────────┘        │ quantity      │
           │ gross_profit  │                                 │ days_to_arr   │
           │ net_profit    │        ┌───────────────┐        │ arrival_delay │
           │ quantity      │◄───────┤DIM_PIATTAFORMA├───────►│               │
           └───────┬───────┘        │  (CONFORME)   │        └───────┬───────┘
                   │                └───────────────┘                │
                   │                                                 │
                   │                ┌───────────────┐                │
                   │                │DIM_GEOGRAFIA  │                │
                   └───────────────►│  (CONFORME)   │◄───────────────┘
                                    └───────────────┘
                   │
                   │                ┌───────────────┐
                   └───────────────►│ DIM_CLIENTE   │
                                    │ (SOLO SALES)  │
                                    └───────────────┘
```

---

## 8. Schema Logico

### 8.1 Dimensioni

#### DIM_TEMPO
```
DIM_TEMPO (
    date_sk             INTEGER         PRIMARY KEY,    -- Surrogate key (formato YYYYMMDD)
    full_date           DATE            NOT NULL,
    day_of_week         SMALLINT        NOT NULL,       -- 1-7
    day_name            VARCHAR(15)     NOT NULL,       -- Lunedì, Martedì...
    day_of_month        SMALLINT        NOT NULL,       -- 1-31
    week_of_year        SMALLINT        NOT NULL,       -- 1-53
    month_number        SMALLINT        NOT NULL,       -- 1-12
    month_name          VARCHAR(15)     NOT NULL,       -- Gennaio, Febbraio...
    quarter             SMALLINT        NOT NULL,       -- 1-4
    year                SMALLINT        NOT NULL,
    is_weekend          BOOLEAN         NOT NULL,
    is_holiday          BOOLEAN         NOT NULL
)
```

#### DIM_PRODOTTO
```
DIM_PRODOTTO (
    product_sk          INTEGER         PRIMARY KEY,    -- Surrogate key
    product_id          INTEGER         NOT NULL,       -- Natural key (ProductModel.id)
    product_name        VARCHAR(255)    NOT NULL,
    category_id         INTEGER         NOT NULL,
    category_name       VARCHAR(100)    NOT NULL,
    primary_sku         VARCHAR(50),
    region              VARCHAR(20),                    -- PAL, NTSC-U, NTSC-J
    shop_price          DECIMAL(10,2),
    cex_cash_price      DECIMAL(10,2),
    cex_exchange_price  DECIMAL(10,2),
    cex_sell_price      DECIMAL(10,2),
    -- SCD Type 2
    effective_date      DATE            NOT NULL,
    expiration_date     DATE            NOT NULL,       -- 9999-12-31 se corrente
    is_current          BOOLEAN         NOT NULL
)
```

#### DIM_CLIENTE
```
DIM_CLIENTE (
    customer_sk         INTEGER         PRIMARY KEY,    -- Surrogate key
    customer_id         INTEGER         NOT NULL,       -- Natural key (Customer.id)
    username            VARCHAR(100)    NOT NULL,
    email               VARCHAR(255),
    phone               VARCHAR(50),
    customer_segment    VARCHAR(20)     NOT NULL,       -- NEW, RETURNING, VIP
    first_purchase_date DATE,
    lifetime_value      DECIMAL(12,2)   DEFAULT 0,
    total_orders        INTEGER         DEFAULT 0,
    vinted_reputation   DECIMAL(3,2),                   -- 0.00-5.00
    -- SCD Type 2
    effective_date      DATE            NOT NULL,
    expiration_date     DATE            NOT NULL,
    is_current          BOOLEAN         NOT NULL
)
```

#### DIM_PIATTAFORMA
```
DIM_PIATTAFORMA (
    platform_sk         INTEGER         PRIMARY KEY,    -- Surrogate key
    platform_id         INTEGER         NOT NULL,       -- Natural key (Platform.id)
    platform_name       VARCHAR(50)     NOT NULL,       -- Vinted, eBay, Shopify, Diretto
    platform_type       VARCHAR(20)     NOT NULL,       -- MARKETPLACE, DIRECT, STORE
    commission_rate     DECIMAL(5,4)                    -- es. 0.0500 = 5%
)
```

#### DIM_GEOGRAFIA
```
DIM_GEOGRAFIA (
    geography_sk        INTEGER         PRIMARY KEY,    -- Surrogate key
    country_code        CHAR(2)         NOT NULL,       -- IT, FR, DE, ES...
    country_name        VARCHAR(100)    NOT NULL,
    city                VARCHAR(100),
    postal_code         VARCHAR(20),
    shipping_zone       VARCHAR(20)     NOT NULL        -- NAZIONALE, EU, EXTRA_EU
)
```

### 8.2 Fatti

#### FACT_SALES
```
FACT_SALES (
    sale_line_sk        BIGINT          PRIMARY KEY,    -- Surrogate key

    -- Chiavi esterne (dimensioni)
    date_sk             INTEGER         NOT NULL,       -- FK → DIM_TEMPO
    product_sk          INTEGER         NOT NULL,       -- FK → DIM_PRODOTTO
    customer_sk         INTEGER         NOT NULL,       -- FK → DIM_CLIENTE
    platform_sk         INTEGER         NOT NULL,       -- FK → DIM_PIATTAFORMA
    geography_sk        INTEGER         NOT NULL,       -- FK → DIM_GEOGRAFIA

    -- Degenerate dimensions (identificatori transazione)
    sale_id             INTEGER         NOT NULL,       -- ID vendita originale
    sale_history_id     INTEGER         NOT NULL,       -- ID SaleHistory originale

    -- Misure
    sale_price          DECIMAL(10,2)   NOT NULL,
    unit_cost           DECIMAL(10,2)   NOT NULL,
    gross_profit        DECIMAL(10,2)   NOT NULL,       -- sale_price - unit_cost
    fees                DECIMAL(10,2)   NOT NULL,       -- commissioni allocate
    packaging_cost      DECIMAL(10,2)   NOT NULL,
    sponsorship_cost    DECIMAL(10,2)   NOT NULL,
    shipping_cost       DECIMAL(10,2)   NOT NULL,
    net_profit          DECIMAL(10,2)   NOT NULL,       -- gross - tutti i costi
    quantity            INTEGER         NOT NULL DEFAULT 1,
    days_in_inventory   INTEGER,                        -- può essere NULL se dato mancante

    -- Vincoli
    FOREIGN KEY (date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (product_sk) REFERENCES DIM_PRODOTTO(product_sk),
    FOREIGN KEY (customer_sk) REFERENCES DIM_CLIENTE(customer_sk),
    FOREIGN KEY (platform_sk) REFERENCES DIM_PIATTAFORMA(platform_sk),
    FOREIGN KEY (geography_sk) REFERENCES DIM_GEOGRAFIA(geography_sk)
)
```

#### FACT_PURCHASES
```
FACT_PURCHASES (
    purchase_line_sk    BIGINT          PRIMARY KEY,    -- Surrogate key

    -- Chiavi esterne (dimensioni)
    purchase_date_sk    INTEGER         NOT NULL,       -- FK → DIM_TEMPO (data acquisto)
    arrival_date_sk     INTEGER,                        -- FK → DIM_TEMPO (data arrivo, nullable)
    product_sk          INTEGER         NOT NULL,       -- FK → DIM_PRODOTTO
    platform_sk         INTEGER         NOT NULL,       -- FK → DIM_PIATTAFORMA
    supplier_geo_sk     INTEGER,                        -- FK → DIM_GEOGRAFIA (origine)

    -- Degenerate dimensions
    purchase_id         INTEGER         NOT NULL,       -- ID acquisto originale
    product_item_id     INTEGER         NOT NULL,       -- ID ProductItem originale
    order_number        VARCHAR(100)    NOT NULL,
    tracking_code       VARCHAR(100),

    -- Misure
    unit_price          DECIMAL(10,2)   NOT NULL,
    quantity            INTEGER         NOT NULL DEFAULT 1,
    days_to_arrival     INTEGER,                        -- expected - purchase date
    arrival_delay       INTEGER,                        -- actual - expected

    -- Attributi descrittivi (snapshot)
    purchase_status     VARCHAR(20)     NOT NULL,       -- TO_BE_REGISTERED, INCOMING, ARRIVED...
    item_status         VARCHAR(20)     NOT NULL,       -- IN_STOCK, SOLD, REFUNDED...
    is_problematic      BOOLEAN         NOT NULL DEFAULT FALSE,

    -- Vincoli
    FOREIGN KEY (purchase_date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (arrival_date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (product_sk) REFERENCES DIM_PRODOTTO(product_sk),
    FOREIGN KEY (platform_sk) REFERENCES DIM_PIATTAFORMA(platform_sk),
    FOREIGN KEY (supplier_geo_sk) REFERENCES DIM_GEOGRAFIA(geography_sk)
)
```

### 8.3 Diagramma ER Logico

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              SCHEMA LOGICO DW                               │
└─────────────────────────────────────────────────────────────────────────────┘

                              ┌─────────────────┐
                              │   DIM_TEMPO     │
                              ├─────────────────┤
                              │ PK date_sk      │
                              │    full_date    │
                              │    day_name     │
                              │    month_name   │
                              │    quarter      │
                              │    year         │
                              │    is_weekend   │
                              │    is_holiday   │
                              └────────┬────────┘
                                       │
              ┌────────────────────────┼────────────────────────┐
              │ (date_sk)              │ (purchase_date_sk,     │
              │                        │  arrival_date_sk)      │
              ▼                        │                        ▼
┌─────────────────────┐               │               ┌─────────────────────┐
│    FACT_SALES       │               │               │   FACT_PURCHASES    │
├─────────────────────┤               │               ├─────────────────────┤
│ PK sale_line_sk     │               │               │ PK purchase_line_sk │
│ FK date_sk          │               │               │ FK purchase_date_sk │
│ FK product_sk       │◄──────────────┼──────────────►│ FK arrival_date_sk  │
│ FK customer_sk      │               │               │ FK product_sk       │
│ FK platform_sk      │◄──────────────┼──────────────►│ FK platform_sk      │
│ FK geography_sk     │◄──────────────┼──────────────►│ FK supplier_geo_sk  │
│    sale_id          │               │               │    purchase_id      │
│    sale_history_id  │               │               │    product_item_id  │
│    sale_price       │               │               │    order_number     │
│    unit_cost        │               │               │    unit_price       │
│    gross_profit     │               │               │    quantity         │
│    net_profit       │               │               │    days_to_arrival  │
│    quantity         │               │               │    arrival_delay    │
│    days_in_inventory│               │               │    purchase_status  │
└─────────┬───────────┘               │               └──────────┬──────────┘
          │                           │                          │
          │         ┌─────────────────┴─────────────────┐        │
          │         │                                   │        │
          │         ▼                                   ▼        │
          │  ┌─────────────────┐               ┌─────────────────┐
          │  │  DIM_PRODOTTO   │               │ DIM_PIATTAFORMA │
          │  ├─────────────────┤               ├─────────────────┤
          │  │ PK product_sk   │               │ PK platform_sk  │
          │  │    product_id   │               │    platform_id  │
          │  │    product_name │               │    platform_name│
          │  │    category_name│               │    platform_type│
          │  │    shop_price   │               │    commission_  │
          │  │    cex_*_price  │               │        rate     │
          │  │    effective_   │               └─────────────────┘
          │  │        date     │
          │  │    is_current   │
          │  └─────────────────┘
          │
          │                     ┌─────────────────┐
          │                     │  DIM_GEOGRAFIA  │
          └────────────────────►├─────────────────┤
                                │ PK geography_sk │
                                │    country_code │
                                │    country_name │
                                │    city         │
                                │    shipping_zone│
                                └─────────────────┘

          │
          ▼
┌─────────────────┐
│  DIM_CLIENTE    │
├─────────────────┤
│ PK customer_sk  │
│    customer_id  │
│    username     │
│    customer_    │
│        segment  │
│    lifetime_    │
│        value    │
│    effective_   │
│        date     │
│    is_current   │
└─────────────────┘
(Solo per FACT_SALES)
```

### 8.4 DDL SQL (per import in Visual Paradigm)

```sql
-- ============================================
-- DATA WAREHOUSE - SCHEMA LOGICO
-- Import in Visual Paradigm: Tools > DB > Reverse Database
-- ============================================

-- ============================================
-- DIMENSIONI
-- ============================================

CREATE TABLE DIM_TEMPO (
    date_sk             INTEGER         PRIMARY KEY,
    full_date           DATE            NOT NULL,
    day_of_week         SMALLINT        NOT NULL,
    day_name            VARCHAR(15)     NOT NULL,
    day_of_month        SMALLINT        NOT NULL,
    week_of_year        SMALLINT        NOT NULL,
    month_number        SMALLINT        NOT NULL,
    month_name          VARCHAR(15)     NOT NULL,
    quarter             SMALLINT        NOT NULL,
    year                SMALLINT        NOT NULL,
    is_weekend          BOOLEAN         NOT NULL,
    is_holiday          BOOLEAN         NOT NULL
);

CREATE TABLE DIM_PRODOTTO (
    product_sk          INTEGER         PRIMARY KEY,
    product_id          INTEGER         NOT NULL,
    product_name        VARCHAR(255)    NOT NULL,
    category_id         INTEGER         NOT NULL,
    category_name       VARCHAR(100)    NOT NULL,
    primary_sku         VARCHAR(50),
    region              VARCHAR(20),
    shop_price          DECIMAL(10,2),
    cex_cash_price      DECIMAL(10,2),
    cex_exchange_price  DECIMAL(10,2),
    cex_sell_price      DECIMAL(10,2),
    effective_date      DATE            NOT NULL,
    expiration_date     DATE            NOT NULL,
    is_current          BOOLEAN         NOT NULL
);

CREATE TABLE DIM_CLIENTE (
    customer_sk         INTEGER         PRIMARY KEY,
    customer_id         INTEGER         NOT NULL,
    username            VARCHAR(100)    NOT NULL,
    email               VARCHAR(255),
    phone               VARCHAR(50),
    customer_segment    VARCHAR(20)     NOT NULL,
    first_purchase_date DATE,
    lifetime_value      DECIMAL(12,2)   DEFAULT 0,
    total_orders        INTEGER         DEFAULT 0,
    vinted_reputation   DECIMAL(3,2),
    effective_date      DATE            NOT NULL,
    expiration_date     DATE            NOT NULL,
    is_current          BOOLEAN         NOT NULL
);

CREATE TABLE DIM_PIATTAFORMA (
    platform_sk         INTEGER         PRIMARY KEY,
    platform_id         INTEGER         NOT NULL,
    platform_name       VARCHAR(50)     NOT NULL,
    platform_type       VARCHAR(20)     NOT NULL,
    commission_rate     DECIMAL(5,4)
);

CREATE TABLE DIM_GEOGRAFIA (
    geography_sk        INTEGER         PRIMARY KEY,
    country_code        CHAR(2)         NOT NULL,
    country_name        VARCHAR(100)    NOT NULL,
    city                VARCHAR(100),
    postal_code         VARCHAR(20),
    shipping_zone       VARCHAR(20)     NOT NULL
);

-- ============================================
-- FATTI
-- ============================================

CREATE TABLE FACT_SALES (
    sale_line_sk        BIGINT          PRIMARY KEY,
    date_sk             INTEGER         NOT NULL,
    product_sk          INTEGER         NOT NULL,
    customer_sk         INTEGER         NOT NULL,
    platform_sk         INTEGER         NOT NULL,
    geography_sk        INTEGER         NOT NULL,
    sale_id             INTEGER         NOT NULL,
    sale_history_id     INTEGER         NOT NULL,
    sale_price          DECIMAL(10,2)   NOT NULL,
    unit_cost           DECIMAL(10,2)   NOT NULL,
    gross_profit        DECIMAL(10,2)   NOT NULL,
    fees                DECIMAL(10,2)   NOT NULL,
    packaging_cost      DECIMAL(10,2)   NOT NULL,
    sponsorship_cost    DECIMAL(10,2)   NOT NULL,
    shipping_cost       DECIMAL(10,2)   NOT NULL,
    net_profit          DECIMAL(10,2)   NOT NULL,
    quantity            INTEGER         NOT NULL DEFAULT 1,
    days_in_inventory   INTEGER,
    FOREIGN KEY (date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (product_sk) REFERENCES DIM_PRODOTTO(product_sk),
    FOREIGN KEY (customer_sk) REFERENCES DIM_CLIENTE(customer_sk),
    FOREIGN KEY (platform_sk) REFERENCES DIM_PIATTAFORMA(platform_sk),
    FOREIGN KEY (geography_sk) REFERENCES DIM_GEOGRAFIA(geography_sk)
);

CREATE TABLE FACT_PURCHASES (
    purchase_line_sk    BIGINT          PRIMARY KEY,
    purchase_date_sk    INTEGER         NOT NULL,
    arrival_date_sk     INTEGER,
    product_sk          INTEGER         NOT NULL,
    platform_sk         INTEGER         NOT NULL,
    supplier_geo_sk     INTEGER,
    purchase_id         INTEGER         NOT NULL,
    product_item_id     INTEGER         NOT NULL,
    order_number        VARCHAR(100)    NOT NULL,
    tracking_code       VARCHAR(100),
    unit_price          DECIMAL(10,2)   NOT NULL,
    quantity            INTEGER         NOT NULL DEFAULT 1,
    days_to_arrival     INTEGER,
    arrival_delay       INTEGER,
    purchase_status     VARCHAR(20)     NOT NULL,
    item_status         VARCHAR(20)     NOT NULL,
    is_problematic      BOOLEAN         NOT NULL DEFAULT FALSE,
    FOREIGN KEY (purchase_date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (arrival_date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (product_sk) REFERENCES DIM_PRODOTTO(product_sk),
    FOREIGN KEY (platform_sk) REFERENCES DIM_PIATTAFORMA(platform_sk),
    FOREIGN KEY (supplier_geo_sk) REFERENCES DIM_GEOGRAFIA(geography_sk)
);
```

**Come importare in Visual Paradigm:**
1. Salva il DDL come file `.sql`
2. In VP: `Tools > DB > Reverse Database...`
3. Seleziona "Generic JDBC" o il DB che preferisci
4. Scegli "Reverse from DDL file"
5. VP genera automaticamente l'ERD con relazioni

### 8.5 Indici Consigliati

```
-- Indici su FACT_SALES (per performance query)
CREATE INDEX idx_fact_sales_date ON FACT_SALES(date_sk);
CREATE INDEX idx_fact_sales_product ON FACT_SALES(product_sk);
CREATE INDEX idx_fact_sales_customer ON FACT_SALES(customer_sk);
CREATE INDEX idx_fact_sales_platform ON FACT_SALES(platform_sk);
CREATE INDEX idx_fact_sales_geography ON FACT_SALES(geography_sk);

-- Indici composti per query frequenti
CREATE INDEX idx_fact_sales_date_platform ON FACT_SALES(date_sk, platform_sk);
CREATE INDEX idx_fact_sales_date_product ON FACT_SALES(date_sk, product_sk);

-- Indici su FACT_PURCHASES
CREATE INDEX idx_fact_purchases_date ON FACT_PURCHASES(purchase_date_sk);
CREATE INDEX idx_fact_purchases_product ON FACT_PURCHASES(product_sk);
CREATE INDEX idx_fact_purchases_platform ON FACT_PURCHASES(platform_sk);

-- Indici su dimensioni per SCD
CREATE INDEX idx_dim_prodotto_current ON DIM_PRODOTTO(is_current);
CREATE INDEX idx_dim_cliente_current ON DIM_CLIENTE(is_current);
CREATE INDEX idx_dim_prodotto_nk ON DIM_PRODOTTO(product_id, is_current);
CREATE INDEX idx_dim_cliente_nk ON DIM_CLIENTE(customer_id, is_current);
```

---

## 9. Analisi Possibili

### Con FACT_SALES:
- Profitto netto per categoria/mese/piattaforma
- Marginalità per prodotto e trend temporale
- Performance vendite per zona geografica
- Analisi clienti: segmentazione, LTV, frequenza acquisto
- Benchmark prezzi vendita vs prezzi CEX mercato
- Incidenza costi (fees, packaging, spedizione) sul margine

### Con FACT_PURCHASES:
- Costo medio acquisto per categoria/piattaforma
- Analisi tempi consegna e ritardi per fornitore/zona
- Trend prezzi acquisto nel tempo
- Correlazione prezzo acquisto → prezzo vendita
- Analisi rotazione magazzino (giorni giacenza)

### Cross-Fact (drill-across):
- Ciclo completo: acquisto → giacenza → vendita → profitto
- Confronto margine per canale acquisto vs canale vendita

---

## 10. Analisi Drill-Across Avanzate

Le seguenti query sfruttano le **Conformed Dimensions** per incrociare dati tra FACT_SALES e FACT_PURCHASES.

### 10.1 Analisi Margine per Prodotto (Ciclo Completo)

Calcola il margine reale considerando costo acquisto e ricavo vendita per ogni prodotto.

```sql
-- Margine effettivo per categoria: confronto costi acquisto vs ricavi vendita
WITH acquisti AS (
    SELECT
        p.category_name,
        p.product_name,
        SUM(fp.unit_price) AS total_costo_acquisto,
        SUM(fp.quantity) AS qty_acquistata
    FROM FACT_PURCHASES fp
    JOIN DIM_PRODOTTO p ON fp.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY p.category_name, p.product_name
),
vendite AS (
    SELECT
        p.category_name,
        p.product_name,
        SUM(fs.sale_price) AS total_ricavo,
        SUM(fs.unit_cost) AS total_costo_venduto,
        SUM(fs.net_profit) AS total_profitto_netto,
        SUM(fs.quantity) AS qty_venduta,
        AVG(fs.days_in_inventory) AS media_giorni_giacenza
    FROM FACT_SALES fs
    JOIN DIM_PRODOTTO p ON fs.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY p.category_name, p.product_name
)
SELECT
    COALESCE(a.category_name, v.category_name) AS categoria,
    COALESCE(a.product_name, v.product_name) AS prodotto,
    a.qty_acquistata,
    v.qty_venduta,
    a.qty_acquistata - COALESCE(v.qty_venduta, 0) AS giacenza_residua,
    a.total_costo_acquisto,
    v.total_ricavo,
    v.total_profitto_netto,
    ROUND(v.total_profitto_netto / NULLIF(v.total_ricavo, 0) * 100, 2) AS margine_percentuale,
    v.media_giorni_giacenza
FROM acquisti a
FULL OUTER JOIN vendite v
    ON a.category_name = v.category_name
    AND a.product_name = v.product_name
ORDER BY margine_percentuale DESC NULLS LAST;
```

### 10.2 Analisi Performance Piattaforma (Acquisto vs Vendita)

Confronta dove si compra vs dove si vende per identificare arbitraggi.

```sql
-- Performance cross-platform: dove compriamo vs dove vendiamo
WITH acquisti_platform AS (
    SELECT
        pl.platform_name AS piattaforma_acquisto,
        p.category_name,
        SUM(fp.unit_price) AS costo_totale,
        SUM(fp.quantity) AS qty_acquistata,
        AVG(fp.unit_price) AS prezzo_medio_acquisto
    FROM FACT_PURCHASES fp
    JOIN DIM_PIATTAFORMA pl ON fp.platform_sk = pl.platform_sk
    JOIN DIM_PRODOTTO p ON fp.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY pl.platform_name, p.category_name
),
vendite_platform AS (
    SELECT
        pl.platform_name AS piattaforma_vendita,
        p.category_name,
        SUM(fs.sale_price) AS ricavo_totale,
        SUM(fs.net_profit) AS profitto_netto,
        SUM(fs.quantity) AS qty_venduta,
        AVG(fs.sale_price) AS prezzo_medio_vendita
    FROM FACT_SALES fs
    JOIN DIM_PIATTAFORMA pl ON fs.platform_sk = pl.platform_sk
    JOIN DIM_PRODOTTO p ON fs.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY pl.platform_name, p.category_name
)
SELECT
    a.piattaforma_acquisto,
    v.piattaforma_vendita,
    a.category_name AS categoria,
    a.prezzo_medio_acquisto,
    v.prezzo_medio_vendita,
    v.prezzo_medio_vendita - a.prezzo_medio_acquisto AS spread_medio,
    ROUND((v.prezzo_medio_vendita - a.prezzo_medio_acquisto) /
          NULLIF(a.prezzo_medio_acquisto, 0) * 100, 2) AS spread_percentuale,
    a.qty_acquistata,
    v.qty_venduta
FROM acquisti_platform a
CROSS JOIN vendite_platform v
WHERE a.category_name = v.category_name
ORDER BY spread_percentuale DESC;
```

### 10.3 Analisi Temporale: Trend Acquisti vs Vendite

Analizza la stagionalità e il rapporto tra volumi acquistati e venduti nel tempo.

```sql
-- Trend mensile: acquisti vs vendite per identificare stagionalità
WITH monthly_purchases AS (
    SELECT
        t.year,
        t.month_number,
        t.month_name,
        SUM(fp.unit_price) AS valore_acquisti,
        SUM(fp.quantity) AS qty_acquisti
    FROM FACT_PURCHASES fp
    JOIN DIM_TEMPO t ON fp.purchase_date_sk = t.date_sk
    GROUP BY t.year, t.month_number, t.month_name
),
monthly_sales AS (
    SELECT
        t.year,
        t.month_number,
        t.month_name,
        SUM(fs.sale_price) AS valore_vendite,
        SUM(fs.net_profit) AS profitto_netto,
        SUM(fs.quantity) AS qty_vendite
    FROM FACT_SALES fs
    JOIN DIM_TEMPO t ON fs.date_sk = t.date_sk
    GROUP BY t.year, t.month_number, t.month_name
)
SELECT
    COALESCE(p.year, s.year) AS anno,
    COALESCE(p.month_name, s.month_name) AS mese,
    p.valore_acquisti,
    s.valore_vendite,
    s.profitto_netto,
    p.qty_acquisti,
    s.qty_vendite,
    s.qty_vendite - COALESCE(p.qty_acquisti, 0) AS delta_qty,
    -- Rapporto sell-through
    ROUND(s.qty_vendite::DECIMAL / NULLIF(p.qty_acquisti, 0) * 100, 2) AS sell_through_rate
FROM monthly_purchases p
FULL OUTER JOIN monthly_sales s
    ON p.year = s.year AND p.month_number = s.month_number
ORDER BY anno, COALESCE(p.month_number, s.month_number);
```

### 10.4 Analisi Rotazione Inventario per Categoria e Geografia

Combina dati di acquisto e vendita per calcolare metriche di rotazione.

```sql
-- Rotazione inventario: tempo medio da acquisto a vendita per categoria e zona
WITH inventory_metrics AS (
    SELECT
        p.category_name,
        g.shipping_zone,
        g.country_name,
        AVG(fs.days_in_inventory) AS media_giorni_giacenza,
        MIN(fs.days_in_inventory) AS min_giorni,
        MAX(fs.days_in_inventory) AS max_giorni,
        STDDEV(fs.days_in_inventory) AS stddev_giorni,
        SUM(fs.quantity) AS qty_venduta,
        SUM(fs.net_profit) AS profitto_totale
    FROM FACT_SALES fs
    JOIN DIM_PRODOTTO p ON fs.product_sk = p.product_sk AND p.is_current = TRUE
    JOIN DIM_GEOGRAFIA g ON fs.geography_sk = g.geography_sk
    WHERE fs.days_in_inventory IS NOT NULL
    GROUP BY p.category_name, g.shipping_zone, g.country_name
),
purchase_delays AS (
    SELECT
        p.category_name,
        g.shipping_zone,
        AVG(fp.days_to_arrival) AS media_giorni_consegna,
        AVG(fp.arrival_delay) AS media_ritardo
    FROM FACT_PURCHASES fp
    JOIN DIM_PRODOTTO p ON fp.product_sk = p.product_sk AND p.is_current = TRUE
    JOIN DIM_GEOGRAFIA g ON fp.supplier_geo_sk = g.geography_sk
    WHERE fp.days_to_arrival IS NOT NULL
    GROUP BY p.category_name, g.shipping_zone
)
SELECT
    im.category_name AS categoria,
    im.shipping_zone AS zona_vendita,
    im.country_name AS paese,
    im.media_giorni_giacenza,
    pd.media_giorni_consegna AS media_giorni_approvvigionamento,
    im.media_giorni_giacenza + COALESCE(pd.media_giorni_consegna, 0) AS ciclo_totale_giorni,
    im.qty_venduta,
    im.profitto_totale,
    -- Profitto per giorno di giacenza (efficienza capitale)
    ROUND(im.profitto_totale / NULLIF(im.media_giorni_giacenza * im.qty_venduta, 0), 2)
        AS profitto_per_giorno_item
FROM inventory_metrics im
LEFT JOIN purchase_delays pd
    ON im.category_name = pd.category_name
    AND im.shipping_zone = pd.shipping_zone
ORDER BY profitto_per_giorno_item DESC NULLS LAST;
```

### 10.5 Analisi Clienti: Correlazione Valore e Prodotti Acquistati

Identifica quali categorie di prodotto generano clienti ad alto valore.

```sql
-- Analisi clienti: quali categorie generano i clienti migliori
WITH customer_category_stats AS (
    SELECT
        c.customer_sk,
        c.username,
        c.customer_segment,
        c.lifetime_value,
        p.category_name,
        SUM(fs.sale_price) AS spesa_categoria,
        SUM(fs.quantity) AS qty_categoria,
        COUNT(DISTINCT fs.sale_id) AS num_ordini_categoria
    FROM FACT_SALES fs
    JOIN DIM_CLIENTE c ON fs.customer_sk = c.customer_sk AND c.is_current = TRUE
    JOIN DIM_PRODOTTO p ON fs.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY c.customer_sk, c.username, c.customer_segment, c.lifetime_value, p.category_name
)
SELECT
    category_name AS categoria,
    customer_segment AS segmento,
    COUNT(DISTINCT customer_sk) AS num_clienti,
    AVG(lifetime_value) AS ltv_medio_clienti,
    SUM(spesa_categoria) AS spesa_totale_categoria,
    AVG(spesa_categoria) AS spesa_media_per_cliente,
    SUM(qty_categoria) AS qty_totale,
    AVG(num_ordini_categoria) AS media_ordini_per_cliente
FROM customer_category_stats
GROUP BY category_name, customer_segment
ORDER BY categoria,
    CASE customer_segment
        WHEN 'VIP' THEN 1
        WHEN 'RETURNING' THEN 2
        WHEN 'NEW' THEN 3
    END;
```

---

## 11. Glossario dei Requisiti

### 11.1 Termini di Business

| Termine | Definizione | Sinonimi |
|---------|-------------|----------|
| **Vendita (Sale)** | Transazione di cessione di uno o più prodotti a un cliente, con relativo incasso. Una vendita può contenere più item. | Ordine di vendita, Transazione |
| **Acquisto (Purchase)** | Transazione di approvvigionamento di prodotti da un fornitore/marketplace. Un acquisto può contenere più item. | Ordine di acquisto, Rifornimento |
| **Item** | Singola unità fisica di un prodotto. Ogni item ha un proprio costo di acquisto e può essere venduto una sola volta. | ProductItem, Unità, Pezzo |
| **Prodotto (ProductModel)** | Modello/tipologia di articolo (es. "FIFA 24 PS5"). Un prodotto può avere molti item in magazzino. | Modello, Articolo, SKU |
| **Categoria** | Raggruppamento di prodotti per tipo (es. "Giochi PS5", "Giochi Switch"). | Famiglia prodotto |
| **Piattaforma** | Canale di vendita o acquisto (Vinted, eBay, Vendita Diretta, Shop Online). | Marketplace, Canale |
| **Cliente** | Acquirente dei prodotti. Identificato da username sulla piattaforma. | Buyer, Customer |
| **Fornitore** | Venditore da cui si acquistano i prodotti. Non tracciato esplicitamente, inferito dalla piattaforma di acquisto. | Seller, Supplier |
| **Giacenza** | Tempo che un item rimane in magazzino tra acquisto e vendita. | Tempo di stoccaggio, Inventory days |
| **Scaffale (Shelf)** | Posizione fisica nel magazzino dove è stoccato un item. | Ubicazione, Location |

### 11.2 Metriche e KPI

| Metrica | Definizione | Formula | Additività |
|---------|-------------|---------|------------|
| **Prezzo di vendita** | Importo incassato per singolo item venduto | `SaleHistory.salePrice` | Additiva |
| **Costo di acquisto** | Importo pagato per singolo item acquistato | `ProductItem.unitPrice` | Additiva |
| **Margine Lordo** | Differenza tra prezzo vendita e costo acquisto | `sale_price - unit_cost` | Additiva |
| **Fees/Commissioni** | Commissioni trattenute dal marketplace sulla vendita | `Sale.fees / num_items` (allocate) | Additiva |
| **Costo Packaging** | Costo materiali imballaggio per la spedizione | `Sale.packagingCost / num_items` | Additiva |
| **Costo Sponsorizzazione** | Costo per promuovere l'inserzione sul marketplace | `Sale.sponsorshipCost / num_items` | Additiva |
| **Costo Spedizione** | Costo del corriere per la consegna | `Shipping.price / num_items` | Additiva |
| **Profitto Netto** | Guadagno effettivo dopo tutti i costi | `gross_profit - fees - packaging - sponsorship - shipping` | Additiva |
| **Margine Percentuale** | Rapporto tra profitto e ricavo | `net_profit / sale_price * 100` | Non additiva |
| **Giorni Giacenza** | Numero di giorni tra acquisto e vendita dell'item | `sale_date - purchase_date` | Semi-additiva (media) |
| **Giorni Consegna** | Numero di giorni previsti per ricevere l'acquisto | `expected_arrival - purchase_date` | Semi-additiva |
| **Ritardo Consegna** | Differenza tra arrivo effettivo e previsto | `actual_arrival - expected_arrival` | Semi-additiva |
| **Quantità** | Numero di item (sempre 1 per granularità scelta) | `1` | Additiva |
| **Lifetime Value (LTV)** | Valore totale generato da un cliente | `SUM(sale_price) per cliente` | Additiva |
| **Sell-Through Rate** | Rapporto tra venduto e acquistato in un periodo | `qty_venduta / qty_acquistata * 100` | Non additiva |

### 11.3 Dimensioni di Analisi

| Dimensione | Descrizione | Granularità | Gerarchia |
|------------|-------------|-------------|-----------|
| **Tempo** | Quando è avvenuta la transazione | Giorno | Anno → Trimestre → Mese → Settimana → Giorno |
| **Prodotto** | Quale articolo è stato venduto/acquistato | Modello prodotto | Categoria → Prodotto → SKU/Regione |
| **Cliente** | Chi ha acquistato | Cliente singolo | Segmento → Cliente |
| **Piattaforma** | Dove è avvenuta la transazione | Piattaforma singola | Tipo Piattaforma → Piattaforma |
| **Geografia** | Origine (acquisto) o destinazione (vendita) | Città | Zona Spedizione → Paese → Città |

### 11.4 Segmentazione Clienti

| Segmento | Definizione | Regola di Classificazione |
|----------|-------------|---------------------------|
| **NEW** | Cliente al primo acquisto | `total_orders = 1` |
| **RETURNING** | Cliente con acquisti ripetuti | `total_orders > 1 AND total_orders < 10` |
| **VIP** | Cliente ad alto valore | `total_orders >= 10 OR lifetime_value > soglia` |

### 11.5 Stati e Ciclo di Vita

#### Stati Acquisto (Purchase)
| Stato | Descrizione |
|-------|-------------|
| `TO_BE_REGISTERED` | Acquisto creato, in attesa di registrazione item |
| `INCOMING` | Merce in transito |
| `ARRIVED` | Merce arrivata, pronta per stoccaggio |
| `LATE` | Consegna in ritardo rispetto alla data prevista |
| `CANCELED` | Acquisto annullato |

#### Stati Item (ProductItem)
| Stato | Descrizione |
|-------|-------------|
| `INCOMING` | Item in arrivo, non ancora disponibile |
| `IN_STOCK` | Item in magazzino, disponibile per vendita |
| `SOLD` | Item venduto |
| `REFUNDED` | Item rimborsato dopo vendita |
| `RETURNED` | Item restituito al fornitore |
| `LOST` | Item perso/danneggiato |

### 11.6 Zone di Spedizione

| Zona | Descrizione | Paesi Esempio |
|------|-------------|---------------|
| `NAZIONALE` | Spedizioni in Italia | IT |
| `EU` | Spedizioni Unione Europea | FR, DE, ES, NL, BE, AT, ... |
| `EXTRA_EU` | Spedizioni extra UE | UK, CH, US, ... |

### 11.7 Tipi di Piattaforma

| Tipo | Descrizione | Esempi |
|------|-------------|--------|
| `MARKETPLACE` | Piattaforme terze con commissioni | Vinted, eBay |
| `DIRECT` | Vendite dirette senza intermediari | Vendita in negozio, Fiere |
| `STORE` | E-commerce proprietario | Shop online proprio |

### 11.8 Regole di Business

| Regola | Descrizione |
|--------|-------------|
| **RB-01** | Un item può essere venduto una sola volta. Dopo la vendita passa a stato SOLD. |
| **RB-02** | Il profitto netto viene calcolato allocando i costi della transazione equamente tra gli item. |
| **RB-03** | La giacenza (days_in_inventory) viene calcolata solo per item venduti, come differenza tra data vendita e data acquisto. |
| **RB-04** | Un cliente viene classificato come VIP se ha effettuato almeno 10 ordini O se il suo LTV supera una soglia configurabile. |
| **RB-05** | Le commissioni marketplace variano per piattaforma e vengono registrate nel campo `fees` della vendita. |
| **RB-06** | I prezzi CEX vengono aggiornati periodicamente e storicizzati per analisi di benchmark. |
| **RB-07** | Le dimensioni Prodotto e Cliente sono SCD Type 2: le variazioni di prezzo shop e segmento cliente vengono storicizzate. |

### 11.9 Requisiti di Analisi

| ID | Requisito | Fatto | Dimensioni Coinvolte | Priorità |
|----|-----------|-------|----------------------|----------|
| **RA-01** | Analizzare il profitto netto per categoria e mese | SALES | Tempo, Prodotto | Alta |
| **RA-02** | Confrontare performance di vendita tra piattaforme | SALES | Piattaforma, Tempo | Alta |
| **RA-03** | Identificare i prodotti con margine più alto/basso | SALES | Prodotto | Alta |
| **RA-04** | Analizzare la rotazione del magazzino per categoria | SALES + PURCHASES | Prodotto, Tempo | Media |
| **RA-05** | Segmentare i clienti per valore e frequenza | SALES | Cliente, Tempo | Media |
| **RA-06** | Confrontare prezzi di acquisto con prezzi di mercato CEX | PURCHASES | Prodotto | Media |
| **RA-07** | Analizzare tempi di consegna per fornitore/zona | PURCHASES | Geografia, Tempo | Bassa |
| **RA-08** | Identificare stagionalità nelle vendite | SALES | Tempo | Media |
| **RA-09** | Calcolare il sell-through rate mensile | SALES + PURCHASES | Tempo, Prodotto | Alta |
| **RA-10** | Analizzare la distribuzione geografica delle vendite | SALES | Geografia | Bassa |
