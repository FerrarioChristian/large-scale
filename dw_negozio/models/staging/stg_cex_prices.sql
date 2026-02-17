{{ config(materialized='view') }}

with source as (
    select * from read_csv_auto('../sources/cex/price_history.csv')
),

renamed as (
    select
        -- IDs
        history_id::int as price_history_id,
        product_id::int as cex_product_id,
        box_id as box_id,

        -- Product info
        box_name as product_name,
        category_name as category_name,

        -- Prices
        cash_price::decimal(10,2) as cash_price,
        exchange_price::decimal(10,2) as exchange_price,
        sell_price::decimal(10,2) as sell_price,

        -- Dates
        recorded_at::timestamp as recorded_at,
        price_last_changed::timestamp as price_last_changed,

        -- Metadata
        current_timestamp as loaded_at
    from source
)

select * from renamed
