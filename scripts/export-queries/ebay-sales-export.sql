-- Query PostgreSQL per estrarre le vendite eBay
-- Questa query estrae tutte le vendite dalla piattaforma eBay
-- Output: CSV pronto per l'integrazione nel Data Warehouse

SELECT
    s.id as sale_id,
    s."saleDate" as sale_date,
    s."salePrice" as sale_price,
    s.fees,
    s."sponsorshipCost" as sponsorship_cost,
    s."packagingCost" as packaging_cost,
    s."customerId" as customer_id,
    c.username as customer_username,
    c.email as customer_email,
    s."platformId" as platform_id,
    p.name as platform_name,
    s.notes,
    s."createdAt" as created_at,
    s."updatedAt" as updated_at
FROM "Sale" s
LEFT JOIN "Customer" c ON s."customerId" = c.id
JOIN "Platform" p ON s."platformId" = p.id
WHERE p.name = 'Ebay'
ORDER BY s."saleDate" DESC;
