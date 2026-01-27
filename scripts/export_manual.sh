#!/bin/bash
# =============================================
# EXPORT MANUAL/DIRECT DATA FROM POSTGRESQL
# =============================================

set -e

DB_NAME="gestionale"
DB_USER="postgres"
OUTPUT_DIR="../sources/manual"
QUERY_DIR="./export-queries"

echo "Creating output directory..."
mkdir -p "$OUTPUT_DIR"

# Funzione per pulire SQL (rimuove commenti, preserva spazi)
clean_sql() {
    grep -v '^--' "$1" | grep -v '^$' | tr '\n' ' '
}

echo "Exporting manual sales..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/manual-sales-export.sql")) TO '$OUTPUT_DIR/sales.csv' WITH CSV HEADER"

echo "Exporting manual sale items..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/manual-sale-items-export.sql")) TO '$OUTPUT_DIR/sale_items.csv' WITH CSV HEADER"

echo "Exporting manual purchases..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/manual-purchases-export.sql")) TO '$OUTPUT_DIR/purchases.csv' WITH CSV HEADER"

echo "Exporting manual purchase items..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/manual-purchase-items-export.sql")) TO '$OUTPUT_DIR/purchase_items.csv' WITH CSV HEADER"

echo "Exporting manual shipping..."
psql -U "$DB_USER" -d "$DB_NAME" -c "\copy ($(clean_sql "$QUERY_DIR/manual-shipping-export.sql")) TO '$OUTPUT_DIR/shipping.csv' WITH CSV HEADER"

echo "Manual export completed! Files in $OUTPUT_DIR"
ls -lh "$OUTPUT_DIR"
