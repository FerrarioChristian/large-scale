{{ config(materialized='view') }}

with source as (
    select * from {{ source('raw', 'ebay_shipping') }}
),

renamed as (
    select
        shipping_id::int as shipping_id,
        sale_id::int as sale_id,
        destination as destination,
        coalesce(shipping_price::decimal(10,2), 0::decimal(10,2)) as shipping_price,
        coalesce(insurance::decimal(10,2), 0::decimal(10,2)) as insurance,
        tracking_code as tracking_code,
        delivered_at::timestamp as delivered_at,
        created_at::timestamp as created_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
