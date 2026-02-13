{{ config(materialized='table') }}

select
    row_number() over (order by platform_id) as platform_sk,
    platform_id,
    platform_name,
    platform_type::varchar as platform_type,
    commission_rate
from {{ ref('platform') }}
