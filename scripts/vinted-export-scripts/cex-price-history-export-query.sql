-- Query PostgreSQL per estrarre lo storico dei prezzi CEX
-- Questa query estrae tutte le variazioni di prezzo nel tempo per i prodotti CEX
-- Output: CSV pronto per l'uso come fonte dati

SELECT
  cph.id as history_id,
  cph."productId" as product_id,
  cp."boxId" as box_id,
  cp."boxName" as box_name,
  cp."categoryName" as category_name,
  cph."cashPriceCalculated"::numeric as cash_price,
  cph."exchangePriceCalculated"::numeric as exchange_price,
  cph."sellPrice"::numeric as sell_price,
  cph."recordedAt" as recorded_at,
  cph."priceLastChanged" as price_last_changed
FROM "CexPriceHistory" cph
INNER JOIN "CexProduct" cp ON cph."productId" = cp.id
ORDER BY cph."recordedAt" DESC, cp."boxId";

-- Per eseguire questa query e salvare in CSV:
-- psql -h localhost -U your_user -d your_database -f cex-price-history-export-query.sql -o cex-price-history.csv --csv
-- oppure:
-- COPY (query qui sopra) TO '/path/to/cex-price-history.csv' WITH CSV HEADER;
