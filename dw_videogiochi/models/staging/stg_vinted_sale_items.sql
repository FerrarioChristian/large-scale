{{ config(materialized='view') }}

with sales as (
    select * from {{ ref('stg_vinted_sales') }}
    where sale_items_json is not null
      and sale_items_json != '[]'
),

items_exploded as (
    select
        s.sale_id,
        s.sale_date,
        s.customer_id,
        s.shipping_country_code,
        s.fees,
        s.sponsorship_cost,
        s.packaging_cost,
        s.shipping_price,
        unnest(from_json(s.sale_items_json, '["JSON"]')) as item_json
    from sales s
),

items_parsed as (
    select
        sale_id,
        sale_date,
        customer_id,
        shipping_country_code,
        fees,
        sponsorship_cost,
        packaging_cost,
        shipping_price,
        json_extract_string(item_json, '$.product_item_id')::int as product_item_id,
        json_extract_string(item_json, '$.product_model_id')::int as product_model_id,
        json_extract_string(item_json, '$.product_name') as product_name,
        json_extract_string(item_json, '$.cex_box_id') as cex_box_id,
        json_extract_string(item_json, '$.category_name') as category_name,
        json_extract_string(item_json, '$.sale_price')::decimal(10,2) as sale_price,
        json_extract_string(item_json, '$.unit_price')::decimal(10,2) as unit_cost,
        json_extract_string(item_json, '$.sold_at')::timestamp as sold_at
    from items_exploded
)

select * from items_parsed
