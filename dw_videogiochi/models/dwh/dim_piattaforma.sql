{{ config(
    materialized='incremental',
    unique_key='platform_id'
) }}

{% if is_incremental() %}
  with max_sk as (select coalesce(max(platform_sk), 0) as max_val from {{ this }})
{% else %}
  with max_sk as (select 0 as max_val)
{% endif %}

select
    row_number() over (order by platform_id) + (select max_val from max_sk) as platform_sk,
    platform_id,
    platform_name,
    platform_type::varchar as platform_type,
    commission_rate
from {{ ref('platform') }}
{% if is_incremental() %}
  where platform_id not in (select platform_id from {{ this }})
{% endif %}
