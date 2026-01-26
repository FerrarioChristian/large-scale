{{ config(materialized='view') }}

with purchases as (
    select * from {{ ref('stg_vinted_purchases') }}
    where purchase_items_json is not null
      and purchase_items_json != '[]'
),

items_exploded as (
    select
        p.purchase_id,
        p.order_number,
        p.purchase_date,
        p.total_price,
        p.purchase_status,
        p.tracking_code,
        p.expected_arrival,
        p.actual_arrival,
        unnest(from_json(p.purchase_items_json, '["JSON"]')) as item_json
    from purchases p
),

items_parsed as (
    select
        purchase_id,
        order_number,
        purchase_date,
        total_price,
        purchase_status,
        tracking_code,
        expected_arrival,
        actual_arrival,
        json_extract_string(item_json, '$.product_item_id')::int as product_item_id,
        json_extract_string(item_json, '$.product_model_id')::int as product_model_id,
        json_extract_string(item_json, '$.product_name') as product_name,
        json_extract_string(item_json, '$.cex_box_id') as cex_box_id,
        json_extract_string(item_json, '$.category_name') as category_name,
        json_extract_string(item_json, '$.unit_price')::decimal(10,2) as unit_price,
        json_extract_string(item_json, '$.status') as item_status,
        json_extract_string(item_json, '$.created_at')::timestamp as item_created_at
    from items_exploded
)

select * from items_parsed
