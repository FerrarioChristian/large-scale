{{ config(materialized='table') }}

-- Use seed data for platforms
select
    platform_id,
    platform_name,
    platform_type,
    commission_rate::decimal(5,4) as commission_rate,
    current_timestamp as created_at
from {{ ref('platforms') }}
