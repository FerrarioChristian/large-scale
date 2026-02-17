{{ config(materialized='view') }}

-- Legge i dati Vinted dal JSON (formato API Vinted)
-- Il JSON è un array di oggetti { transaction: { ... } }

with source as (
    select * from {{ source('raw', 'vinted_sales') }}
),

renamed as (
    select
        -- IDs
        transaction.id::bigint as transaction_id,
        transaction.user_msg_thread_id::bigint as conversation_id,
        transaction.shipment.id::bigint as shipment_id,
        transaction.buyer_id::bigint as buyer_vinted_id,
        transaction.seller_id::bigint as seller_vinted_id,

        -- Sale info
        -- Usiamo transaction_id come sale_id per Vinted (non esiste sale_id interno)
        transaction.id::bigint as sale_id,
        transaction.debit_processed_at::timestamp as sale_date,
        transaction.offer.price.amount::decimal(10,2) as sale_price,
        transaction.service_fee.amount::decimal(10,2) as fees,
        0.00::decimal(10,2) as sponsorship_cost,
        0.00::decimal(10,2) as packaging_cost,

        -- Customer info
        -- Usiamo il buyer_id di Vinted come customer_id per poter aggregare le vendite per cliente
        transaction.buyer.id::bigint as customer_id,
        transaction.buyer.login as customer_username,
        transaction.buyer.country_code as customer_country_code,

        -- Seller info
        transaction.seller.id::bigint as vinted_account_id,
        transaction.seller.login as vinted_account_username,

        -- Shipping info
        transaction.shipment.id::bigint as shipping_id,
        transaction.buyer.country_code as shipping_country_code,
        0.00::decimal(10,2) as shipping_price,
        null::varchar as tracking_code,
        case
            when transaction.shipment.status = 3 then transaction.shipment.status_updated_at::timestamp
            else null
        end as delivered_at,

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
