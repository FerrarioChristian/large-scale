-- Query PostgreSQL per estrarre i dati dei prodotti CEX
-- Questa query estrae tutte le informazioni dei prodotti CEX
-- Output: CSV pronto per l'uso come fonte dati

SELECT
  cp.id as product_id,
  cp."boxId" as box_id,
  cp."boxName" as box_name,
  cp."categoryName" as category_name,
  cp."platformId" as platform_id,
  cp."cashPriceCalculated"::numeric as cash_price,
  cp."exchangePriceCalculated"::numeric as exchange_price,
  cp."sellPrice"::numeric as sell_price,
  cp."imageUrl" as image_url,
  cp."priceLastChanged" as price_last_changed,
  cp."isActive" as is_active,
  cp."lastSyncedAt" as last_synced_at,
  cp."createdAt" as created_at,
  cp."updatedAt" as updated_at
FROM "CexProduct" cp
WHERE cp."isActive" = true  -- Solo prodotti attivi
ORDER BY cp."lastSyncedAt" DESC, cp."boxId";

-- Per eseguire questa query e salvare in CSV:
-- psql -h localhost -U your_user -d your_database -f cex-products-export-query.sql -o cex-products.csv --csv
-- oppure:
-- COPY (query qui sopra) TO '/path/to/cex-products.csv' WITH CSV HEADER;
