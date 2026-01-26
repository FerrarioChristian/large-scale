{{ config(materialized='view') }}

with source as (
    select * from read_csv_auto('../sources/vinted/sales.csv')
),

renamed as (
    select
        -- IDs
        vt_id::bigint as vinted_transaction_id,
        transaction_id::bigint as transaction_id,
        conversation_id::bigint as conversation_id,
        shipment_id::bigint as shipment_id,
        buyer_id::bigint as buyer_vinted_id,
        seller_id::bigint as seller_vinted_id,

        -- Sale info
        sale_id::int as sale_id,
        sale_date::timestamp as sale_date,
        sale_price::decimal(10,2) as sale_price,
        fees::decimal(10,2) as fees,
        sponsorship_cost::decimal(10,2) as sponsorship_cost,
        packaging_cost::decimal(10,2) as packaging_cost,

        -- Customer info
        customer_id::int as customer_id,
        customer_username as customer_username,
        customer_email as customer_email,

        -- Account info
        vinted_account_id::bigint as vinted_account_id,
        vinted_account_email as vinted_account_email,

        -- Shipping info
        shipping_id::int as shipping_id,
        shipping_destination as shipping_country_code,
        shipping_price::decimal(10,2) as shipping_price,
        tracking_id as tracking_code,
        delivered_at::timestamp as delivered_at,

        -- Platform
        platform_name as platform_name,

        -- Items (JSON array)
        vinted_items_json as vinted_items_json,
        sale_items as sale_items_json,

        -- Metadata
        created_at::timestamp as created_at,
        updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
