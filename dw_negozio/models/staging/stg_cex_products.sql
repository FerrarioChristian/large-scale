{{ config(materialized='view') }}

with source as (
    select * from read_csv_auto('../sources/cex/products.csv')
),

renamed as (
    select
        -- IDs
        product_id::int as cex_product_id,
        box_id as box_id,

        -- Product info
        box_name as product_name,
        category_name as category_name,
        platform_id::int as platform_id,

        -- Prices
        cash_price::decimal(10,2) as cash_price,
        exchange_price::decimal(10,2) as exchange_price,
        sell_price::decimal(10,2) as sell_price,

        -- Additional info
        image_url as image_url,
        price_last_changed::timestamp as price_last_changed,
        is_active::boolean as is_active,

        -- Metadata
        last_synced_at::timestamp as last_synced_at,
        created_at::timestamp as created_at,
        updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
