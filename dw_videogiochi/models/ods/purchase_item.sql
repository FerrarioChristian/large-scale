{{ config(
    materialized='incremental',
    unique_key='item_id'
) }}

with vinted_items as (
    select
        product_item_id as item_id,
        purchase_id as source_purchase_id,
        product_model_id as product_id,
        unit_price,
        item_status as status,
        item_created_at as created_at,
        'Vinted' as platform_name
    from {{ ref('stg_vinted_purchase_items') }}
    where product_item_id is not null
),

manual_items as (
    select
        mi.product_item_id as item_id,
        mi.purchase_id as source_purchase_id,
        mi.product_model_id as product_id,
        mi.unit_price,
        mi.item_status as status,
        mi.created_at,
        mp.platform_name
    from {{ ref('stg_manual_purchase_items') }} mi
    join {{ ref('stg_manual_purchases') }} mp on mi.purchase_id = mp.purchase_id
    where mi.product_item_id is not null
),

all_items as (
    select * from vinted_items
    union all
    select * from manual_items
)

select
    i.item_id,
    {{ generate_surrogate_key(['i.platform_name', 'i.source_purchase_id']) }} as purchase_id,
    i.product_id,
    i.unit_price,
    coalesce(i.status, 'INCOMING') as status,
    coalesce(i.created_at, current_timestamp)::timestamp as created_at,
    current_timestamp::timestamp as updated_at
from all_items i
{% if is_incremental() %}
    where item_id not in (select item_id from {{ this }})
{% endif %}
union all
select
    -1 as item_id,
    null as purchase_id,
    null as product_id,
    0.0 as unit_price,
    'UNKNOWN' as status,
    '0001-01-01'::timestamp as created_at,
    '0001-01-01'::timestamp as updated_at
{% if is_incremental() %}
    where -1 not in (select item_id from {{ this }})
{% endif %}
