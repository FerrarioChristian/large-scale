{{ config(materialized='view') }}

-- Esplode gli items dagli acquisti Vinted (dal JSON API)
-- Ogni transazione ha un array order.items che viene unnested

with purchases as (
    select * from {{ ref('stg_vinted_purchases') }}
    where order_items is not null
),

items_exploded as (
    select
        p.purchase_id,
        p.purchase_date,
        p.total_price,
        p.purchase_status,
        p.tracking_code,
        p.expected_arrival,
        p.actual_arrival,
        unnest(p.order_items) as item
    from purchases p
),

items_parsed as (
    select
        purchase_id,
        purchase_date,
        total_price,
        purchase_status,
        tracking_code,
        expected_arrival,
        actual_arrival,
        item.id::bigint as product_item_id,
        item.productModelId::int as product_model_id,
        item.title as product_name,
        item.cexBoxId as cex_box_id,
        null as category_name,
        item.price.amount::decimal(10,2) as unit_price,
        item.status as item_status,
        purchase_date as item_created_at
    from items_exploded
)

select * from items_parsed
