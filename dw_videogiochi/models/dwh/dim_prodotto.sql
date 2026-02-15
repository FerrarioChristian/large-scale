{{ config(
    materialized='incremental',
    unique_key='product_id'
) }}

with max_sk as (
    {% if is_incremental() %}
        select coalesce(max(product_sk), 0) as max_val from {{ this }}
    {% else %}
        select 0 as max_val
    {% endif %}
),

products as (
    select
        p.product_id,
        p.product_name,
        p.category_id,
        c.category_name,
        p.sku,
        p.cex_box_id
    from {{ ref('product') }} p
    left join {{ ref('category') }} c on p.category_id = c.category_id
),

-- Get latest CEX prices
latest_cex_prices as (
    select
        product_id,
        cash_price as cex_cash_price,
        exchange_price as cex_exchange_price,
        sell_price as cex_sell_price,
        recorded_at as cex_last_recorded_at,
        price_last_changed as cex_price_last_changed,
        row_number() over (partition by product_id order by recorded_at desc) as rn
    from {{ ref('cex_price') }}
),

products_with_prices as (
    select
        p.*,
        cp.cex_cash_price,
        cp.cex_exchange_price,
        cp.cex_sell_price,
        cp.cex_last_recorded_at,
        cp.cex_price_last_changed
    from products p
    left join latest_cex_prices cp on p.product_id = cp.product_id and cp.rn = 1
)

select
    row_number() over (order by product_id) + (select max_val from max_sk) as product_sk,
    product_id,
    product_name,
    category_id,
    category_name,
    sku,
    cex_box_id,
    null::decimal(10,2) as shop_price,
    cex_cash_price,
    cex_exchange_price,
    cex_sell_price,
    cex_last_recorded_at,
    cex_price_last_changed,
    -- SCD Type 2 fields
    current_date as effective_date,
    date '9999-12-31' as expiration_date,
    true as is_current
from products_with_prices
{% if is_incremental() %}
  where product_id not in (select product_id from {{ this }})
{% endif %}
