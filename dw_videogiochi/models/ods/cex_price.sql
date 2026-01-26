{{ config(materialized='table') }}

with prices as (
    select
        price_history_id as price_id,
        cex_product_id,
        box_id,
        cash_price,
        exchange_price,
        sell_price,
        recorded_at::date as recorded_at
    from {{ ref('stg_cex_prices') }}
),

-- Join with products to get our internal product_id
prices_with_product as (
    select
        p.price_id,
        prod.product_id,
        p.cash_price,
        p.exchange_price,
        p.sell_price,
        p.recorded_at
    from prices p
    left join {{ ref('product') }} prod on p.box_id = prod.cex_box_id
)

select
    price_id,
    product_id,
    cash_price,
    exchange_price,
    sell_price,
    recorded_at,
    current_timestamp as created_at
from prices_with_product
where product_id is not null
