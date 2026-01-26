{{ config(materialized='table') }}

with shipping_data as (
    select
        shipping_id,
        sale_id,
        tracking_code,
        null as carrier,
        shipping_country_code,
        shipping_price as price,
        null as shipped_at,
        delivered_at
    from {{ ref('stg_vinted_sales') }}
    where shipping_id is not null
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
from shipping_data s
left join {{ ref('geography') }} g on s.shipping_country_code = g.country_code
