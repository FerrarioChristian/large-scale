{{ config(materialized='table') }}

with geography as (
    select * from {{ ref('geography') }}
),

final as (
    select
        row_number() over (order by geo_id) as geography_sk,
        geo_id,
        country_code,
        country_name,
        city,
        postal_code,
        shipping_zone
    from geography
)

select * from final
union all
select
    -1::bigint as geography_sk,
    -1::bigint as geo_id,
    'NA' as country_code,
    'Unknown' as country_name,
    'Unknown' as city,
    'Unknown' as postal_code,
    'Unknown' as shipping_zone
