# 1. Sorgenti Dati

## 1.1 Overview delle Sorgenti

Il Data Warehouse integra dati provenienti da **4 sorgenti principali** e **1 sorgente di riferimento**:

| # | Sorgente | Tipo | Formato | Scopo |
|---|----------|------|---------|-------|
| 1 | **Vinted** | Transazionale | JSON | Vendite e acquisti marketplace |
| 2 | **eBay** | Transazionale | CSV (da PostgreSQL) | Vendite marketplace |
| 3 | **Manual/Direct** | Transazionale | CSV (da PostgreSQL) | Acquisti diretti |
| 4 | **PostgreSQL Operativo** | Master Data | Database (lettura diretta) | Prodotti, Categorie, Clienti, Piattaforme |
| 5 | **CEX** | Riferimento | CSV | Prezzi di mercato |

---

## 1.2 Dettaglio Sorgenti Transazionali

### 1.2.1 Vinted (JSON)

**Provenienza:** Export JSON dal sistema gestionale che importa da API Vinted

**File:**
- `sources/vinted/sales.json` - Transazioni di vendita
- `sources/vinted/purchases.json` - Transazioni di acquisto

**Schema `sales.json`:**
```json
{
  "sales": [
    {
      "vt_id": 123456789,
      "transaction_id": 987654321,
      "conversation_id": 555666777,
      "sale_id": 1001,
      "sale_date": "2024-03-15T14:30:00Z",
      "sale_price": 45.00,
      "fees": 2.25,
      "sponsorship_cost": 0.70,
      "packaging_cost": 1.50,
      "customer_id": 501,
      "customer_username": "mario_rossi",
      "customer_email": "mario@example.com",
      "vinted_account_id": 777888999,
      "shipping_id": 2001,
      "shipping_destination": "IT",
      "shipping_price": 3.50,
      "tracking_id": "BRT123456789",
      "delivered_at": "2024-03-18T10:00:00Z",
      "platform_name": "Vinted",
      "sale_items": [ /* vedi sotto */ ]
    }
  ]
}
```

**Schema `sale_items` (JSON nested):**
```json
[{
  "product_item_id": 1909,           // ID fisico dell'item in magazzino
  "product_model_id": 757,           // ID modello prodotto
  "product_name": "tastiera USB",    // Nome prodotto
  "cex_box_id": null,                // Barcode CEX (se disponibile)
  "category_name": "Tastiere",       // Categoria
  "sale_price": 2.50,                // Prezzo vendita
  "unit_price": 0.00,                // Costo acquisto
  "sold_at": "2025-12-12T09:35:04"   // Timestamp vendita
}]
```

**Schema `purchases.json`:**
```json
{
  "purchases": [
    {
      "vt_id": 111222333,
      "transaction_id": 444555666,
      "purchase_id": 3001,
      "order_number": "VT-2024-001",
      "purchase_date": "2024-03-10T10:00:00Z",
      "total_price": 38.50,
      "tracking_code": "DHL987654321",
      "expected_arrival": "2024-03-15",
      "actual_arrival": "2024-03-14",
      "purchase_status": "ARRIVED",
      "purchase_notes": null,
      "vinted_account_id": 888999000,
      "platform_name": "Vinted",
      "purchase_items": [ /* vedi sotto */ ]
    }
  ]
}
```

**Schema `purchase_items` (JSON nested):**
```json
[{
  "product_item_id": 2254,
  "product_model_id": 178,
  "product_name": "FC 24 (PS4)",
  "cex_box_id": "5030940125186",
  "category_name": "Videogiochi",
  "unit_price": 25.99,
  "status": "INCOMING",
  "created_at": "2025-12-26T18:35:25.112"
}]
```

**Caratteristiche:**
- ✅ Contiene già il join con prodotti e categorie (denormalizzato)
- ✅ Items nested in JSON (necessita esplosione)
- ✅ Shipping integrato nella stessa riga
- ⚠️ Possibili duplicati per item multipli (1 sale → N items)

---

### 1.2.2 eBay (PostgreSQL Export → CSV)

**Provenienza:** Tabelle PostgreSQL del database operazionale

**File generati (solo vendite):**
- `sources/ebay/sales.csv` - Transazioni di vendita
- `sources/ebay/sale_items.csv` - Dettaglio articoli venduti
- `sources/ebay/shipping.csv` - Spedizioni

> ⚠️ **Nota:** Per eBay sono presenti solo i dati di vendita. Gli acquisti non transitano per questo canale nel contesto operativo attuale.

**Schema `sales.csv`:**
```
sale_id               INTEGER      # PK
sale_date             TIMESTAMP    # Data vendita
sale_price            DECIMAL      # Prezzo totale
fees                  DECIMAL      # Commissioni eBay
sponsorship_cost      DECIMAL      # Costi ads
packaging_cost        DECIMAL      # Costi packaging
customer_id           INTEGER      # FK a Customer (nullable)
customer_username     VARCHAR      # Username
customer_email        VARCHAR      # Email
platform_id           INTEGER      # FK a Platform
platform_name         VARCHAR      # "eBay"
notes                 TEXT         # Note
created_at            TIMESTAMP
updated_at            TIMESTAMP
```

**Schema `sale_items.csv`:**
```
sale_item_id          INTEGER      # PK (da SaleHistory)
sale_id               INTEGER      # FK a Sale
product_item_id       INTEGER      # FK a ProductItem (item fisico)
sale_price            DECIMAL      # Prezzo vendita item
sold_at               TIMESTAMP    # Timestamp vendita
product_model_id      INTEGER      # FK a ProductModel
product_name          VARCHAR      # Nome prodotto
cex_box_id            VARCHAR      # Barcode
category_name         VARCHAR      # Categoria
unit_cost             DECIMAL      # Costo acquisto (da ProductItem)
item_status           VARCHAR      # SOLD
purchase_id           INTEGER      # FK a Purchase (origine item)
```

**Schema `shipping.csv`:**
```
shipping_id           INTEGER      # PK
sale_id               INTEGER      # FK a Sale (UNIQUE)
destination           VARCHAR      # Destinazione (paese o indirizzo)
shipping_price        DECIMAL      # Costo spedizione
insurance             DECIMAL      # Assicurazione
tracking_code         VARCHAR      # Codice tracking
delivered_at          TIMESTAMP    # Data consegna
created_at            TIMESTAMP
```

**Caratteristiche:**
- ✅ Già normalizzato (1 sale → N items in tabella separata)
- ✅ Tracciabilità item: product_item_id collega purchase → sale
- ✅ Shipping separato (1:1 con Sale)

---

### 1.2.3 Manual/Direct (PostgreSQL Export → CSV)

**Provenienza:** Stesse tabelle PostgreSQL, filtrate per `Platform.type = 'DIRECT'`

**File generati (solo acquisti):**
- `sources/manual/purchases.csv` - Ordini di acquisto
- `sources/manual/purchase_items.csv` - Dettaglio articoli acquistati

> ⚠️ **Nota:** Per il canale Manual/Direct sono presenti solo i dati di acquisto. Le vendite dirette (es. "In Persona", "Subito", "Wallapop") non sono ancora estratte.

**Schema `purchases.csv`:**
```
purchase_id           INTEGER      # PK
order_number          VARCHAR      # Numero ordine
purchase_date         TIMESTAMP    # Data acquisto
total_price           DECIMAL      # Prezzo totale
tracking_code         VARCHAR      # Tracking
expected_arrival      DATE         # Data prevista
actual_arrival        DATE         # Data effettiva
purchase_status       VARCHAR      # TO_BE_REGISTERED, INCOMING, ARRIVED, CANCELED
problematic           BOOLEAN      # Flag problemi
notes                 TEXT
platform_id           INTEGER      # FK a Platform
platform_name         VARCHAR      # Nome piattaforma ("Subito", "Wallapop", "In Persona", etc.)
created_at            TIMESTAMP
updated_at            TIMESTAMP
```

**Schema `purchase_items.csv`:**
```
product_item_id       INTEGER      # PK (item fisico in magazzino)
purchase_id           INTEGER      # FK a Purchase
product_model_id      INTEGER      # FK a ProductModel
product_name          VARCHAR      # Nome prodotto
cex_box_id            VARCHAR      # Barcode
category_name         VARCHAR      # Categoria
unit_price            DECIMAL      # Prezzo acquisto
item_status           VARCHAR      # INCOMING, IN_STOCK, SOLD, REFUNDED
created_at            TIMESTAMP
updated_at            TIMESTAMP
```

**Caratteristiche:**
- ✅ Platform.name diversificato ("Subito", "Wallapop", "In Persona", etc.)
- ✅ Stessa struttura degli acquisti eBay per compatibilità ODS

---

## 1.3 Sorgenti Master Data

### 1.3.1 PostgreSQL Operativo (Tabelle Read-Only)

**Connessione:** DuckDB si connette direttamente via `postgres_scanner`

**Tabelle utilizzate:**

#### `Platform`
```sql
id           INTEGER     # PK
name         VARCHAR     # "Vinted", "eBay", "Subito", "Wallapop"
type         VARCHAR     # MARKETPLACE, DIRECT, STORE
createdAt    TIMESTAMP
```

#### `Category`
```sql
id           INTEGER     # PK
name         VARCHAR     # "Videogiochi", "Controller", "Console", "Tastiere"
createdAt    TIMESTAMP
```

#### `ProductModel`
```sql
id           INTEGER     # PK
name         VARCHAR     # Nome prodotto
categoryId   INTEGER     # FK a Category
cexBoxId     VARCHAR     # Barcode CEX (UNIQUE, nullable)
createdAt    TIMESTAMP
updatedAt    TIMESTAMP
```

#### `Customer`
```sql
id           INTEGER     # PK
username     VARCHAR     # Username (UNIQUE)
email        VARCHAR     # Email (UNIQUE, nullable)
phone        VARCHAR     # Telefono (UNIQUE, nullable)
createdAt    TIMESTAMP
```

**Utilizzo:**
- ✅ Lette in tempo reale da DuckDB
- ✅ Mantengono coerenza con sistema operativo
- ✅ No necessità di export/import

---

### 1.3.2 CEX (CSV)

**Provenienza:** Scraping periodico del sito CEX per prezzi di riferimento

**File:**
- `sources/cex/products.csv` - Catalogo prodotti CEX
- `sources/cex/price_history.csv` - Storico prezzi

**Schema `products.csv`:**
```
product_id            INTEGER      # ID interno CEX
box_id                VARCHAR      # EAN/Barcode (UNIQUE)
box_name              VARCHAR      # Nome prodotto
category_name         VARCHAR      # Categoria CEX
platform_id           INTEGER      # Piattaforma (PS5, Switch, Xbox...)
cash_price            DECIMAL      # Prezzo ritiro contanti
exchange_price        DECIMAL      # Prezzo ritiro permuta
sell_price            DECIMAL      # Prezzo vendita CEX
image_url             VARCHAR      # URL immagine
price_last_changed    TIMESTAMP    # Ultimo cambio prezzo
is_active             BOOLEAN      # Prodotto attivo
last_synced_at        TIMESTAMP    # Ultimo sync
created_at            TIMESTAMP
updated_at            TIMESTAMP
```

**Schema `price_history.csv`:**
```
history_id            INTEGER      # PK
product_id            INTEGER      # FK a CexProduct
box_id                VARCHAR      # EAN/Barcode
box_name              VARCHAR      # Nome
category_name         VARCHAR      # Categoria
cash_price            DECIMAL      # Prezzo ritiro
exchange_price        DECIMAL      # Prezzo permuta
sell_price            DECIMAL      # Prezzo vendita
recorded_at           TIMESTAMP    # Data snapshot
price_last_changed    TIMESTAMP    # Data cambio
```

**Utilizzo:**
- ✅ Usato come **benchmark prezzi** per confronto
- ✅ Non impatta transazioni (solo analisi)
- ✅ Storico permette trend analysis

---

## 1.4 Mappatura Concettuale Sorgenti

```
┌────────────────────────────────────────────────────────────────┐
│                        SORGENTI DATI                           │
└────────────────────────────────────────────────────────────────┘

┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│   VINTED     │  │     EBAY     │  │    MANUAL    │
│   (JSON)     │  │ (CSV Export) │  │ (CSV Export) │
├──────────────┤  ├──────────────┤  ├──────────────┤
│ • sales      │  │ • sales      │  │ • sales      │
│ • purchases  │  │ • sale_items │  │ • sale_items │
│              │  │ • purchases  │  │ • purchases  │
│              │  │ • purch_items│  │ • purch_items│
│              │  │ • shipping   │  │ • shipping   │
└──────┬───────┘  └──────┬───────┘  └──────┬───────┘
       │                 │                 │
       │            (da PostgreSQL)   (da PostgreSQL)
       │                 │                 │
       └─────────────────┼─────────────────┘
                         │
                         ▼
              ┌──────────────────────┐
              │   INTEGRAZIONE ODS   │
              │   (Schema 3NF)       │
              └──────────────────────┘
                         │
       ┌─────────────────┼─────────────────┐
       │                 │                 │
       ▼                 ▼                 ▼
┌──────────────┐  ┌──────────────┐  ┌──────────────┐
│  PostgreSQL  │  │     CEX      │  │   SEEDS      │
│  Operativo   │  │   (CSV)      │  │   (CSV)      │
├──────────────┤  ├──────────────┤  ├──────────────┤
│ • Platform   │  │ • products   │  │ • country_   │
│ • Category   │  │ • price_     │  │   codes      │
│ • ProdModel  │  │   history    │  │              │
│ • Customer   │  │              │  │              │
└──────────────┘  └──────────────┘  └──────────────┘
```

---

## 1.5 Granularità e Cardinalità

| Sorgente | Granularità | Righe/Giorno (stimate) |
|----------|-------------|------------------------|
| Vinted Sales | 1 transazione = 1 riga | ~50-100 |
| Vinted Purchases | 1 ordine = 1 riga | ~20-40 |
| eBay Sales | 1 vendita = 1 riga | ~10-20 |
| eBay Sale Items | 1 item venduto = 1 riga | ~15-30 |
| Manual Sales | 1 vendita = 1 riga | ~5-10 |
| PostgreSQL | Master data (lenta) | ~ cambio/settimana |
| CEX | Storico prezzi | ~1000 snapshot/giorno |

---

## 1.6 Qualità dei Dati

### Problemi Identificati

**Vinted:**
- ❌ Items nested in JSON (serve esplosione)
- ❌ Duplicati potenziali se 1 sale → N items
- ⚠️ Customer info potrebbe essere NULL

**eBay/Manual:**
- ✅ Già normalizzato
- ⚠️ Shipping.destination non standardizzato (mix paese/indirizzo)

**CEX:**
- ✅ Alta qualità
- ⚠️ Box_id potrebbe non matchare con nostri prodotti

**PostgreSQL:**
- ✅ Alta qualità (fonte primaria)
- ✅ Vincoli di integrità garantiti

### Strategie di Pulizia

1. **Parsing JSON** - Esplosione array sale_items e purchase_items
2. **Standardizzazione Geography** - Estrazione codice paese da destination
3. **Matching CEX** - Join via cex_box_id (outer join per permettere NULL)
4. **Deduplicazione** - Chiave primaria composita su (platform_id, sale_id)
