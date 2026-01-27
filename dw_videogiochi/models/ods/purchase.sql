{{ config(materialized='table') }}

with vinted_purchases as (
    select
        purchase_id,
        order_number,
        purchase_date,
        total_price as total_amount,
        purchase_status as status,
        tracking_code,
        expected_arrival,
        actual_arrival,
        platform_name
    from {{ ref('stg_vinted_purchases') }}
    where purchase_id is not null
),

manual_purchases as (
    select
        purchase_id,
        order_number,
        purchase_date,
        total_price as total_amount,
        purchase_status as status,
        tracking_code,
        expected_arrival,
        actual_arrival,
        platform_name
    from {{ ref('stg_manual_purchases') }}
    where purchase_id is not null
),

all_purchases as (
    select * from vinted_purchases
    union all
    select * from manual_purchases
)

select
    p.purchase_id,
    pl.platform_id,
    p.order_number,
    p.purchase_date,
    p.total_amount,
    p.status,
    p.tracking_code,
    p.expected_arrival,
    p.actual_arrival,
    null as source_geo_id,
    current_timestamp as created_at
from all_purchases p
left join {{ ref('platform') }} pl on p.platform_name = pl.platform_name
