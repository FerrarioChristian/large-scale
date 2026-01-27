{{ config(materialized='table') }}

with vinted_items as (
    select
        sale_id,
        product_item_id as item_id,
        sale_price,
        sold_at
    from {{ ref('stg_vinted_sale_items') }}
    where product_item_id is not null
),

ebay_items as (
    select
        sale_id,
        product_item_id as item_id,
        sale_price,
        sold_at
    from {{ ref('stg_ebay_sale_items') }}
    where product_item_id is not null
),

all_items as (
    select * from vinted_items
    union all
    select * from ebay_items
)

select
    row_number() over (order by sale_id, item_id) as sale_item_id,
    sale_id,
    item_id,
    sale_price,
    sold_at,
    current_timestamp as created_at
from all_items
