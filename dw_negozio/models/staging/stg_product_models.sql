{{ config(materialized='view') }}

-- Read from PostgreSQL operational database via attached database
select
    id::int as product_model_id,
    name as product_name,
    "categoryId"::int as category_id,
    "cexBoxId" as cex_box_id,
    "createdAt"::timestamp as created_at,
    "updatedAt"::timestamp as updated_at
from postgres_db.public."ProductModel"
