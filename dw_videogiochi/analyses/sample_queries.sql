-- ============================================
-- SAMPLE ANALYSIS QUERIES FOR DW_VIDEOGIOCHI
-- ============================================

-- =============================================
-- Q1: Profitto per categoria e mese
-- =============================================
select
    t.year,
    t.month_name,
    t.month_number,
    p.category_name,
    sum(f.sale_price) as revenue,
    sum(f.unit_cost) as cost,
    sum(f.gross_profit) as gross_profit,
    sum(f.net_profit) as net_profit,
    round(sum(f.net_profit) / nullif(sum(f.sale_price), 0) * 100, 2) as margin_pct,
    sum(f.quantity) as units_sold
from {{ ref('fact_sales') }} f
join {{ ref('dim_tempo') }} t on f.date_sk = t.date_sk
join {{ ref('dim_prodotto') }} p on f.product_sk = p.product_sk
group by t.year, t.month_name, t.month_number, p.category_name
order by t.year, t.month_number, p.category_name;


-- =============================================
-- Q2: Performance per piattaforma
-- =============================================
select
    pl.platform_name,
    pl.platform_type,
    count(distinct f.sale_id) as total_orders,
    sum(f.quantity) as units_sold,
    sum(f.sale_price) as revenue,
    sum(f.fees) as total_fees,
    sum(f.net_profit) as net_profit,
    round(avg(f.sale_price), 2) as avg_sale_price,
    round(avg(f.net_profit), 2) as avg_profit_per_item
from {{ ref('fact_sales') }} f
join {{ ref('dim_piattaforma') }} pl on f.platform_sk = pl.platform_sk
group by pl.platform_name, pl.platform_type
order by net_profit desc;


-- =============================================
-- Q3: Analisi per zona geografica (spedizioni)
-- =============================================
select
    g.shipping_zone,
    g.country_name,
    count(distinct f.sale_id) as total_orders,
    sum(f.quantity) as units_sold,
    sum(f.sale_price) as revenue,
    sum(f.shipping_cost) as shipping_costs,
    sum(f.net_profit) as net_profit,
    round(avg(f.shipping_cost), 2) as avg_shipping_cost
from {{ ref('fact_sales') }} f
join {{ ref('dim_geografia') }} g on f.geography_sk = g.geography_sk
group by g.shipping_zone, g.country_name
order by g.shipping_zone, net_profit desc;


-- =============================================
-- Q4: Segmentazione clienti
-- =============================================
select
    c.customer_segment,
    count(distinct c.customer_sk) as num_customers,
    sum(f.quantity) as total_items_purchased,
    sum(f.sale_price) as total_revenue,
    sum(f.net_profit) as total_profit,
    round(avg(c.lifetime_value), 2) as avg_ltv,
    round(sum(f.sale_price) / nullif(count(distinct c.customer_sk), 0), 2) as revenue_per_customer
from {{ ref('fact_sales') }} f
join {{ ref('dim_cliente') }} c on f.customer_sk = c.customer_sk
group by c.customer_segment
order by total_profit desc;


-- =============================================
-- Q5: Rotazione magazzino (giorni medi in inventario)
-- =============================================
select
    p.category_name,
    count(*) as items_sold,
    round(avg(f.days_in_inventory), 1) as avg_days_in_inventory,
    min(f.days_in_inventory) as min_days,
    max(f.days_in_inventory) as max_days
from {{ ref('fact_sales') }} f
join {{ ref('dim_prodotto') }} p on f.product_sk = p.product_sk
where f.days_in_inventory is not null
group by p.category_name
order by avg_days_in_inventory;


-- =============================================
-- Q6: Top 10 prodotti per profitto
-- =============================================
select
    p.product_name,
    p.category_name,
    sum(f.quantity) as units_sold,
    sum(f.sale_price) as revenue,
    sum(f.net_profit) as profit,
    round(avg(f.sale_price), 2) as avg_price,
    round(avg(f.net_profit), 2) as avg_profit
from {{ ref('fact_sales') }} f
join {{ ref('dim_prodotto') }} p on f.product_sk = p.product_sk
group by p.product_sk, p.product_name, p.category_name
order by profit desc
limit 10;


-- =============================================
-- Q7: Drill-Across: Ciclo acquisto → vendita
-- =============================================
with acquisti as (
    select
        p.category_name,
        sum(fp.unit_price) as costo_totale,
        sum(fp.quantity) as qty_acquistata
    from {{ ref('fact_purchases') }} fp
    join {{ ref('dim_prodotto') }} p on fp.product_sk = p.product_sk
    group by p.category_name
),
vendite as (
    select
        p.category_name,
        sum(fs.sale_price) as ricavo_totale,
        sum(fs.net_profit) as profitto,
        sum(fs.quantity) as qty_venduta,
        avg(fs.days_in_inventory) as avg_giacenza
    from {{ ref('fact_sales') }} fs
    join {{ ref('dim_prodotto') }} p on fs.product_sk = p.product_sk
    group by p.category_name
)
select
    coalesce(a.category_name, v.category_name) as categoria,
    a.qty_acquistata,
    v.qty_venduta,
    a.qty_acquistata - coalesce(v.qty_venduta, 0) as giacenza_attuale,
    round(a.costo_totale, 2) as costo_totale,
    round(v.ricavo_totale, 2) as ricavo_totale,
    round(v.profitto, 2) as profitto,
    round(v.qty_venduta::decimal / nullif(a.qty_acquistata, 0) * 100, 2) as sell_through_pct,
    round(v.avg_giacenza, 1) as giorni_medi_giacenza
from acquisti a
full outer join vendite v on a.category_name = v.category_name
order by profitto desc nulls last;


-- =============================================
-- Q8: Andamento mensile delle vendite (YoY)
-- =============================================
select
    t.year,
    t.month_number,
    t.month_name,
    sum(f.sale_price) as revenue,
    sum(f.net_profit) as profit,
    sum(f.quantity) as units,
    lag(sum(f.sale_price)) over (partition by t.month_number order by t.year) as prev_year_revenue,
    round(
        (sum(f.sale_price) - lag(sum(f.sale_price)) over (partition by t.month_number order by t.year))
        / nullif(lag(sum(f.sale_price)) over (partition by t.month_number order by t.year), 0) * 100,
        2
    ) as yoy_growth_pct
from {{ ref('fact_sales') }} f
join {{ ref('dim_tempo') }} t on f.date_sk = t.date_sk
group by t.year, t.month_number, t.month_name
order by t.year, t.month_number;


-- =============================================
-- Q9: Analisi prezzi CEX vs prezzi vendita
-- =============================================
select
    p.category_name,
    count(*) as items_sold,
    round(avg(f.sale_price), 2) as avg_sale_price,
    round(avg(p.cex_sell_price), 2) as avg_cex_sell_price,
    round(avg(f.sale_price - p.cex_sell_price), 2) as avg_diff_from_cex,
    round(avg((f.sale_price / nullif(p.cex_sell_price, 0) - 1) * 100), 2) as pct_above_cex
from {{ ref('fact_sales') }} f
join {{ ref('dim_prodotto') }} p on f.product_sk = p.product_sk
where p.cex_sell_price is not null and p.cex_sell_price > 0
group by p.category_name
order by pct_above_cex desc;


-- =============================================
-- Q10: KPI Dashboard Summary
-- =============================================
select
    count(distinct f.sale_id) as total_orders,
    sum(f.quantity) as total_items_sold,
    round(sum(f.sale_price), 2) as total_revenue,
    round(sum(f.gross_profit), 2) as total_gross_profit,
    round(sum(f.net_profit), 2) as total_net_profit,
    round(sum(f.fees), 2) as total_fees_paid,
    round(avg(f.sale_price), 2) as avg_item_price,
    round(avg(f.net_profit), 2) as avg_profit_per_item,
    round(sum(f.net_profit) / nullif(sum(f.sale_price), 0) * 100, 2) as overall_margin_pct,
    round(avg(f.days_in_inventory), 1) as avg_days_in_inventory
from {{ ref('fact_sales') }} f;
