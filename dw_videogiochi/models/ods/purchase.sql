{{ config(materialized='table') }}

with purchases as (
    select
        purchase_id,
        order_number,
        purchase_date,
        total_price as total_amount,
        purchase_status as status,
        tracking_code,
        expected_arrival,
        actual_arrival,
        'Vinted' as platform_name
    from {{ ref('stg_vinted_purchases') }}
    where purchase_id is not null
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
from purchases p
left join {{ ref('platform') }} pl on p.platform_name = pl.platform_name
