{{ config(materialized='table') }}

with vinted_shipping as (
    select
        shipping_id,
        sale_id,
        tracking_code,
        null as carrier,
        shipping_country_code as destination,
        shipping_price as price,
        null as shipped_at,
        delivered_at
    from {{ ref('stg_vinted_sales') }}
    where shipping_id is not null
),

ebay_shipping as (
    select
        shipping_id,
        sale_id,
        tracking_code,
        null as carrier,
        destination,
        shipping_price as price,
        null as shipped_at,
        delivered_at
    from {{ ref('stg_ebay_shipping') }}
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
    g.geo_id as dest_geo_id,
    s.price,
    s.shipped_at,
    s.delivered_at,
    current_timestamp as created_at
from all_shipping s
left join {{ ref('geography') }} g on s.destination = g.country_code
