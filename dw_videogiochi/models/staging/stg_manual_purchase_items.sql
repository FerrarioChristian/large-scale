{{ config(materialized='view') }}

with source as (
    select * from {{ source('raw', 'manual_purchase_items') }}
),

renamed as (
    select
        product_item_id::int as product_item_id,
        purchase_id::int as purchase_id,
        product_model_id::int as product_model_id,
        product_name as product_name,
        cex_box_id as cex_box_id,
        category_name as category_name,
        unit_price::decimal(10,2) as unit_price,
        item_status as item_status,
        created_at::timestamp as created_at,
        updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
