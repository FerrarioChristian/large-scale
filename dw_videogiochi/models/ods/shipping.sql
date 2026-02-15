{{ config(
    materialized='incremental',
    unique_key='shipping_id'
) }}

with vinted_shipping as (
    select
        shipping_id,
        sale_id,
        tracking_code,
        null::varchar as carrier,
        shipping_country_code as country_code,
        shipping_price as price,
        null::timestamp as shipped_at,
        delivered_at
    from {{ ref('stg_vinted_sales') }}
    where shipping_id is not null
),

ebay_shipping as (
    select
        shipping_id,
        sale_id,
        tracking_code,
        null::varchar as carrier,
        -- Risolve nomi completi (es. "Italia") in codici ISO (es. "IT")
        coalesce(cc_code.country_code, cc_name.country_code, es.destination) as country_code,
        shipping_price as price,
        null::timestamp as shipped_at,
        delivered_at
    from {{ ref('stg_ebay_shipping') }} es
    left join {{ ref('country_codes') }} cc_code
        on upper(es.destination) = upper(cc_code.country_code)
    left join {{ ref('country_codes') }} cc_name
        on upper(es.destination) = upper(cc_name.country_name)
    where shipping_id is not null
),

all_shipping as (
    select * from vinted_shipping
    union all
    select * from ebay_shipping
)

select
    s.shipping_id,
    s.sale_id,
    s.tracking_code,
    s.carrier,
    s.country_code as dest_country_code,
    s.price,
    s.shipped_at::timestamp as shipped_at,
    s.delivered_at::timestamp as delivered_at,
    current_timestamp::timestamp as created_at
from all_shipping s
{% if is_incremental() %}
    where shipping_id not in (select shipping_id from {{ this }})
{% endif %}
