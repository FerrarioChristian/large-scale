{{ config(
    materialized='incremental',
    unique_key='category_id'
) }}

-- Read categories from PostgreSQL operational database
select
    category_id,
    category_name,
    created_at
from {{ ref('stg_categories') }}
{% if is_incremental() %}
  where created_at > (select max(created_at) from {{ this }})
{% endif %}
