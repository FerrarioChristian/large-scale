{{ config(materialized='view') }}

-- Legge gli acquisti Vinted dal JSON (formato API Vinted)
-- Il JSON è un array di oggetti { transaction: { ... } } con user_side = 'buyer'

with source as (
    select * from {{ source('raw', 'vinted_purchases') }}
),

renamed as (
    select
        -- IDs
        transaction.id::bigint as transaction_id,
        transaction.user_msg_thread_id::bigint as conversation_id,
        transaction.shipment.id::bigint as shipment_id,
        transaction.seller_id::bigint as seller_vinted_id,
        transaction.buyer_id::bigint as buyer_vinted_id,

        -- Purchase info
        -- Usiamo transaction_id come purchase_id per Vinted
        transaction.id::bigint as purchase_id,
        transaction.id::varchar as order_number,
        transaction.debit_processed_at::timestamp as purchase_date,
        transaction.offer.price.amount::decimal(10,2) as total_price,

        -- Shipping info
        null::varchar as tracking_code,
        null::date as expected_arrival,
        case
            when transaction.shipment.status = 3 then transaction.shipment.status_updated_at::date
            else null
        end as actual_arrival,

        -- Status
        case
            when transaction.shipment.status = 3 then 'ARRIVED'
            when transaction.shipment.status = 2 then 'INCOMING'
            else 'TO_BE_REGISTERED'
        end as purchase_status,
        null::text as purchase_notes,

        -- Account info
        transaction.buyer.id::bigint as vinted_account_id,
        transaction.buyer.login as vinted_account_username,

        -- Platform
        'Vinted' as platform_name,

        -- Order items (array di struct)
        transaction.order.items as order_items,

        -- Metadata
        transaction.status_updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
