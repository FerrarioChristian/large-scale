-- Query PostgreSQL per estrarre gli acquisti Manual/Direct
-- Questa query estrae tutti gli ordini di acquisto da piattaforme di tipo DIRECT
-- Output: CSV pronto per l'integrazione nel Data Warehouse

SELECT
    pur.id as purchase_id,
    pur."orderNumber" as order_number,
    pur."purchaseDate" as purchase_date,
    pur."totalPrice" as total_price,
    pur."trackingCode" as tracking_code,
    pur."expectedArrival" as expected_arrival,
    pur."actualArrival" as actual_arrival,
    pur.status as purchase_status,
    pur.problematic,
    pur.notes,
    pur."platformId" as platform_id,
    pl.name as platform_name,
    pur."createdAt" as created_at,
    pur."updatedAt" as updated_at
FROM "Purchase" pur
JOIN "Platform" pl ON pur."platformId" = pl.id
WHERE pl.type = 'DIRECT'
ORDER BY pur."purchaseDate" DESC;
