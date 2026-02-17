{{ config(materialized='view') }}

-- Read from PostgreSQL operational database via attached database
select
    id::int as category_id,
    name as category_name,
    "createdAt"::timestamp as created_at
from postgres_db.public."Category"
