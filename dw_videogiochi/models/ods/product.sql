{{ config(
    materialized='incremental',
    unique_key='product_id'
) }}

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

{% if is_incremental() %}
where pm.updated_at > (select coalesce(max(updated_at), '0001-01-01 00:00:00') from {{ this }})
{% endif %}
