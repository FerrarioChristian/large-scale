{{ config(
    materialized='incremental',
    unique_key='customer_id'
) }}

-- Customer estratti dalle transazioni di vendita (stessa logica dell'applicativo)
with vinted_customers as (
    select distinct on (customer_id)
        customer_id as source_customer_id,
        customer_username as username,
        null::varchar as email,
        null::varchar as phone,
        platform_name,
        sale_date as created_at
    from {{ ref('stg_vinted_sales') }}
    where customer_id is not null
    order by customer_id, sale_date asc
),

ebay_customers as (
    select distinct on (customer_id)
        customer_id::bigint as source_customer_id,
        customer_username as username,
        customer_email as email,
        null::varchar as phone,
        platform_name,
        created_at
    from {{ ref('stg_ebay_sales') }}
    where customer_id is not null
    order by customer_id, created_at asc
),

all_customers as (
    select * from vinted_customers
    union all
    select * from ebay_customers
)

select
    {{ generate_surrogate_key(['platform_name', 'source_customer_id']) }} as customer_id,
    source_customer_id,
    username,
    email,
    phone,
    platform_name as source_platform,
    created_at
from all_customers
{% if is_incremental() %}
  where {{ generate_surrogate_key(['platform_name', 'source_customer_id']) }} not in (select customer_id from {{ this }})
{% endif %}
