{{ config(
    materialized='incremental',
    unique_key='customer_id'
) }}

-- Read customers from PostgreSQL operational database
select
    customer_id,
    username,
    email,
    phone,
    null::varchar as source_platform,  -- Can be derived from first transaction if needed
    created_at
from {{ ref('stg_customers') }}
{% if is_incremental() %}
  where created_at > (select max(created_at) from {{ this }})
{% endif %}
