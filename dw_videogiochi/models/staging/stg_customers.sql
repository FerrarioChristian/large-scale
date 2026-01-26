{{ config(materialized='view') }}

-- Read from PostgreSQL operational database via attached database
select
    id::int as customer_id,
    username as username,
    email as email,
    phone as phone,
    "createdAt"::timestamp as created_at
from postgres_db.public."Customer"
