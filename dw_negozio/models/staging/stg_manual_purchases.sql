{{ config(materialized='view') }}

with source as (
    select * from {{ source('raw', 'manual_purchases') }}
),

renamed as (
    select
        purchase_id::int as purchase_id,
        order_number as order_number,
        purchase_date::timestamp as purchase_date,
        total_price::decimal(10,2) as total_price,
        tracking_code as tracking_code,
        expected_arrival::date as expected_arrival,
        actual_arrival::date as actual_arrival,
        purchase_status as purchase_status,
        problematic::boolean as problematic,
        notes as notes,
        platform_id::int as platform_id,
        platform_name as platform_name,
        created_at::timestamp as created_at,
        updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
