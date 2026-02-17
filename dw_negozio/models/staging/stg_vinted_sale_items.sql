{{ config(materialized='view') }}

-- Esplode gli items dalle vendite Vinted (dal JSON API)
-- Ogni transazione ha un array order.items che viene unnested

with sales as (
    select * from {{ ref('stg_vinted_sales') }}
    where order_items is not null
),

items_exploded as (
    select
        s.sale_id,
        s.sale_date,
        s.customer_id,
        s.shipping_country_code,
        s.fees,
        s.sponsorship_cost,
        s.packaging_cost,
        s.shipping_price,
        unnest(s.order_items) as item
    from sales s
),

items_parsed as (
    select
        sale_id,
        sale_date,
        customer_id,
        shipping_country_code,
        fees,
        sponsorship_cost,
        packaging_cost,
        shipping_price,
        item.id::bigint as product_item_id,
        item.productModelId::int as product_model_id,
        item.title as product_name,
        item.cexBoxId as cex_box_id,
        null as category_name,
        item.price.amount::decimal(10,2) as sale_price,
        0.00::decimal(10,2) as unit_cost,
        sale_date as sold_at
    from items_exploded
)

select * from items_parsed
