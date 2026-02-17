{{ config(materialized='view') }}

with source as (
    select * from {{ source('raw', 'ebay_sale_items') }}
),

renamed as (
    select
        sale_item_id::int as sale_item_id,
        sale_id::int as sale_id,
        product_item_id::int as product_item_id,
        sale_price::decimal(10,2) as sale_price,
        sold_at::timestamp as sold_at,
        product_model_id::int as product_model_id,
        product_name as product_name,
        cex_box_id as cex_box_id,
        category_name as category_name,
        coalesce(unit_cost, 0)::decimal(10,2) as unit_cost,
        item_status as item_status,
        purchase_id::int as purchase_id,
        current_timestamp as loaded_at
    from source
)

select * from renamed
