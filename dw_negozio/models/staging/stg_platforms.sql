{{ config(materialized='view') }}

-- Read from PostgreSQL operational database via attached database
select
    id::int as platform_id,
    name as platform_name,
    type as platform_type,
    "createdAt"::timestamp as created_at
from postgres_db.public."Platform"
