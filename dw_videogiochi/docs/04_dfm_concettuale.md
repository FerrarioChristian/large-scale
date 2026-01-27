# 4. DFM Concettuale (Dimensional Fact Model)

## 4.1 Metodologia: Kimball vs Inmon

### Confronto Approcci

| Aspetto | **Kimball (Scelto)** | Inmon |
|---------|----------------------|-------|
| **Approccio** | Bottom-up | Top-down |
| **Punto di partenza** | Processi di business | Enterprise data model |
| **Schema DW** | Star/Snowflake diretto | 3NF → Data Mart |
| **Tempo delivery** | Incrementale (mesi) | Completo (anni) |
| **Flessibilità** | Alta (data mart indipendenti) | Bassa (schema rigido) |
| **Complessità** | Media | Alta |

### Perché Kimball?

✅ **Requisiti chiari:** Analisi vendite/acquisti già definita
✅ **Sorgenti limitate:** 4 piattaforme gestibili
✅ **Time-to-value:** Risultati rapidi per stakeholder
✅ **Dimensioni conformi:** Prodotto, Tempo, Geografia condivise
✅ **Estensibilità:** Facile aggiungere nuove piattaforme

---

## 4.2 Identificazione Processi di Business

### 4.2.1 Matrice Bus

```
┌───────────────────────────────────────────────────────────────────┐
│                       BUS MATRIX                                  │
└───────────────────────────────────────────────────────────────────┘

Processo         │ Tempo │ Prodotto │ Cliente │ Piattaf. │ Geograf.
─────────────────┼───────┼──────────┼─────────┼──────────┼─────────
1. VENDITE       │   X   │    X     │    X    │     X    │    X
2. ACQUISTI      │   X   │    X     │    -    │     X    │    X
3. MAGAZZINO     │   X   │    X     │    -    │     -    │    -
4. RESI          │   X   │    X     │    X    │     X    │    -
```

**Dimensioni Conformi:**
- ✅ **Tempo**: Condivisa tra tutti i processi
- ✅ **Prodotto**: Stessa dimensione per vendite, acquisti, magazzino
- ✅ **Piattaforma**: Conforme tra vendite e acquisti
- ⚠️ **Cliente**: Solo per vendite e resi (acquisti da fornitori non hanno cliente)
- ⚠️ **Geografia**: Ruolo diverso (destinazione vendita vs origine acquisto)

**Focus progetto:** Processi 1 e 2 (Vendite e Acquisti)

---

## 4.3 Analisi dei Fatti

### 4.3.1 FACT_SALES (Vendite)

**Definizione:** Transazione di vendita di un singolo item a un cliente

**Granularità:**
```
1 riga = 1 item venduto in 1 transazione
```

**Esempio:**
```
Sale ID 997: vendita di 2 tastiere
→ 2 righe in FACT_SALES (una per tastiera)
```

#### Dimensioni

| Dimensione | Ruolo | Cardinalità Stimata | Conforme? |
|------------|-------|---------------------|-----------|
| **DIM_TEMPO** | Data/ora vendita | 2920 giorni (2020-2027) | ✅ Sì |
| **DIM_PRODOTTO** | Prodotto venduto | ~500 prodotti | ✅ Sì |
| **DIM_CLIENTE** | Acquirente | ~1000 clienti | ✅ Sì |
| **DIM_PIATTAFORMA** | Canale vendita | ~5 piattaforme | ✅ Sì |
| **DIM_GEOGRAFIA** | Destinazione spedizione | ~50 paesi | ✅ Sì |

#### Misure

| Misura | Tipo | Additività | Descrizione |
|--------|------|-----------|-------------|
| **sale_price** | Importo | ✅ Additiva | Prezzo vendita item |
| **unit_cost** | Importo | ✅ Additiva | Costo acquisto item |
| **gross_profit** | Derivata | ✅ Additiva | sale_price - unit_cost |
| **fees** | Importo | ✅ Additiva | Commissioni piattaforma (allocate) |
| **packaging_cost** | Importo | ✅ Additiva | Costo packaging (allocato) |
| **shipping_cost** | Importo | ✅ Additiva | Costo spedizione (allocato) |
| **net_profit** | Derivata | ✅ Additiva | gross - fees - packaging - shipping |
| **quantity** | Contatore | ✅ Additiva | Sempre 1 (granularità item) |
| **days_in_inventory** | Durata | ⚠️ Semi-additiva | Giorni dall'acquisto alla vendita |

**Formule:**
```sql
gross_profit = sale_price - unit_cost
net_profit = gross_profit - fees - packaging_cost - shipping_cost
days_in_inventory = sale_date - purchase_date
```

**Allocazione costi:**
```
Esempio: 1 sale con 2 items, fees totali = 10€

Item 1: fees = 10 / 2 = 5€
Item 2: fees = 10 / 2 = 5€
```

#### Degenerate Dimensions

Attributi della transazione che non giustificano una dimensione separata:

| Attributo | Tipo | Descrizione |
|-----------|------|-------------|
| **sale_id** | INTEGER | ID transazione di vendita |
| **sale_item_id** | INTEGER | ID riga vendita |

#### Albero degli Attributi

```
                    FACT_SALES
                        │
        ┌───────────────┼───────────────┬──────────────┬─────────────┐
        │               │               │              │             │
    DIM_TEMPO      DIM_PRODOTTO    DIM_CLIENTE   DIM_PIATTAF.  DIM_GEOGRAF.
        │               │               │              │             │
    ┌───┴───┐       ┌───┴───┐      ┌───┴───┐     ┌───┴───┐    ┌────┴────┐
   Anno  Mese     Categoria     Segmento       Tipo        Zona
    │      │          │             │            │            │
  Trim  Settim    Prodotto      Cliente     Piattaforma   Paese
    │      │                                                 │
  Mese  Giorno                                            Città
    │
  Giorno
```

---

### 4.3.2 FACT_PURCHASES (Acquisti)

**Definizione:** Transazione di acquisto di un singolo item da fornitore

**Granularità:**
```
1 riga = 1 item acquistato in 1 ordine
```

#### Dimensioni

| Dimensione | Ruolo | Note |
|------------|-------|------|
| **DIM_TEMPO (purchase)** | Data acquisto | Ruolo: purchase_date |
| **DIM_TEMPO (arrival)** | Data arrivo | Ruolo: arrival_date (può essere NULL) |
| **DIM_PRODOTTO** | Prodotto acquistato | Conforme con SALES |
| **DIM_PIATTAFORMA** | Canale acquisto | Conforme con SALES |
| **DIM_GEOGRAFIA** | Origine fornitore | Ruolo diverso da SALES |

**Role-Playing Dimension:** DIM_TEMPO usata 2 volte con ruoli diversi

#### Misure

| Misura | Tipo | Additività | Descrizione |
|--------|------|-----------|-------------|
| **unit_price** | Importo | ✅ Additiva | Prezzo acquisto item |
| **quantity** | Contatore | ✅ Additiva | Sempre 1 |
| **days_to_arrival** | Durata | ⚠️ Semi-additiva | Giorni da ordine a consegna |
| **arrival_delay** | Durata | ⚠️ Semi-additiva | Ritardo (negativo = anticipo) |

**Formule:**
```sql
days_to_arrival = actual_arrival - purchase_date
arrival_delay = actual_arrival - expected_arrival
```

#### Degenerate Dimensions

| Attributo | Tipo | Descrizione |
|-----------|------|-------------|
| **purchase_id** | INTEGER | ID ordine acquisto |
| **item_id** | INTEGER | ID item fisico (tracciabilità) |
| **order_number** | VARCHAR | Numero ordine fornitore |

#### Attributi Snapshot

Alcuni attributi catturano lo stato al momento della transazione:

| Attributo | Tipo | Descrizione |
|-----------|------|-------------|
| **purchase_status** | VARCHAR | INCOMING, ARRIVED, CANCELED |
| **item_status** | VARCHAR | INCOMING, IN_STOCK, SOLD |

---

## 4.4 Analisi delle Dimensioni

### 4.4.1 DIM_TEMPO

**Tipo:** Dimensione conforme standard

**Granularità:** Giorno

**Gerarchia:**
```
Anno (2020-2027)
 └─ Trimestre (Q1, Q2, Q3, Q4)
     └─ Mese (January, ..., December)
         └─ Settimana (1-52)
             └─ Giorno
```

**Attributi:**

| Livello | Attributi |
|---------|-----------|
| **Giorno** | date_sk (PK), full_date, day_name, day_of_month, is_weekend, is_holiday |
| **Settimana** | week_of_year |
| **Mese** | month_number, month_name |
| **Trimestre** | quarter (1-4) |
| **Anno** | year |

**Chiave Primaria:** `date_sk` (YYYYMMDD formato INTEGER)

**Esempio:**
```
date_sk  = 20251215
full_date = 2025-12-15
day_name = Monday
month_name = December
quarter = 4
year = 2025
is_weekend = false
```

**Popolazione:** Pre-popolata per tutto il range 2020-2027 (2920 righe)

---

### 4.4.2 DIM_PRODOTTO

**Tipo:** Dimensione conforme, SCD Type 2

**Granularità:** Modello prodotto (non item fisico)

**Gerarchia:**
```
Categoria (Videogiochi, Controller, Console)
 └─ Prodotto (FIFA 24 PS5, GTA 5 PS4, ...)
```

**Attributi:**

| Tipo | Attributi |
|------|-----------|
| **Identificativi** | product_sk (surrogate), product_id (natural), sku, cex_box_id |
| **Descrittivi** | product_name, category_name (denormalizzato) |
| **Benchmark** | cex_cash_price, cex_exchange_price, cex_sell_price |
| **SCD Type 2** | effective_date, expiration_date, is_current |

**Denormalizzazione:**
- `category_name` incluso (altrimenti richiederebbe join a DIM_CATEGORY)
- **Motivazione:** Categoria ha bassa cardinalità (~10), cambia raramente

**SCD Type 2:**
```
product_sk | product_id | product_name | cex_sell_price | effective_date | expiration_date | is_current
-----------|------------|--------------|----------------|----------------|-----------------|------------
1          | 178        | FC 24 (PS4)  | 18.00          | 2025-01-01     | 2025-06-30      | false
2          | 178        | FC 24 (PS4)  | 15.00          | 2025-07-01     | 9999-12-31      | true
```

**Uso:** Traccia variazioni prezzi CEX nel tempo

---

### 4.4.3 DIM_CLIENTE

**Tipo:** Dimensione conforme, SCD Type 2

**Granularità:** Cliente individuale

**Gerarchia:**
```
Segmento (PROSPECT, NEW, RETURNING, VIP)
 └─ Cliente
```

**Attributi:**

| Tipo | Attributi |
|------|-----------|
| **Identificativi** | customer_sk (surrogate), customer_id (natural), username |
| **Contatti** | email, phone |
| **Segmentazione** | customer_segment (PROSPECT, NEW, RETURNING, VIP) |
| **Metriche** | first_purchase_date, lifetime_value, total_orders |
| **SCD Type 2** | effective_date, expiration_date, is_current |

**Regole Segmentazione:**
```sql
customer_segment = CASE
    WHEN total_orders = 0 THEN 'PROSPECT'
    WHEN total_orders = 1 THEN 'NEW'
    WHEN total_orders >= 10 OR lifetime_value >= 500 THEN 'VIP'
    ELSE 'RETURNING'
END
```

**SCD Type 2:**
```
customer_sk | customer_id | username  | segment   | total_orders | is_current
------------|-------------|-----------|-----------|--------------|------------
100         | 922         | prisoner  | NEW       | 1            | false
101         | 922         | prisoner  | RETURNING | 3            | false
102         | 922         | prisoner  | VIP       | 12           | true
```

---

### 4.4.4 DIM_PIATTAFORMA

**Tipo:** Dimensione conforme statica

**Granularità:** Piattaforma singola

**Gerarchia:**
```
Tipo (MARKETPLACE, DIRECT, STORE)
 └─ Piattaforma (Vinted, eBay, Subito, ...)
```

**Attributi:**

| Tipo | Attributi |
|------|-----------|
| **Identificativi** | platform_sk (surrogate), platform_id (natural), platform_name |
| **Classificazione** | platform_type (MARKETPLACE/DIRECT/STORE) |
| **Business** | commission_rate |

**Dimensione piccola:** ~5 righe, cambia raramente

**Esempio:**
```
platform_sk | platform_id | platform_name | platform_type | commission_rate
------------|-------------|---------------|---------------|----------------
1           | 1           | Vinted        | MARKETPLACE   | 0.0500
2           | 2           | eBay          | MARKETPLACE   | 0.1300
3           | 3           | Shopify       | STORE         | 0.0290
4           | 4           | Subito        | DIRECT        | NULL
```

---

### 4.4.5 DIM_GEOGRAFIA

**Tipo:** Dimensione conforme

**Granularità:** Paese (opzionalmente città)

**Gerarchia:**
```
Zona (NAZIONALE, EU, EXTRA_EU)
 └─ Paese (Italia, Francia, Germania, ...)
     └─ Città (opzionale)
```

**Attributi:**

| Tipo | Attributi |
|------|-----------|
| **Identificativi** | geography_sk (surrogate), country_code, geo_id (natural) |
| **Geografici** | country_name, city, postal_code |
| **Classificazione** | shipping_zone (NAZIONALE/EU/EXTRA_EU) |

**Zona Spedizione:**
```
NAZIONALE: IT
EU: FR, DE, ES, NL, BE, AT, PT, PL, IE, LU, ...
EXTRA_EU: US, GB, CH, CA, AU, ...
```

**Esempio:**
```
geography_sk | country_code | country_name | city  | shipping_zone
-------------|--------------|--------------|-------|---------------
1            | IT           | Italia       | NULL  | NAZIONALE
2            | FR           | Francia      | Paris | EU
3            | US           | Stati Uniti  | NULL  | EXTRA_EU
```

---

## 4.5 Star Schema vs Snowflake Schema

### 4.5.1 Confronto

| Aspetto | **Star (Scelto)** | Snowflake |
|---------|-------------------|-----------|
| **Struttura** | Dimensioni denormalizzate | Dimensioni normalizzate |
| **JOIN** | 1 livello (fact → dim) | Multipli (dim → lookup) |
| **Query** | Semplici, veloci | Complesse, più lente |
| **Spazio** | Maggiore (ridondanza) | Minore |
| **Manutenzione** | Semplice | Complessa |
| **BI Tool** | Supporto ottimale | Può confondere utenti |

### 4.5.2 Esempio: Category

**Star (scelto):**
```sql
SELECT
    p.category_name,  -- Denormalizzato in DIM_PRODOTTO
    SUM(f.net_profit)
FROM fact_sales f
JOIN dim_prodotto p ON f.product_sk = p.product_sk  -- 1 JOIN
GROUP BY p.category_name
```

**Snowflake (alternativa):**
```sql
SELECT
    c.category_name,
    SUM(f.net_profit)
FROM fact_sales f
JOIN dim_prodotto p ON f.product_sk = p.product_sk   -- JOIN 1
JOIN dim_category c ON p.category_id = c.category_id -- JOIN 2
GROUP BY c.category_name
```

### 4.5.3 Motivazione Scelta Star

✅ **Cardinalità bassa:** Categoria ha ~10 valori
✅ **Stabilità:** Categoria cambia raramente
✅ **Performance:** 1 JOIN invece di 2
✅ **Semplicità:** Utenti non devono navigare gerarchie
❌ **Ridondanza accettabile:** `category_name` ripetuto ~50 volte per categoria

**Quando usare Snowflake:**
- Gerarchia profonda (es. Prodotto → Sottocategoria → Categoria → Reparto → Divisione)
- Alta cardinalità
- Cambio frequente attributi lookup

---

## 4.6 Cardinalità e Volumi Stimati

### Dimensioni

| Dimensione | Cardinalità | Crescita | Note |
|------------|-------------|----------|------|
| DIM_TEMPO | 2920 | Statica | Pre-popolata 2020-2027 |
| DIM_PRODOTTO | ~500 | +50/anno | Nuovi giochi |
| DIM_CLIENTE | ~1000 | +200/anno | Nuovi clienti |
| DIM_PIATTAFORMA | 5 | Rara | Stabile |
| DIM_GEOGRAFIA | ~50 | +5/anno | Nuovi paesi |

### Fatti

| Fatto | Righe/Giorno | Righe/Anno | Cumulative |
|-------|--------------|------------|------------|
| FACT_SALES | ~100 | 36500 | 150K (4 anni) |
| FACT_PURCHASES | ~50 | 18250 | 75K (4 anni) |

**Totale stimato:** ~225K righe fatti (gestibile)

---

## 4.7 Diagramma Concettuale Finale

```
┌──────────────────────────────────────────────────────────────────┐
│                    STAR SCHEMA - VENDITE                         │
└──────────────────────────────────────────────────────────────────┘

                        ┌─────────────────┐
                        │   DIM_TEMPO     │
                        ├─────────────────┤
                        │PK date_sk       │
                        │   full_date     │
                        │   day_name      │
                        │   month_name    │
                        │   quarter       │
                        │   year          │
                        └────────┬────────┘
                                 │
┌─────────────────┐              │              ┌─────────────────┐
│ DIM_PRODOTTO    │              │              │  DIM_CLIENTE    │
├─────────────────┤              │              ├─────────────────┤
│PK product_sk    │              │              │PK customer_sk   │
│   product_name  │◄─────┐       │       ┌─────►│   username      │
│   category_name │      │       │       │      │   segment       │
│   cex_sell_price│      │       │       │      │   lifetime_value│
│   (SCD Type 2)  │      │       │       │      │   (SCD Type 2)  │
└─────────────────┘      │       │       │      └─────────────────┘
                         │       │       │
                         │  ┌────▼───────▼────┐
                         │  │   FACT_SALES    │
                         │  ├─────────────────┤
                         └──┤FK product_sk    │
                            │FK customer_sk   │
                            │FK date_sk       │
                         ┌──┤FK platform_sk   │
                         │  │FK geography_sk  │
                         │  │                 │
                         │  │  sale_price     │ ◄── Misure Additive
                         │  │  unit_cost      │
                         │  │  gross_profit   │
                         │  │  net_profit     │
                         │  │  fees           │
                         │  │  quantity       │
                         │  │                 │
                         │  │  days_inventory │ ◄── Semi-additiva
                         │  └─────────┬───────┘
                         │            │
┌─────────────────┐      │            │      ┌─────────────────┐
│DIM_PIATTAFORMA  │      │            │      │  DIM_GEOGRAFIA  │
├─────────────────┤      │            │      ├─────────────────┤
│PK platform_sk   │◄─────┘            └─────►│PK geography_sk  │
│   platform_name │                           │   country_name  │
│   platform_type │                           │   city          │
│   commission_rate│                          │   shipping_zone │
└─────────────────┘                           └─────────────────┘


┌──────────────────────────────────────────────────────────────────┐
│                   STAR SCHEMA - ACQUISTI                         │
└──────────────────────────────────────────────────────────────────┘

     ┌─────────────────┐          ┌─────────────────┐
     │DIM_TEMPO        │          │  DIM_TEMPO      │
     │(purchase_date)  │          │ (arrival_date)  │
     └────────┬────────┘          └────────┬────────┘
              │                            │
              └──────────┬─────────────────┘
                         │
┌─────────────────┐      │              ┌─────────────────┐
│ DIM_PRODOTTO    │      │              │DIM_PIATTAFORMA  │
│ (conforme)      │◄─────┤              │  (conforme)     │
└─────────────────┘      │              └─────────────────┘
                         │                       ▲
                    ┌────▼───────┐               │
                    │FACT_       │               │
                    │PURCHASES   │               │
                    ├────────────┤               │
                    │product_sk  ├───────────────┘
                    │platform_sk │
                    │date_sk     │
                    │            │
                    │unit_price  │ ◄── Misure
                    │days_arrival│
                    └────────────┘
```

**Dimensioni Conformi:** Prodotto, Tempo, Piattaforma, Geografia condivise tra SALES e PURCHASES
