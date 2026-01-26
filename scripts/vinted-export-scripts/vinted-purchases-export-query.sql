-- Query PostgreSQL per estrarre i dati degli acquisti Vinted
-- Questa query estrae tutte le informazioni necessarie per il formato JSON richiesto
-- Output: CSV che verrà poi trasformato in JSON dallo script Node.js

WITH vinted_purchases AS (
  SELECT
    vt.id as vt_id,
    vt."transactionId"::text as transaction_id,
    vt."conversationId"::text as conversation_id,
    vt."vintedShipmentId"::text as shipment_id,
    vt."vintedCustomerId"::text as seller_id, -- In questo caso è il venditore da cui acquistiamo
    vt."vintedAccountId" as buyer_id, -- Il nostro account Vinted
    vt."vintedItems" as vinted_items_json,
    vt."createdAt" as created_at,
    vt."updatedAt" as updated_at,

    -- Purchase data
    p.id as purchase_id,
    p."orderNumber" as order_number,
    p."purchaseDate" as purchase_date,
    p."totalPrice"::numeric as total_price,
    p."trackingCode" as tracking_code,
    p."expectedArrival" as expected_arrival,
    p."actualArrival" as actual_arrival,
    p.status as purchase_status,
    p.notes as purchase_notes,

    -- VintedAccount data (buyer = noi)
    va.id as vinted_account_id,
    va.email as vinted_account_email,

    -- Platform
    pl.name as platform_name

  FROM "VintedTransaction" vt
  LEFT JOIN "Purchase" p ON vt."purchaseId" = p.id
  LEFT JOIN "VintedAccount" va ON vt."vintedAccountId" = va.id
  LEFT JOIN "Platform" pl ON p."platformId" = pl.id
  WHERE vt."purchaseId" IS NOT NULL  -- Solo transazioni con acquisti associati
  ORDER BY vt."createdAt" DESC
),

-- Aggregazione dei prodotti acquistati per ogni purchase
purchase_items AS (
  SELECT
    pi."purchaseId" as purchase_id,
    json_agg(
      json_build_object(
        'product_item_id', pi.id,
        'product_model_id', pm.id,
        'product_name', pm.name,
        'cex_box_id', pm."cexBoxId",
        'category_name', cat.name,
        'unit_price', pi."unitPrice"::numeric,
        'status', pi.status,
        'created_at', pi."createdAt"
      ) ORDER BY pi.id
    ) as items_data
  FROM "ProductItem" pi
  LEFT JOIN "ProductModel" pm ON pi."productModelId" = pm.id
  LEFT JOIN "Category" cat ON pm."categoryId" = cat.id
  WHERE pi."purchaseId" IS NOT NULL
  GROUP BY pi."purchaseId"
)

-- Query finale che combina tutto
SELECT
  vp.*,
  COALESCE(pil.items_data::text, '[]') as purchase_items
FROM vinted_purchases vp
LEFT JOIN purchase_items pil ON vp.purchase_id = pil.purchase_id;

-- Per eseguire questa query e salvare in CSV:
-- psql -h localhost -U your_user -d your_database -f vinted-purchases-export-query.sql -o vinted-purchases.csv --csv
-- oppure:
-- COPY (query qui sopra) TO '/path/to/vinted-purchases.csv' WITH CSV HEADER;
