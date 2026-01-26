{{ config(materialized='table') }}

select
    row_number() over (order by geo_id) as geography_sk,
    geo_id,
    country_code,
    country_name,
    city,
    postal_code,
    shipping_zone
from {{ ref('geography') }}
