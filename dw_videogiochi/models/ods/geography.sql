{{ config(materialized='table') }}

with geographies_from_sales as (
    select distinct
        shipping_country_code as country_code,
        null as city,
        null as postal_code
    from {{ ref('stg_vinted_sales') }}
    where shipping_country_code is not null
),

all_geographies as (
    select distinct
        country_code,
        city,
        postal_code
    from geographies_from_sales
    where country_code is not null
)

select
    row_number() over (order by country_code, city) as geo_id,
    g.country_code,
    coalesce(cc.country_name, g.country_code) as country_name,
    g.city,
    g.postal_code,
    coalesce(cc.shipping_zone, {{ get_shipping_zone('g.country_code') }}) as shipping_zone,
    current_timestamp as created_at
from all_geographies g
left join {{ ref('country_codes') }} cc on g.country_code = cc.country_code
