-- ============================================
-- QUERY SQL PURE - ESEGUIBILI DIRETTAMENTE IN DUCKDB
-- ============================================
-- IMPORTANTE: Esegui prima "dbt run" per popolare le tabelle main_dwh.*
-- Gli schemi sono: main_staging, main_ods, main_dwh

-- =============================================
-- Q1: Profitto per categoria e mese
-- =============================================
SELECT
    t.year,
    t.month_name,
    t.month_number,
    p.category_name,
    SUM(f.sale_price) AS revenue,
    SUM(f.unit_cost) AS cost,
    SUM(f.gross_profit) AS gross_profit,
    SUM(f.net_profit) AS net_profit,
    ROUND(SUM(f.net_profit) / NULLIF(SUM(f.sale_price), 0) * 100, 2) AS margin_pct,
    SUM(f.quantity) AS units_sold
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
GROUP BY t.year, t.month_name, t.month_number, p.category_name
ORDER BY t.year, t.month_number, p.category_name;


-- =============================================
-- Q2: Performance per piattaforma
-- =============================================
SELECT
    pl.platform_name,
    pl.platform_type,
    COUNT(DISTINCT f.sale_id) AS total_orders,
    SUM(f.quantity) AS units_sold,
    SUM(f.sale_price) AS revenue,
    SUM(f.fees) AS total_fees,
    SUM(f.net_profit) AS net_profit,
    ROUND(AVG(f.sale_price), 2) AS avg_sale_price,
    ROUND(AVG(f.net_profit), 2) AS avg_profit_per_item
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_piattaforma pl ON f.platform_sk = pl.platform_sk
GROUP BY pl.platform_name, pl.platform_type
ORDER BY net_profit DESC;


-- =============================================
-- Q3: Analisi per zona geografica (spedizioni)
-- =============================================
SELECT
    g.shipping_zone,
    g.country_name,
    COUNT(DISTINCT f.sale_id) AS total_orders,
    SUM(f.quantity) AS units_sold,
    SUM(f.sale_price) AS revenue,
    SUM(f.shipping_cost) AS shipping_costs,
    SUM(f.net_profit) AS net_profit,
    ROUND(AVG(f.shipping_cost), 2) AS avg_shipping_cost
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_geografia g ON f.geography_sk = g.geography_sk
GROUP BY g.shipping_zone, g.country_name
ORDER BY g.shipping_zone, net_profit DESC;


-- =============================================
-- Q4: Segmentazione clienti
-- =============================================
SELECT
    c.customer_segment,
    COUNT(DISTINCT c.customer_sk) AS num_customers,
    SUM(f.quantity) AS total_items_purchased,
    SUM(f.sale_price) AS total_revenue,
    SUM(f.net_profit) AS total_profit,
    ROUND(AVG(c.lifetime_value), 2) AS avg_ltv,
    ROUND(SUM(f.sale_price) / NULLIF(COUNT(DISTINCT c.customer_sk), 0), 2) AS revenue_per_customer
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_cliente c ON f.customer_sk = c.customer_sk
GROUP BY c.customer_segment
ORDER BY total_profit DESC;


-- =============================================
-- Q5: Rotazione magazzino (giorni medi in inventario)
-- =============================================
SELECT
    p.category_name,
    COUNT(*) AS items_sold,
    ROUND(AVG(f.days_in_inventory), 1) AS avg_days_in_inventory,
    MIN(f.days_in_inventory) AS min_days,
    MAX(f.days_in_inventory) AS max_days
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
WHERE f.days_in_inventory IS NOT NULL
GROUP BY p.category_name
ORDER BY avg_days_in_inventory;


-- =============================================
-- Q6: Top 10 prodotti per profitto
-- =============================================
SELECT
    p.product_name,
    p.category_name,
    SUM(f.quantity) AS units_sold,
    SUM(f.sale_price) AS revenue,
    SUM(f.net_profit) AS profit,
    ROUND(AVG(f.sale_price), 2) AS avg_price,
    ROUND(AVG(f.net_profit), 2) AS avg_profit
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
GROUP BY p.product_sk, p.product_name, p.category_name
ORDER BY profit DESC
LIMIT 10;


-- =============================================
-- Q7: Drill-Across: Ciclo acquisto → vendita
-- =============================================
WITH acquisti AS (
    SELECT
        p.category_name,
        SUM(fp.unit_price) AS costo_totale,
        SUM(fp.quantity) AS qty_acquistata
    FROM main_dwh.fact_purchases fp
    JOIN main_dwh.dim_prodotto p ON fp.product_sk = p.product_sk
    GROUP BY p.category_name
),
vendite AS (
    SELECT
        p.category_name,
        SUM(fs.sale_price) AS ricavo_totale,
        SUM(fs.net_profit) AS profitto,
        SUM(fs.quantity) AS qty_venduta,
        AVG(fs.days_in_inventory) AS avg_giacenza
    FROM main_dwh.fact_sales fs
    JOIN main_dwh.dim_prodotto p ON fs.product_sk = p.product_sk
    GROUP BY p.category_name
)
SELECT
    COALESCE(a.category_name, v.category_name) AS categoria,
    a.qty_acquistata,
    v.qty_venduta,
    a.qty_acquistata - COALESCE(v.qty_venduta, 0) AS giacenza_attuale,
    ROUND(a.costo_totale, 2) AS costo_totale,
    ROUND(v.ricavo_totale, 2) AS ricavo_totale,
    ROUND(v.profitto, 2) AS profitto,
    ROUND(v.qty_venduta::DECIMAL / NULLIF(a.qty_acquistata, 0) * 100, 2) AS sell_through_pct,
    ROUND(v.avg_giacenza, 1) AS giorni_medi_giacenza
FROM acquisti a
FULL OUTER JOIN vendite v ON a.category_name = v.category_name
ORDER BY profitto DESC NULLS LAST;


-- =============================================
-- Q8: Andamento mensile delle vendite (YoY)
-- =============================================
SELECT
    t.year,
    t.month_number,
    t.month_name,
    SUM(f.sale_price) AS revenue,
    SUM(f.net_profit) AS profit,
    SUM(f.quantity) AS units,
    LAG(SUM(f.sale_price)) OVER (PARTITION BY t.month_number ORDER BY t.year) AS prev_year_revenue,
    ROUND(
        (SUM(f.sale_price) - LAG(SUM(f.sale_price)) OVER (PARTITION BY t.month_number ORDER BY t.year))
        / NULLIF(LAG(SUM(f.sale_price)) OVER (PARTITION BY t.month_number ORDER BY t.year), 0) * 100,
        2
    ) AS yoy_growth_pct
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_tempo t ON f.date_sk = t.date_sk
GROUP BY t.year, t.month_number, t.month_name
ORDER BY t.year, t.month_number;


-- =============================================
-- Q9: Analisi prezzi CEX vs prezzi vendita
-- =============================================
SELECT
    p.category_name,
    COUNT(*) AS items_sold,
    ROUND(AVG(f.sale_price), 2) AS avg_sale_price,
    ROUND(AVG(p.cex_sell_price), 2) AS avg_cex_sell_price,
    ROUND(AVG(f.sale_price - p.cex_sell_price), 2) AS avg_diff_from_cex,
    ROUND(AVG((f.sale_price / NULLIF(p.cex_sell_price, 0) - 1) * 100), 2) AS pct_above_cex
FROM main_dwh.fact_sales f
JOIN main_dwh.dim_prodotto p ON f.product_sk = p.product_sk
WHERE p.cex_sell_price IS NOT NULL AND p.cex_sell_price > 0
GROUP BY p.category_name
ORDER BY pct_above_cex DESC;


-- =============================================
-- Q10: KPI Dashboard Summary
-- =============================================
SELECT
    COUNT(DISTINCT f.sale_id) AS total_orders,
    SUM(f.quantity) AS total_items_sold,
    ROUND(SUM(f.sale_price), 2) AS total_revenue,
    ROUND(SUM(f.gross_profit), 2) AS total_gross_profit,
    ROUND(SUM(f.net_profit), 2) AS total_net_profit,
    ROUND(SUM(f.fees), 2) AS total_fees_paid,
    ROUND(AVG(f.sale_price), 2) AS avg_item_price,
    ROUND(AVG(f.net_profit), 2) AS avg_profit_per_item,
    ROUND(SUM(f.net_profit) / NULLIF(SUM(f.sale_price), 0) * 100, 2) AS overall_margin_pct,
    ROUND(AVG(f.days_in_inventory), 1) AS avg_days_in_inventory
FROM main_dwh.fact_sales f;


-- =============================================
-- Q11: Verifica integrità dati - Conteggi per layer
-- =============================================
SELECT 'Vinted Sales (raw)' AS layer, COUNT(*) AS count FROM read_csv_auto('../sources/vinted/sales.csv')
UNION ALL
SELECT 'Vinted Purchases (raw)', COUNT(*) FROM read_csv_auto('../sources/vinted/purchases.csv')
UNION ALL
SELECT 'ODS - Sales', COUNT(*) FROM main_ods.sale
UNION ALL
SELECT 'ODS - Purchases', COUNT(*) FROM main_ods.purchase
UNION ALL
SELECT 'ODS - Products', COUNT(*) FROM main_ods.product
UNION ALL
SELECT 'DWH - Fact Sales', COUNT(*) FROM main_dwh.fact_sales
UNION ALL
SELECT 'DWH - Fact Purchases', COUNT(*) FROM main_dwh.fact_purchases;
