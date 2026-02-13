{{ config(materialized='table') }}

-- Read platforms from PostgreSQL operational database
select
    platform_id,
    platform_name,
    platform_type::varchar as platform_type,
    null::decimal(5,4) as commission_rate,  -- Can be added later if needed
    created_at
from {{ ref('stg_platforms') }}
