{{ config(materialized='view') }}

with source as (
    select * from read_csv_auto('../sources/vinted/purchases.csv')
),

renamed as (
    select
        -- IDs
        vt_id::bigint as vinted_transaction_id,
        transaction_id::bigint as transaction_id,
        conversation_id::bigint as conversation_id,
        shipment_id::bigint as shipment_id,
        seller_id::bigint as seller_vinted_id,
        buyer_id::bigint as buyer_vinted_id,

        -- Purchase info
        purchase_id::int as purchase_id,
        order_number as order_number,
        purchase_date::timestamp as purchase_date,
        total_price::decimal(10,2) as total_price,

        -- Shipping info
        tracking_code as tracking_code,
        expected_arrival::date as expected_arrival,
        actual_arrival::date as actual_arrival,

        -- Status
        purchase_status as purchase_status,
        purchase_notes as purchase_notes,

        -- Account info
        vinted_account_id::bigint as vinted_account_id,
        vinted_account_email as vinted_account_email,

        -- Platform
        platform_name as platform_name,

        -- Items (JSON arrays)
        vinted_items_json as vinted_items_json,
        purchase_items as purchase_items_json,

        -- Metadata
        created_at::timestamp as created_at,
        updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
