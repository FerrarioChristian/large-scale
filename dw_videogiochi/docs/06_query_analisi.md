# 6. Query di Analisi e Casi d'Uso

## 6.1 Overview delle Query

Le query di analisi sono state progettate per rispondere ai **requisiti di business** identificati nella fase di progettazione. Tutte le query sono disponibili in `analyses/sample_queries_pure.sql` in formato SQL puro (eseguibili direttamente in DuckDB).

### 6.1.1 Classificazione per Tipologia

| # | Query | Tipologia | Complessità | Fact Table |
|---|-------|-----------|-------------|------------|
| Q1 | Profitto per categoria/mese/piattaforma | Aggregazione Multi-Livello | Media | fact_sales |
| Q2 | Performance per piattaforma | Aggregazione con Calcoli | Bassa | fact_sales |
| Q3 | Analisi geografica | Aggregazione Gerarchica | Media | fact_sales |
| Q4 | Segmentazione clienti | Aggregazione con Ranking | Media | fact_sales |
| Q5 | Rotazione magazzino | Aggregazione con Metriche Semi-Additive | Alta | fact_sales |
| Q6 | Top prodotti per profitto | Ranking con Filtri | Bassa | fact_sales |
| Q7 | Drill-Across acquisti→vendite | Join tra Fact | Alta | fact_sales + fact_purchases |
| Q8 | Trend Year-over-Year | Analisi Temporale | Media | fact_sales |
| Q9 | Confronto prezzi vs CEX | Join Dimensione Esterna | Media | fact_sales + dim_prodotto |
| Q10 | KPI Dashboard Esecutiva | Aggregazione Multi-Metrica | Alta | fact_sales + fact_purchases |
| Q11 | Analisi stagionalità | Analisi Temporale Avanzata | Alta | fact_sales |

---

## 6.2 Query Dettagliate

### Q1: Profitto per Categoria, Mese e Piattaforma

#### 6.2.1 Obiettivo di Business

Identificare quali **combinazioni categoria-piattaforma** sono più profittevoli nel tempo, per ottimizzare l'allocazione del budget di approvvigionamento.

#### 6.2.2 SQL

```sql
SELECT
    t.year,
    t.month_name,
    p.category_name,
    pl.platform_name,
    SUM(f.sale_price) AS revenue,
    SUM(f.unit_cost) AS costo_acquisto,
    SUM(f.net_profit) AS profitto_netto,
    COUNT(*) AS num_items_venduti,
    ROUND(SUM(f.net_profit) / NULLIF(SUM(f.sale_price), 0) * 100, 2) AS margine_pct
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk AND p.is_current = TRUE
JOIN main_dwh.dim_piattaforma pl ON f.platform_sk = pl.platform_sk
GROUP BY t.year, t.month_name, t.month_number, p.category_name, pl.platform_name
ORDER BY t.year, t.month_number, profitto_netto DESC;
```

#### 6.2.3 Struttura della Query

```
┌─────────────────────────────────────────────────────────────────┐
│ Livello Aggregazione: Categoria × Mese × Piattaforma           │
└─────────────────────────────────────────────────────────────────┘
       ↓
   GROUP BY: year, month_name, category_name, platform_name
       ↓
   Misure Calcolate:
   • SUM(sale_price) → Revenue
   • SUM(net_profit) → Profitto
   • COUNT(*) → Volume
   • Margine % → net_profit / revenue * 100
```

#### 6.2.4 Esempio Output

| year | month_name | category_name | platform_name | revenue | profitto_netto | margine_pct |
|------|------------|---------------|---------------|---------|----------------|-------------|
| 2024 | Gennaio | PS5 Software | eBay | 1.250,00 | 320,00 | 25,60 |
| 2024 | Gennaio | PS5 Software | Vinted | 980,00 | 180,00 | 18,37 |
| 2024 | Gennaio | Switch Software | eBay | 750,00 | 150,00 | 20,00 |

#### 6.2.5 Insights di Business

- **Migliore combo**: PS5 Software su eBay (margine 25.6%)
- **Azione**: Incrementare approvvigionamento PS5 per eBay
- **Alert**: Vinted ha margini più bassi (commissioni più alte)

---

### Q2: Performance per Piattaforma

#### 6.2.1 Obiettivo

Comparare le **performance complessive** di ogni piattaforma per decidere dove concentrare gli sforzi.

#### 6.2.2 SQL

```sql
SELECT
    pl.platform_name,
    pl.platform_type,
    COUNT(*) AS vendite_totali,
    SUM(f.sale_price) AS revenue,
    SUM(f.unit_cost) AS costo,
    SUM(f.gross_profit) AS margine_lordo,
    SUM(f.fees) AS commissioni_totali,
    SUM(f.net_profit) AS profitto_netto,
    ROUND(AVG(f.net_profit), 2) AS profitto_medio_item,
    ROUND(SUM(f.net_profit) / NULLIF(SUM(f.sale_price), 0) * 100, 2) AS margine_pct
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_piattaforma pl ON f.platform_sk = pl.platform_sk
GROUP BY pl.platform_name, pl.platform_type
ORDER BY profitto_netto DESC;
```

#### 6.2.3 Esempio Output

| platform_name | vendite_totali | revenue | commissioni | profitto_netto | margine_pct |
|---------------|----------------|---------|-------------|----------------|-------------|
| eBay | 12.450 | 58.200,00 | 7.566,00 | 15.800,00 | 27,16 |
| Vinted | 18.200 | 52.300,00 | 2.615,00 | 12.400,00 | 23,71 |
| Subito | 3.100 | 11.500,00 | 0,00 | 4.200,00 | 36,52 |

#### 6.2.4 Insights

- **eBay**: Più profittevole in valore assoluto, ma commissioni alte
- **Subito**: Miglior margine (36.5%) grazie a zero commissioni
- **Vinted**: Alto volume ma margini compressi

---

### Q3: Analisi Geografica

#### 6.2.1 Obiettivo

Identificare le **zone geografiche più profittevoli** e i costi di spedizione medi per zona.

#### 6.2.2 SQL

```sql
SELECT
    g.shipping_zone,
    g.country_name,
    COUNT(*) AS num_vendite,
    SUM(f.sale_price) AS revenue,
    SUM(f.shipping_cost) AS costo_spedizione_totale,
    ROUND(AVG(f.shipping_cost), 2) AS costo_medio_spedizione,
    SUM(f.net_profit) AS profitto_netto,
    ROUND(AVG(f.net_profit), 2) AS profitto_medio_vendita
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_geografia g ON f.geography_sk = g.geography_sk
GROUP BY g.shipping_zone, g.country_name
ORDER BY g.shipping_zone, profitto_netto DESC;
```

#### 6.2.3 Gerarchia di Aggregazione

```
Shipping Zone (NAZIONALE, EU, EXTRA_EU)
    ↓
  Paese (Italia, Francia, Germania, ...)
    ↓
  Città (Milano, Parigi, Berlino, ...)
```

Query sopra: aggregazione a livello **Zona → Paese**

#### 6.2.4 Esempio Output

| shipping_zone | country_name | num_vendite | costo_medio_spedizione | profitto_netto |
|---------------|--------------|-------------|------------------------|----------------|
| NAZIONALE | Italia | 15.200 | 3,50 | 18.500,00 |
| EU | Francia | 3.800 | 8,20 | 4.200,00 |
| EU | Germania | 2.100 | 8,50 | 2.800,00 |
| EXTRA_EU | Stati Uniti | 450 | 15,00 | 600,00 |

#### 6.2.5 Insights

- **NAZIONALE**: 82% del volume, costi spedizione bassi (€3.50)
- **EU**: Margini compressi da costi spedizione (€8+)
- **EXTRA_EU**: Nicchia, costi elevati (€15)

---

### Q4: Segmentazione Clienti

#### 6.2.1 Obiettivo

Analizzare il **valore dei clienti** per identificare VIP e personalizzare strategie di retention.

#### 6.2.2 SQL

```sql
SELECT
    c.customer_segment,
    COUNT(DISTINCT c.customer_id) AS num_clienti,
    COUNT(*) AS num_acquisti,
    SUM(f.sale_price) AS revenue_totale,
    ROUND(AVG(f.sale_price), 2) AS valore_medio_ordine,
    SUM(f.net_profit) AS profitto_totale,
    ROUND(AVG(c.lifetime_value), 2) AS ltv_medio,
    ROUND(SUM(f.sale_price) / NULLIF(COUNT(DISTINCT c.customer_id), 0), 2) AS revenue_per_cliente
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_cliente c ON f.customer_sk = c.customer_sk AND c.is_current = TRUE
GROUP BY c.customer_segment
ORDER BY profitto_totale DESC;
```

#### 6.2.3 Esempio Output

| customer_segment | num_clienti | revenue_totale | ltv_medio | revenue_per_cliente |
|------------------|-------------|----------------|-----------|---------------------|
| VIP | 45 | 28.500,00 | 633,33 | 633,33 |
| RETURNING | 320 | 42.800,00 | 133,75 | 133,75 |
| NEW | 1.250 | 18.200,00 | 14,56 | 14,56 |

#### 6.2.4 Insights

- **VIP (45 clienti)**: Generano 28K revenue (23% del totale)
- **Strategia**: Programma fedeltà per VIP con sconti esclusivi
- **Conversion**: Incentivare NEW → RETURNING con coupon al 2° acquisto

---

### Q5: Rotazione Magazzino

#### 6.2.1 Obiettivo

Misurare la **velocità di rotazione** del magazzino per categoria, identificando stock a lento movimento.

#### 6.2.2 SQL

```sql
SELECT
    p.category_name,
    COUNT(*) AS items_venduti,
    ROUND(AVG(f.days_in_inventory), 1) AS giorni_medi_giacenza,
    MIN(f.days_in_inventory) AS min_giorni,
    MAX(f.days_in_inventory) AS max_giorni,
    ROUND(365.0 / NULLIF(AVG(f.days_in_inventory), 0), 2) AS rotazioni_anno,
    SUM(f.sale_price) AS revenue,
    SUM(f.net_profit) AS profitto
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk AND p.is_current = TRUE
WHERE f.days_in_inventory IS NOT NULL
GROUP BY p.category_name
ORDER BY giorni_medi_giacenza ASC;
```

#### 6.2.3 Metriche Semi-Additive

**Misura**: `days_in_inventory`
- **Non additiva**: SUM(days_in_inventory) non ha senso
- **Semi-additiva**: AVG(days_in_inventory) è significativo per aggregazioni

#### 6.2.4 Esempio Output

| category_name | items_venduti | giorni_medi_giacenza | rotazioni_anno | profitto |
|---------------|---------------|----------------------|----------------|----------|
| PS5 Software | 8.200 | 12,5 | 29,2 | 15.800,00 |
| Switch Software | 5.100 | 18,3 | 19,9 | 9.200,00 |
| PS4 Software | 3.800 | 45,2 | 8,1 | 4.100,00 |
| Accessori | 1.200 | 78,5 | 4,6 | 1.800,00 |

#### 6.2.5 Insights

- **PS5 Software**: Rotazione rapida (12.5 giorni, 29 volte/anno)
- **Accessori**: Stock lento (78.5 giorni, 5 volte/anno)
- **Azione**: Ridurre approvvigionamento accessori

---

### Q6: Top Prodotti per Profitto

#### 6.2.1 Obiettivo

Identificare i **20 prodotti più profittevoli** per concentrare le risorse di marketing.

#### 6.2.2 SQL

```sql
SELECT
    p.product_name,
    p.category_name,
    COUNT(*) AS unita_vendute,
    SUM(f.sale_price) AS revenue,
    SUM(f.unit_cost) AS costo,
    SUM(f.net_profit) AS profitto_netto,
    ROUND(AVG(f.sale_price), 2) AS prezzo_medio_vendita,
    ROUND(SUM(f.net_profit) / NULLIF(SUM(f.sale_price), 0) * 100, 2) AS margine_pct
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk AND p.is_current = TRUE
GROUP BY p.product_name, p.category_name
ORDER BY profitto_netto DESC
LIMIT 20;
```

#### 6.2.3 Esempio Output

| product_name | category_name | unita_vendute | profitto_netto | margine_pct |
|--------------|---------------|---------------|----------------|-------------|
| The Legend of Zelda TOTK | Switch Software | 420 | 4.200,00 | 28,5 |
| FIFA 24 PS5 | PS5 Software | 850 | 3.800,00 | 22,1 |
| God of War Ragnarok | PS5 Software | 380 | 3.200,00 | 31,2 |

#### 6.2.4 Insights

- **Zelda TOTK**: Bestseller per profitto (€4.200)
- **GOW Ragnarok**: Miglior margine (31.2%)
- **Strategia**: Aumentare stock top-20, ridurre long-tail

---

### Q7: Drill-Across Acquisti → Vendite

#### 6.2.1 Obiettivo

Analizzare il **ciclo completo** del magazzino: cosa abbiamo comprato, cosa abbiamo venduto, cosa rimane in stock.

#### 6.2.2 SQL

```sql
WITH acquisti AS (
    SELECT
        p.product_id,
        p.product_name,
        p.category_name,
        SUM(fp.unit_price) AS costo_totale_acquisti,
        COUNT(*) AS qty_acquistata
    FROM main_dwh.fact_purchases fp
    JOIN main_dwh.dim_prodotto p ON fp.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY p.product_id, p.product_name, p.category_name
),
vendite AS (
    SELECT
        p.product_id,
        SUM(fs.sale_price) AS ricavo_totale_vendite,
        SUM(fs.net_profit) AS profitto_totale,
        COUNT(*) AS qty_venduta,
        ROUND(AVG(fs.days_in_inventory), 1) AS giorni_medi_giacenza
    FROM main_dwh.fact_sales fs
    JOIN main_dwh.dim_prodotto p ON fs.product_sk = p.product_sk AND p.is_current = TRUE
    GROUP BY p.product_id
)
SELECT
    COALESCE(a.product_name, 'Prodotti solo venduti') AS prodotto,
    COALESCE(a.category_name, '-') AS categoria,
    COALESCE(a.qty_acquistata, 0) AS acquistati,
    COALESCE(v.qty_venduta, 0) AS venduti,
    COALESCE(a.qty_acquistata, 0) - COALESCE(v.qty_venduta, 0) AS giacenza,
    ROUND(COALESCE(v.qty_venduta, 0)::DECIMAL / NULLIF(a.qty_acquistata, 0) * 100, 2) AS sell_through_pct,
    COALESCE(a.costo_totale_acquisti, 0) AS costo_acquisti,
    COALESCE(v.ricavo_totale_vendite, 0) AS ricavo_vendite,
    COALESCE(v.profitto_totale, 0) AS profitto,
    v.giorni_medi_giacenza
FROM acquisti a
FULL OUTER JOIN vendite v ON a.product_id = v.product_id
ORDER BY profitto DESC NULLS LAST
LIMIT 30;
```

#### 6.2.3 Pattern Drill-Across

```
┌───────────────────────────────────────────────────────────────────┐
│ DRILL-ACROSS: Join tra due Fact Table usando Conformed Dimension │
└───────────────────────────────────────────────────────────────────┘

  FACT_PURCHASES          DIM_PRODOTTO          FACT_SALES
        │                 (CONFORME)                 │
        └────────────►    product_id    ◄───────────┘
                              ↓
                    Aggregazioni separate:
                    • CTE acquisti
                    • CTE vendite
                              ↓
                    FULL OUTER JOIN su product_id
```

#### 6.2.4 Esempio Output

| prodotto | acquistati | venduti | giacenza | sell_through_pct | profitto |
|----------|------------|---------|----------|------------------|----------|
| FIFA 24 PS5 | 950 | 850 | 100 | 89,47 | 3.800,00 |
| Zelda TOTK | 500 | 420 | 80 | 84,00 | 4.200,00 |
| GOW Ragnarok | 400 | 380 | 20 | 95,00 | 3.200,00 |

#### 6.2.5 Insights

- **GOW Ragnarok**: Sell-through 95% (quasi esaurito)
- **FIFA 24**: 100 unità in giacenza (riassortimento necessario)
- **Metrica chiave**: Sell-through % ottimale = 85-95%

---

### Q8: Trend Year-over-Year

#### 6.2.1 Obiettivo

Comparare le **performance anno su anno** per identificare trend di crescita o declino.

#### 6.2.2 SQL

```sql
WITH vendite_mensili AS (
    SELECT
        t.year,
        t.month_number,
        t.month_name,
        SUM(f.sale_price) AS revenue,
        SUM(f.net_profit) AS profitto,
        COUNT(*) AS num_vendite
    FROM main_dwh.fact_sales f
    JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
    GROUP BY t.year, t.month_number, t.month_name
)
SELECT
    curr.year AS anno_corrente,
    curr.month_name AS mese,
    curr.revenue AS revenue_corrente,
    LAG(curr.revenue) OVER (PARTITION BY curr.month_number ORDER BY curr.year) AS revenue_anno_precedente,
    curr.revenue - LAG(curr.revenue) OVER (PARTITION BY curr.month_number ORDER BY curr.year) AS delta_revenue,
    ROUND((curr.revenue - LAG(curr.revenue) OVER (PARTITION BY curr.month_number ORDER BY curr.year))
          / NULLIF(LAG(curr.revenue) OVER (PARTITION BY curr.month_number ORDER BY curr.year), 0) * 100, 2) AS crescita_pct,
    curr.profitto AS profitto_corrente,
    LAG(curr.profitto) OVER (PARTITION BY curr.month_number ORDER BY curr.year) AS profitto_anno_precedente
FROM vendite_mensili curr
ORDER BY curr.year, curr.month_number;
```

#### 6.2.3 Window Function: LAG

```
LAG(revenue) OVER (PARTITION BY month_number ORDER BY year)

Mese    | 2023 Revenue | 2024 Revenue | LAG(2024) → 2023
--------|--------------|--------------|------------------
Gennaio | 5.000        | 6.200        | 5.000
Febbraio| 4.800        | 5.900        | 4.800
```

#### 6.2.4 Esempio Output

| anno_corrente | mese | revenue_corrente | revenue_anno_precedente | crescita_pct |
|---------------|------|------------------|-------------------------|--------------|
| 2024 | Gennaio | 6.200,00 | 5.000,00 | +24,00 |
| 2024 | Febbraio | 5.900,00 | 4.800,00 | +22,92 |
| 2024 | Marzo | 7.100,00 | 6.500,00 | +9,23 |

#### 6.2.5 Insights

- **Crescita costante**: +20-25% YoY
- **Stagionalità**: Picco a Dicembre (regali Natale)
- **Azione**: Incrementare stock pre-festività

---

### Q9: Confronto Prezzi vs CEX

#### 6.2.1 Obiettivo

Confrontare i **nostri prezzi di vendita** con quelli di CEX per valutare la competitività.

#### 6.2.2 SQL

```sql
SELECT
    p.product_name,
    p.category_name,
    ROUND(AVG(f.sale_price), 2) AS nostro_prezzo_medio,
    p.cex_sell_price AS prezzo_cex,
    ROUND(AVG(f.sale_price) - p.cex_sell_price, 2) AS diff_prezzo,
    ROUND((AVG(f.sale_price) - p.cex_sell_price) / NULLIF(p.cex_sell_price, 0) * 100, 2) AS diff_pct,
    COUNT(*) AS unita_vendute,
    SUM(f.net_profit) AS profitto_totale
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk AND p.is_current = TRUE
WHERE p.cex_sell_price IS NOT NULL
GROUP BY p.product_name, p.category_name, p.cex_sell_price
HAVING COUNT(*) >= 10  -- Almeno 10 vendite per affidabilità statistica
ORDER BY unita_vendute DESC
LIMIT 30;
```

#### 6.2.3 Esempio Output

| product_name | nostro_prezzo_medio | prezzo_cex | diff_pct | unita_vendute |
|--------------|---------------------|------------|----------|---------------|
| FIFA 24 PS5 | 28,50 | 30,00 | -5,00 | 850 |
| Zelda TOTK | 38,00 | 40,00 | -5,00 | 420 |
| GOW Ragnarok | 42,00 | 45,00 | -6,67 | 380 |

#### 6.2.4 Insights

- **Competitività**: Prezzi 5-7% sotto CEX
- **Strategia**: Prezzo attrattivo vs retailer
- **Opportunità**: Alcuni prodotti possono aumentare prezzo

---

### Q10: Dashboard KPI Esecutiva

#### 6.2.1 Obiettivo

Fornire una **vista consolidata** dei KPI principali per il management.

#### 6.2.2 SQL

```sql
WITH kpi_vendite AS (
    SELECT
        COUNT(*) AS totale_vendite,
        SUM(sale_price) AS revenue_totale,
        SUM(net_profit) AS profitto_totale,
        ROUND(AVG(sale_price), 2) AS aov,
        ROUND(SUM(net_profit) / NULLIF(SUM(sale_price), 0) * 100, 2) AS margine_pct,
        ROUND(AVG(days_in_inventory), 1) AS giorni_medi_giacenza
    FROM main_dwh.fact_sales
),
kpi_acquisti AS (
    SELECT
        COUNT(*) AS totale_acquisti,
        SUM(unit_price) AS costo_totale_acquisti,
        ROUND(AVG(unit_price), 2) AS costo_medio_acquisto,
        ROUND(AVG(days_to_arrival), 1) AS giorni_medi_consegna
    FROM main_dwh.fact_purchases
    WHERE item_status = 'SOLD'
),
kpi_inventario AS (
    SELECT
        COUNT(*) AS items_in_stock
    FROM main_dwh.fact_purchases
    WHERE item_status = 'IN_STOCK'
)
SELECT
    v.totale_vendite,
    v.revenue_totale,
    v.profitto_totale,
    v.margine_pct,
    v.aov AS valore_medio_ordine,
    a.totale_acquisti,
    a.costo_totale_acquisti,
    i.items_in_stock AS giacenza_corrente,
    v.giorni_medi_giacenza,
    a.giorni_medi_consegna,
    ROUND(v.revenue_totale / NULLIF(a.costo_totale_acquisti, 0), 2) AS roi
FROM kpi_vendite v, kpi_acquisti a, kpi_inventario i;
```

#### 6.2.3 Esempio Output (Single Row)

| Metrica | Valore |
|---------|--------|
| Totale Vendite | 33.750 |
| Revenue Totale | €122.000 |
| Profitto Totale | €32.400 |
| Margine % | 26,56% |
| Valore Medio Ordine | €36,15 |
| Totale Acquisti | 28.200 |
| Costo Acquisti | €89.600 |
| Giacenza Corrente | 3.580 items |
| Giorni Medi Giacenza | 18,5 |
| ROI | 1,36 |

#### 6.2.4 Insights

- **Profittabilità**: Margine 26.6%, ROI 1.36 (sano)
- **Efficienza**: Rotazione ogni 18.5 giorni
- **Stock**: 3.580 items in stock (monitorare)

---

### Q11: Analisi Stagionalità

#### 6.2.1 Obiettivo

Identificare **pattern stagionali** nelle vendite per pianificare approvvigionamenti.

#### 6.2.2 SQL

```sql
SELECT
    t.month_number,
    t.month_name,
    t.year,
    COUNT(*) AS num_vendite,
    SUM(f.sale_price) AS revenue,
    ROUND(AVG(f.sale_price), 2) AS aov,
    ROUND(AVG(COUNT(*)) OVER (PARTITION BY t.month_number), 0) AS media_vendite_mese,
    ROUND(
        (COUNT(*) - AVG(COUNT(*)) OVER (PARTITION BY t.month_number))
        / NULLIF(AVG(COUNT(*)) OVER (PARTITION BY t.month_number), 0) * 100, 2
    ) AS scostamento_pct_vs_media
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
GROUP BY t.year, t.month_number, t.month_name
ORDER BY t.month_number, t.year;
```

#### 6.2.3 Esempio Output

| month_name | year | num_vendite | revenue | media_vendite_mese | scostamento_pct |
|------------|------|-------------|---------|--------------------|-----------------|
| Gennaio | 2024 | 2.100 | 8.200 | 1.950 | +7,69 |
| Dicembre | 2024 | 4.500 | 18.500 | 3.200 | +40,63 |

#### 6.2.4 Insights

- **Picco**: Dicembre (+40% vs media) per regali
- **Bassa stagione**: Agosto (-15% vs media)
- **Azione**: Stock up Ottobre-Novembre

---

## 6.3 Pattern SQL Avanzati Utilizzati

### 6.3.1 Window Functions

| Funzione | Uso | Query |
|----------|-----|-------|
| `LAG()` | Comparazione temporale | Q8 (YoY) |
| `AVG() OVER()` | Media mobile | Q11 (Stagionalità) |
| `ROW_NUMBER()` | Ranking | Implicito in Q6 (TOP 20) |

### 6.3.2 CTE (Common Table Expressions)

Tutte le query complesse (Q7, Q8, Q10, Q11) usano CTE per:
- Modularità del codice
- Riutilizzo di aggregazioni
- Migliore leggibilità

### 6.3.3 Conformed Dimensions

- **Q7** (Drill-Across): Join `fact_purchases` e `fact_sales` tramite `dim_prodotto`
- Garantisce consistenza tra metriche di acquisto e vendita

### 6.3.4 Gestione NULL

```sql
NULLIF(divisor, 0)  -- Evita divisione per zero
COALESCE(value, 0)  -- Gestisce valori mancanti
```

Usato pervasivamente per robustezza.

---

## 6.4 Performance delle Query

### 6.4.1 Stima Tempi di Esecuzione (su 100K righe)

| Query | Complessità | Tempo Stimato | Indici Usati |
|-------|-------------|---------------|--------------|
| Q1 | Media | ~150ms | idx_fs_date, idx_fs_product |
| Q2 | Bassa | ~80ms | idx_fs_platform |
| Q3 | Media | ~120ms | idx_fs_geography |
| Q7 | Alta | ~250ms | idx_fs_product, idx_fp_product |
| Q10 | Alta | ~300ms | Full scan (aggregazione totale) |

### 6.4.2 Ottimizzazioni Applicate

1. **Indici composti**: `(date_sk, product_sk)` per Q1
2. **Filtro is_current**: `WHERE p.is_current = TRUE` per SCD Type 2
3. **LIMIT**: Q6 limita a 20 righe
4. **Aggregazioni pre-calcolate**: `net_profit` già calcolato in fact table

---

## 6.5 Utilizzo Pratico delle Query

### 6.5.1 Come Eseguire le Query

**Opzione 1: DuckDB CLI**
```bash
cd /Users/ferra/Developing/ids-group/warehouse/dw_videogiochi
duckdb warehouse.duckdb < analyses/sample_queries_pure.sql
```

**Opzione 2: DuckDB REPL Interattivo**
```bash
duckdb warehouse.duckdb
D SELECT * FROM main_dwh.fact_sales LIMIT 5;
```

**Opzione 3: Python + DuckDB**
```python
import duckdb

conn = duckdb.connect('warehouse.duckdb')
result = conn.execute("""
    SELECT category_name, SUM(net_profit) AS profit
    FROM main_dwh.fact_sales f
    JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
    GROUP BY category_name
""").fetchdf()

print(result)
```

### 6.5.2 Integrazione con BI Tools

Le query sono compatibili con:
- **Tableau**: Connessione diretta a DuckDB
- **Power BI**: Via ODBC driver DuckDB
- **Metabase**: Supporto nativo DuckDB
- **Looker**: Custom SQL runner

---

## 6.6 Estensioni Future

### 6.6.1 Query Avanzate Potenziali

1. **Cohort Analysis**: Analisi coorti clienti per retention
2. **RFM Segmentation**: Recency, Frequency, Monetary
3. **Market Basket Analysis**: Prodotti acquistati insieme
4. **Forecasting**: Previsione vendite con ML su dati storici
5. **Anomaly Detection**: Identificazione outlier nei prezzi

### 6.6.2 Dashboard Automatizzate

```sql
-- Vista materializzata per dashboard real-time
CREATE VIEW main_dwh.v_kpi_dashboard AS
SELECT ... FROM main_dwh.fact_sales ...;

-- Refresh schedulato (via cron + dbt)
0 6 * * * cd /path/to/dbt && dbt run --select v_kpi_dashboard
```

---

## 6.7 Conclusioni

Le query progettate coprono **6 aree analitiche chiave**:

1. **Profittabilità**: Q1, Q2, Q6, Q9
2. **Geografia**: Q3
3. **Clienti**: Q4
4. **Operazioni**: Q5, Q7
5. **Temporali**: Q8, Q11
6. **Executive**: Q10

Tutte sfruttano lo **Star Schema** per:
- Join semplici (max 3-4 tabelle)
- Performance ottimale (<300ms)
- Leggibilità per utenti business
