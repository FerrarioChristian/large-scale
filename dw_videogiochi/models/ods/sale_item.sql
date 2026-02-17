{{ config(materialized='table') }}

with vinted_items as (
    select
        vi.sale_id as source_sale_id,
        vi.product_item_id as item_id,
        vi.sale_price,
        vi.sold_at,
        vs.platform_name
    from {{ ref('stg_vinted_sale_items') }} vi
    join {{ ref('stg_vinted_sales') }} vs on vi.sale_id = vs.sale_id
    where vi.product_item_id is not null
),

ebay_items as (
    select
        ei.sale_id as source_sale_id,
        ei.product_item_id as item_id,
        ei.sale_price,
        ei.sold_at,
        es.platform_name
    from {{ ref('stg_ebay_sale_items') }} ei
    join {{ ref('stg_ebay_sales') }} es on ei.sale_id = es.sale_id
    where ei.product_item_id is not null
),

all_items as (
    select * from vinted_items
    union all
    select * from ebay_items
)

select
    {{ generate_surrogate_key(['s.platform_name', 's.source_sale_id', 's.item_id']) }} as sale_item_id,
    {{ generate_surrogate_key(['s.platform_name', 's.source_sale_id']) }} as sale_id,
    coalesce(pi.item_id, -1) as item_id,
    s.sale_price,
    s.sold_at::timestamp as sold_at,
    current_timestamp::timestamp as created_at
from all_items s
left join {{ ref('purchase_item') }} pi on s.item_id = pi.item_id
