-- Query PostgreSQL per estrarre gli item venduti su eBay
-- Questa query estrae i dettagli di ogni item venduto (da SaleHistory)
-- Output: CSV pronto per l'integrazione nel Data Warehouse

SELECT
    sh.id as sale_item_id,
    sh."saleId" as sale_id,
    sh."productItemId" as product_item_id,
    sh."salePrice" as sale_price,
    sh."soldAt" as sold_at,
    pi."productModelId" as product_model_id,
    pm.name as product_name,
    pm."cexBoxId" as cex_box_id,
    c.name as category_name,
    pi."unitPrice" as unit_cost,
    pi.status as item_status,
    pi."purchaseId" as purchase_id
FROM "SaleHistory" sh
JOIN "ProductItem" pi ON sh."productItemId" = pi.id
JOIN "ProductModel" pm ON pi."productModelId" = pm.id
LEFT JOIN "Category" c ON pm."categoryId" = c.id
JOIN "Sale" s ON sh."saleId" = s.id
JOIN "Platform" p ON s."platformId" = p.id
WHERE p.name = 'Ebay'
ORDER BY sh."soldAt" DESC;
