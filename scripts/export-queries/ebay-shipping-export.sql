-- Query PostgreSQL per estrarre le spedizioni eBay
-- Questa query estrae tutte le informazioni di spedizione per le vendite eBay
-- Output: CSV pronto per l'integrazione nel Data Warehouse

SELECT
    sh.id as shipping_id,
    sh."saleId" as sale_id,
    sh.destination,
    sh.price as shipping_price,
    sh.insurance,
    sh."trackingId" as tracking_code,
    sh."deliveredAt" as delivered_at,
    sh."createdAt" as created_at
FROM "Shipping" sh
JOIN "Sale" s ON sh."saleId" = s.id
JOIN "Platform" p ON s."platformId" = p.id
WHERE p.name = 'Ebay'
ORDER BY sh."createdAt" DESC;
