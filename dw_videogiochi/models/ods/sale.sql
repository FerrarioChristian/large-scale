{{ config(materialized='table') }}

with sales as (
    select
        sale_id,
        customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        'Vinted' as platform_name
    from {{ ref('stg_vinted_sales') }}
    where sale_id is not null
)

select
    s.sale_id,
    pl.platform_id,
    s.customer_id,
    s.sale_date,
    s.total_amount,
    s.fees,
    s.packaging_cost,
    s.sponsorship_cost,
    current_timestamp as created_at
from sales s
left join {{ ref('platform') }} pl on s.platform_name = pl.platform_name
