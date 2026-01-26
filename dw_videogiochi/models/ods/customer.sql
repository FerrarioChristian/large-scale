{{ config(materialized='table') }}

with customers_from_sales as (
    select distinct
        customer_id,
        customer_username as username,
        customer_email as email,
        'Vinted' as source_platform
    from {{ ref('stg_vinted_sales') }}
    where customer_id is not null
)

select
    customer_id,
    username,
    email,
    null as phone,
    source_platform,
    current_timestamp as created_at
from customers_from_sales
