{{ config(
    materialized='incremental',
    unique_key='geo_id'
) }}

with geographies_from_vinted as (
    select distinct
        shipping_country_code as country_code,
        null::varchar as city,
        null::varchar as postal_code
    from {{ ref('stg_vinted_sales') }}
    where shipping_country_code is not null
),

geographies_from_ebay as (
    select distinct
        destination as country_code,
        null::varchar as city,
        null::varchar as postal_code
    from {{ ref('stg_ebay_shipping') }}
    where destination is not null
),

all_geographies as (
    select * from geographies_from_vinted
    union
    select * from geographies_from_ebay
),

final_geo as (
    select
    -- Generate a deterministic ID based on content to support incremental loading
    (hash(g.country_code || coalesce(g.city, '') || coalesce(g.postal_code, '')) & 2147483647)::integer as geo_id,
    g.country_code,
    coalesce(cc.country_name, g.country_code) as country_name,
    g.city::varchar as city,
    g.postal_code::varchar as postal_code,
    coalesce(cc.shipping_zone, 'EXTRA_EU') as shipping_zone,
    current_timestamp::timestamp as created_at
    from all_geographies g
    left join {{ ref('country_codes') }} cc on g.country_code = cc.country_code
    where g.country_code is not null
)

select * from final_geo
{% if is_incremental() %}
    where geo_id not in (select geo_id from {{ this }})
{% endif %}
