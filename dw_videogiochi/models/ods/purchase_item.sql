{{ config(
    materialized='incremental',
    unique_key='item_id'
) }}

with vinted_items as (
    select
        product_item_id as item_id,
        purchase_id,
        product_model_id as product_id,
        unit_price,
        item_status as status,
        item_created_at as created_at
    from {{ ref('stg_vinted_purchase_items') }}
    where product_item_id is not null
),

manual_items as (
    select
        product_item_id as item_id,
        purchase_id,
        product_model_id as product_id,
        unit_price,
        item_status as status,
        created_at
    from {{ ref('stg_manual_purchase_items') }}
    where product_item_id is not null
),

all_items as (
    select * from vinted_items
    union all
    select * from manual_items
)

select
    i.item_id,
    i.purchase_id,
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
