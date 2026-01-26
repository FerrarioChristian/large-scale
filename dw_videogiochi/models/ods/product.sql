{{ config(materialized='table') }}

-- Read products from PostgreSQL operational database
select
    pm.product_model_id as product_id,
    pm.product_name,
    pm.category_id,
    pm.cex_box_id as sku,
    pm.cex_box_id,
    pm.created_at,
    pm.updated_at
from {{ ref('stg_product_models') }} pm
