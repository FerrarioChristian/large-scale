{{ config(
    materialized='incremental',
    unique_key='purchase_id',
    on_schema_change='append_new_columns'
) }}

{% if is_incremental() %}
-- Pre-calculate the max updated_at to avoid aggregate in WHERE clause
with last_update as (
    select coalesce(max(updated_at), '0001-01-01 00:00:00'::timestamp) as max_updated_at
    from {{ this }}
),
{% else %}
with last_update as (
    select '0001-01-01 00:00:00'::timestamp as max_updated_at
),
{% endif %}

vinted_purchases as (
    select
        purchase_id,
        order_number,
        purchase_date,
        total_price as total_amount,
        purchase_status as status,
        tracking_code,
        expected_arrival,
        actual_arrival,
        platform_name,
        updated_at
    from {{ ref('stg_vinted_purchases') }}
    cross join last_update lu
    where purchase_id is not null
    and updated_at > lu.max_updated_at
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
        platform_name,
        updated_at
    from {{ ref('stg_manual_purchases') }}
    cross join last_update lu
    where purchase_id is not null
    and updated_at > lu.max_updated_at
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
    current_timestamp::timestamp as created_at,
    p.updated_at::timestamp as updated_at
from all_purchases p
left join {{ ref('platform') }} pl on p.platform_name = pl.platform_name
