{{ config(materialized='table') }}

with categories_from_cex as (
    select distinct category_name
    from {{ ref('stg_cex_products') }}
    where category_name is not null
),

categories_from_sales as (
    select distinct category_name
    from {{ ref('stg_vinted_sale_items') }}
    where category_name is not null
),

categories_from_purchases as (
    select distinct category_name
    from {{ ref('stg_vinted_purchase_items') }}
    where category_name is not null
),

all_categories as (
    select category_name from categories_from_cex
    union
    select category_name from categories_from_sales
    union
    select category_name from categories_from_purchases
)

select
    row_number() over (order by category_name) as category_id,
    category_name,
    current_timestamp as created_at
from all_categories
where category_name is not null
