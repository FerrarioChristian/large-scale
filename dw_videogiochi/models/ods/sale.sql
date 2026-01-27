{{ config(materialized='table') }}

with vinted_sales as (
    select
        sale_id,
        customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name
    from {{ ref('stg_vinted_sales') }}
    where sale_id is not null
),

ebay_sales as (
    select
        sale_id,
        customer_id,
        sale_date,
        sale_price as total_amount,
        fees,
        packaging_cost,
        sponsorship_cost,
        platform_name
    from {{ ref('stg_ebay_sales') }}
    where sale_id is not null
),

all_sales as (
    select * from vinted_sales
    union all
    select * from ebay_sales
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
from all_sales s
left join {{ ref('platform') }} pl on s.platform_name = pl.platform_name
