{{ config(
    materialized='incremental',
    unique_key='sale_id',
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

vinted_sales as (
    select
        sale_id as source_sale_id,
        customer_id as source_customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name,
        updated_at
    from {{ ref('stg_vinted_sales') }}
    cross join last_update lu
    where sale_id is not null
    and updated_at > lu.max_updated_at
),

ebay_sales as (
    select
        sale_id as source_sale_id,
        customer_id as source_customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name,
        updated_at
    from {{ ref('stg_ebay_sales') }}
    cross join last_update lu
    where sale_id is not null
    and updated_at > lu.max_updated_at
),

all_sales as (
    select * from vinted_sales
    union all
    select * from ebay_sales
)

select
    {{ generate_surrogate_key(['s.platform_name', 's.source_sale_id']) }} as sale_id,
    s.source_sale_id,
    pl.platform_id,
    {{ generate_surrogate_key(['s.platform_name', 's.source_customer_id']) }} as customer_id,
    s.sale_date,
    s.total_amount,
    s.fees,
    s.packaging_cost,
    s.sponsorship_cost,
    current_timestamp::timestamp as created_at,
    s.updated_at::timestamp as updated_at
from all_sales s
left join {{ ref('platform') }} pl on s.platform_name = pl.platform_name
