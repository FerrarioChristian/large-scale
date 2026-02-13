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
        shipping_country_code as destination,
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
        destination,
        shipping_price as price,
        null::timestamp as shipped_at,
        delivered_at
    from {{ ref('stg_ebay_shipping') }}
    where shipping_id is not null
),

all_shipping as (
    select * from vinted_shipping
    union all
    select * from ebay_shipping
),

unique_geography as (
    select geo_id, country_code
    from {{ ref('geography') }}
    qualify row_number() over (partition by country_code order by created_at desc) = 1
)

select
    s.shipping_id,
    s.sale_id,
    s.tracking_code,
    s.carrier,
    g.geo_id as dest_geo_id,
    s.price,
    s.shipped_at::timestamp as shipped_at,
    s.delivered_at::timestamp as delivered_at,
    current_timestamp::timestamp as created_at
from all_shipping s
left join unique_geography g on s.destination = g.country_code
{% if is_incremental() %}
    where shipping_id not in (select shipping_id from {{ this }})
{% endif %}
