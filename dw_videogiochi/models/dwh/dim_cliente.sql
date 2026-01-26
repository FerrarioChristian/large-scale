{{ config(materialized='table') }}

with customers as (
    select
        customer_id,
        username,
        email,
        phone,
        source_platform
    from {{ ref('customer') }}
),

-- Calculate customer metrics
customer_metrics as (
    select
        s.customer_id,
        min(s.sale_date)::date as first_purchase_date,
        sum(s.total_amount) as lifetime_value,
        count(distinct s.sale_id) as total_orders
    from {{ ref('sale') }} s
    group by s.customer_id
),

customers_enriched as (
    select
        c.*,
        cm.first_purchase_date,
        coalesce(cm.lifetime_value, 0) as lifetime_value,
        coalesce(cm.total_orders, 0) as total_orders,
        case
            when cm.total_orders is null or cm.total_orders = 0 then 'PROSPECT'
            when cm.total_orders = 1 then 'NEW'
            when cm.total_orders >= 10 or cm.lifetime_value >= 500 then 'VIP'
            else 'RETURNING'
        end as customer_segment
    from customers c
    left join customer_metrics cm on c.customer_id = cm.customer_id
)

select
    row_number() over (order by customer_id) as customer_sk,
    customer_id,
    username,
    email,
    customer_segment,
    first_purchase_date,
    lifetime_value,
    total_orders,
    -- SCD Type 2 fields
    current_date as effective_date,
    date '9999-12-31' as expiration_date,
    true as is_current
from customers_enriched
