{{ config(materialized='table') }}

with items as (
    select
        product_item_id as item_id,
        purchase_id,
        product_model_id as product_id,
        unit_price,
        item_status as status,
        item_created_at as created_at
    from {{ ref('stg_vinted_purchase_items') }}
    where product_item_id is not null
)

select
    i.item_id,
    i.purchase_id,
    i.product_id,
    i.unit_price,
    coalesce(i.status, 'INCOMING') as status,
    coalesce(i.created_at, current_timestamp) as created_at,
    current_timestamp as updated_at
from items i
