{{ config(materialized='table') }}

-- Read categories from PostgreSQL operational database
select
    category_id,
    category_name,
    created_at
from {{ ref('stg_categories') }}
