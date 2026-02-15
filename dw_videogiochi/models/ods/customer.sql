{{ config(
    materialized='incremental',
    unique_key='customer_id'
) }}

-- Customer estratti dalle transazioni di vendita (stessa logica dell'applicativo)
with vinted_customers as (
    select distinct on (customer_id)
        customer_id,
        customer_username as username,
        null::varchar as email,
        null::varchar as phone,
        'Vinted'::varchar as source_platform,
        sale_date as created_at
    from {{ ref('stg_vinted_sales') }}
    where customer_id is not null
    order by customer_id, sale_date asc
),

ebay_customers as (
    select distinct on (customer_id)
        customer_id::bigint as customer_id,
        customer_username as username,
        customer_email as email,
        null::varchar as phone,
        'eBay'::varchar as source_platform,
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
    customer_id,
    username,
    email,
    phone,
    source_platform,
    created_at
from all_customers
{% if is_incremental() %}
  where customer_id not in (select customer_id from {{ this }})
{% endif %}
