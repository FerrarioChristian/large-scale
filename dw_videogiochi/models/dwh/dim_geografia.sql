{{ config(
    materialized='incremental',
    unique_key='geo_id'
) }}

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
),

final_union as (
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
),

max_sk as (
    {% if is_incremental() %}
        select coalesce(max(geography_sk), 0) as max_val from {{ this }} where geography_sk > 0
    {% else %}
        select 0 as max_val
    {% endif %}
)

select
    case when geography_sk = -1 then -1 else geography_sk + (select max_val from max_sk) end as geography_sk,
    geo_id,
    country_code,
    country_name,
    city,
    postal_code,
    shipping_zone
from final_union
{% if is_incremental() %}
    where geo_id not in (select geo_id from {{ this }})
{% endif %}
