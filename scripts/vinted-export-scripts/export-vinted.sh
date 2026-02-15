#!/bin/bash
set -euo pipefail

# ============================================================
# Export Vinted data: PostgreSQL → CSV → JSON
# ============================================================

# --- Configurazione Database ---
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-5432}"
DB_USER="${DB_USER:-}"
DB_NAME="${DB_NAME:-}"

# --- Paths ---
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
OUTPUT_DIR="$REPO_ROOT/sources/vinted"

SALES_SQL="$SCRIPT_DIR/vinted-sales-export-query.sql"
PURCHASES_SQL="$SCRIPT_DIR/vinted-purchases-export-query.sql"
SALES_CSV="$OUTPUT_DIR/sales.csv"
PURCHASES_CSV="$OUTPUT_DIR/purchases.csv"
SALES_JSON="$OUTPUT_DIR/sales.json"
PURCHASES_JSON="$OUTPUT_DIR/purchases.json"

# --- Funzioni ---
usage() {
  echo "Usage: $0 -u <db_user> -d <db_name> [-h <db_host>] [-p <db_port>]"
  echo ""
  echo "  -u  Database user (oppure env DB_USER)"
  echo "  -d  Database name (oppure env DB_NAME)"
  echo "  -h  Database host (default: localhost, oppure env DB_HOST)"
  echo "  -p  Database port (default: 5432, oppure env DB_PORT)"
  echo ""
  echo "Esempio:"
  echo "  $0 -u postgres -d warehouse"
  echo "  DB_USER=postgres DB_NAME=warehouse $0"
  exit 1
}

# --- Parsing argomenti ---
while getopts "u:d:h:p:" opt; do
  case $opt in
    u) DB_USER="$OPTARG" ;;
    d) DB_NAME="$OPTARG" ;;
    h) DB_HOST="$OPTARG" ;;
    p) DB_PORT="$OPTARG" ;;
    *) usage ;;
  esac
done

if [ -z "$DB_USER" ] || [ -z "$DB_NAME" ]; then
  echo "Errore: DB_USER e DB_NAME sono obbligatori."
  echo ""
  usage
fi

echo "=== Vinted Export ==="
echo "Database: $DB_USER@$DB_HOST:$DB_PORT/$DB_NAME"
echo "Output:   $OUTPUT_DIR"
echo ""

# --- Pulizia file esistenti ---
echo "Pulizia file CSV e JSON esistenti..."
rm -f "$SALES_CSV" "$PURCHASES_CSV" "$SALES_JSON" "$PURCHASES_JSON"

# --- Verifica connessione ---
echo "Verifica connessione al database..."
if ! psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" -c "SELECT 1;" > /dev/null 2>&1; then
  echo "Errore: impossibile connettersi al database."
  exit 1
fi
echo "Connessione OK."
echo ""

# --- Installa dipendenze Node.js se necessario ---
if [ ! -d "$SCRIPT_DIR/node_modules" ]; then
  echo "Installazione dipendenze Node.js..."
  (cd "$SCRIPT_DIR" && npm install)
  echo ""
fi

# --- Export Sales ---
echo "[1/4] Esportazione vendite (SQL → CSV)..."
psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" \
  -f "$SALES_SQL" \
  -o "$SALES_CSV" \
  --csv
echo "      Salvato: $SALES_CSV"

echo "[2/4] Conversione vendite (CSV → JSON)..."
node "$SCRIPT_DIR/csv-to-vinted-json.js" "$SALES_CSV" "$SALES_JSON"
echo "      Salvato: $SALES_JSON"

# --- Export Purchases ---
echo "[3/4] Esportazione acquisti (SQL → CSV)..."
psql -h "$DB_HOST" -p "$DB_PORT" -U "$DB_USER" -d "$DB_NAME" \
  -f "$PURCHASES_SQL" \
  -o "$PURCHASES_CSV" \
  --csv
echo "      Salvato: $PURCHASES_CSV"

echo "[4/4] Conversione acquisti (CSV → JSON)..."
node "$SCRIPT_DIR/csv-to-vinted-purchases-json.js" "$PURCHASES_CSV" "$PURCHASES_JSON"
echo "      Salvato: $PURCHASES_JSON"

# --- Riepilogo ---
echo ""
echo "=== Export completato ==="
echo "File generati:"
ls -lh "$OUTPUT_DIR"/*.{csv,json} 2>/dev/null || true
