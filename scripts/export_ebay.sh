#!/bin/bash
# =============================================
# EXPORT EBAY DATA FROM POSTGRESQL
# =============================================

set -e

DB_NAME="gestionale"
DB_USER="postgres"
OUTPUT_DIR="../sources/ebay"
QUERY_DIR="./export-queries"

echo "Creating output directory..."
mkdir -p "$OUTPUT_DIR"

# Funzione per pulire SQL (rimuove commenti, preserva spazi)
clean_sql() {
    grep -v '^--' "$1" | grep -v '^$' | tr '\n' ' '
}

echo "Exporting eBay sales..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/ebay-sales-export.sql")) TO '$OUTPUT_DIR/sales.csv' WITH CSV HEADER"

echo "Exporting eBay sale items..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/ebay-sale-items-export.sql")) TO '$OUTPUT_DIR/sale_items.csv' WITH CSV HEADER"

echo "Exporting eBay purchases..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/ebay-purchases-export.sql")) TO '$OUTPUT_DIR/purchases.csv' WITH CSV HEADER"

echo "Exporting eBay purchase items..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/ebay-purchase-items-export.sql")) TO '$OUTPUT_DIR/purchase_items.csv' WITH CSV HEADER"

echo "Exporting eBay shipping..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/ebay-shipping-export.sql")) TO '$OUTPUT_DIR/shipping.csv' WITH CSV HEADER"

echo "eBay export completed! Files in $OUTPUT_DIR"
ls -lh "$OUTPUT_DIR"
