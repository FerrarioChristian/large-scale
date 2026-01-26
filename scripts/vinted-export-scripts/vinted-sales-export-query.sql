-- Query PostgreSQL per estrarre i dati delle vendite Vinted
-- Questa query estrae tutte le informazioni necessarie per il formato JSON richiesto
-- Output: CSV che verrà poi trasformato in JSON dallo script Node.js

WITH vinted_sales AS (
  SELECT
    vt.id as vt_id,
    vt."transactionId"::text as transaction_id,
    vt."conversationId"::text as conversation_id,
    vt."vintedShipmentId"::text as shipment_id,
    vt."vintedCustomerId"::text as buyer_id,
    vt."vintedAccountId" as seller_id,
    vt."vintedItems" as vinted_items_json,
    vt."createdAt" as created_at,
    vt."updatedAt" as updated_at,

    -- Sale data
    s.id as sale_id,
    s."saleDate" as sale_date,
    s."salePrice"::numeric as sale_price,
    s.fees::numeric as fees,
    s."sponsorshipCost"::numeric as sponsorship_cost,
    s."packagingCost"::numeric as packaging_cost,

    -- Customer data
    c.id as customer_id,
    c.username as customer_username,
    c.email as customer_email,

    -- VintedAccount data
    va.id as vinted_account_id,
    va.email as vinted_account_email,

    -- Shipping data
    sh.id as shipping_id,
    sh.destination as shipping_destination,
    sh.price::numeric as shipping_price,
    sh."trackingId" as tracking_id,
    sh."deliveredAt" as delivered_at,

    -- Platform
    p.name as platform_name

  FROM "VintedTransaction" vt
  LEFT JOIN "Sale" s ON vt."saleId" = s.id
  LEFT JOIN "Customer" c ON s."customerId" = c.id
  LEFT JOIN "VintedAccount" va ON vt."vintedAccountId" = va.id
  LEFT JOIN "Shipping" sh ON s.id = sh."saleId"
  LEFT JOIN "Platform" p ON s."platformId" = p.id
  WHERE vt."saleId" IS NOT NULL  -- Solo transazioni con vendite associate
  ORDER BY vt."createdAt" DESC
),

-- Aggregazione dei prodotti venduti per ogni sale
sale_items AS (
  SELECT
    sh."saleId" as sale_id,
    json_agg(
      json_build_object(
        'product_item_id', pi.id,
        'product_model_id', pm.id,
        'product_name', pm.name,
        'cex_box_id', pm."cexBoxId",
        'category_name', cat.name,
        'sale_price', sh."salePrice"::numeric,
        'unit_price', pi."unitPrice"::numeric,
        'sold_at', sh."soldAt"
      ) ORDER BY sh.id
    ) as items_data
  FROM "SaleHistory" sh
  LEFT JOIN "ProductItem" pi ON sh."productItemId" = pi.id
  LEFT JOIN "ProductModel" pm ON pi."productModelId" = pm.id
  LEFT JOIN "Category" cat ON pm."categoryId" = cat.id
  GROUP BY sh."saleId"
)

-- Query finale che combina tutto
SELECT
  vs.*,
  COALESCE(si.items_data::text, '[]') as sale_items
FROM vinted_sales vs
LEFT JOIN sale_items si ON vs.sale_id = si.sale_id;

-- Per eseguire questa query e salvare in CSV:
-- psql -h localhost -U your_user -d your_database -f vinted-sales-export-query.sql -o vinted-sales.csv --csv
-- oppure:
-- COPY (query qui sopra) TO '/path/to/vinted-sales.csv' WITH CSV HEADER;
