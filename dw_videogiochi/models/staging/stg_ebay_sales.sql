{{ config(materialized='view') }}

with source as (
    select * from {{ source('raw', 'ebay_sales') }}
),

renamed as (
    select
        sale_id::int as sale_id,
        sale_date::timestamp as sale_date,
        sale_price::decimal(10,2) as sale_price,
        coalesce(fees, 0)::decimal(10,2) as fees,
        coalesce(sponsorship_cost, 0)::decimal(10,2) as sponsorship_cost,
        coalesce(packaging_cost, 0)::decimal(10,2) as packaging_cost,
        customer_id::int as customer_id,
        customer_username as customer_username,
        customer_email as customer_email,
        platform_id::int as platform_id,
        platform_name as platform_name,
        notes as notes,
        created_at::timestamp as created_at,
        updated_at::timestamp as updated_at,
        current_timestamp as loaded_at
    from source
)

select * from renamed
