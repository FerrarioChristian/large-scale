{{ config(
    materialized='incremental',
    unique_key='price_id',
    on_schema_change='append_new_columns'
) }}

with prices as (
    select
        price_history_id as price_id,
        cex_product_id,
        box_id,
        cash_price,
        exchange_price,
        sell_price,
        recorded_at,
        price_last_changed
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
        p.recorded_at,
        p.price_last_changed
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
    price_last_changed,
    current_timestamp::timestamp as created_at,
    current_timestamp::timestamp as updated_at
from prices_with_product
where product_id is not null

{% if is_incremental() %}
and recorded_at > (select coalesce(max(recorded_at), '0001-01-01') from {{ this }})
{% endif %}
