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
    row_number() over (order by s.sale_id, s.item_id) as sale_item_id,
    s.sale_id,
    coalesce(pi.item_id, -1) as item_id,
    s.sale_price,
    s.sold_at::timestamp as sold_at,
    current_timestamp::timestamp as created_at
from all_items s
left join {{ ref('purchase_item') }} pi on s.item_id = pi.item_id
