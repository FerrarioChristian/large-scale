-- Query PostgreSQL per estrarre gli item acquistati Manual/Direct
-- Questa query estrae i dettagli di ogni item acquistato su piattaforme DIRECT
-- Output: CSV pronto per l'integrazione nel Data Warehouse

SELECT
    pi.id as product_item_id,
    pi."purchaseId" as purchase_id,
    pi."productModelId" as product_model_id,
    pm.name as product_name,
    pm."cexBoxId" as cex_box_id,
    c.name as category_name,
    pi."unitPrice" as unit_price,
    pi.status as item_status,
    pi."createdAt" as created_at,
    pi."updatedAt" as updated_at
FROM "ProductItem" pi
JOIN "ProductModel" pm ON pi."productModelId" = pm.id
LEFT JOIN "Category" c ON pm."categoryId" = c.id
JOIN "Purchase" pur ON pi."purchaseId" = pur.id
JOIN "Platform" pl ON pur."platformId" = pl.id
WHERE pl.type = 'DIRECT'
ORDER BY pi."createdAt" DESC;
