{{ config(materialized='table') }}

with items as (
    select
        row_number() over (order by sale_id, product_item_id) as sale_item_id,
        sale_id,
        product_item_id as item_id,
        sale_price,
        sold_at
    from {{ ref('stg_vinted_sale_items') }}
    where product_item_id is not null
)

select
    sale_item_id,
    sale_id,
    item_id,
    sale_price,
    sold_at,
    current_timestamp as created_at
from items
