{{ config(materialized='table') }}

with products_from_sale_items as (
    select distinct
        product_model_id,
        product_name,
        cex_box_id,
        category_name
    from {{ ref('stg_vinted_sale_items') }}
    where product_model_id is not null
),

products_from_purchase_items as (
    select distinct
        product_model_id,
        product_name,
        cex_box_id,
        category_name
    from {{ ref('stg_vinted_purchase_items') }}
    where product_model_id is not null
),

all_products as (
    select * from products_from_sale_items
    union
    select * from products_from_purchase_items
),

deduplicated as (
    select
        product_model_id,
        first_value(product_name) over (partition by product_model_id order by product_name) as product_name,
        first_value(cex_box_id) over (partition by product_model_id order by cex_box_id nulls last) as cex_box_id,
        first_value(category_name) over (partition by product_model_id order by category_name) as category_name
    from all_products
)

select distinct
    p.product_model_id as product_id,
    p.product_name,
    c.category_id,
    p.cex_box_id as sku,
    p.cex_box_id,
    current_timestamp as created_at,
    current_timestamp as updated_at
from deduplicated p
left join {{ ref('category') }} c on p.category_name = c.category_name
where p.product_model_id is not null
