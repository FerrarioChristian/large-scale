# Script di Export Dati

Script per estrarre i dati dal database PostgreSQL operazionale.

## Script disponibili

### `export_ebay.sh`
Estrae tutte le vendite e acquisti dalla piattaforma **eBay**.

**Output:**
- `../sources/ebay/sales.csv`
- `../sources/ebay/sale_items.csv`
- `../sources/ebay/purchases.csv`
- `../sources/ebay/purchase_items.csv`
- `../sources/ebay/shipping.csv`

### `export_manual.sh`
Estrae tutte le vendite e acquisti **manuali** (piattaforme di tipo DIRECT).

**Output:**
- `../sources/manual/sales.csv`
- `../sources/manual/sale_items.csv`
- `../sources/manual/purchases.csv`
- `../sources/manual/purchase_items.csv`
- `../sources/manual/shipping.csv`

## Come usare

```bash
cd warehouse/scripts

# Esporta dati eBay
./export_ebay.sh

# Esporta dati manuali
./export_manual.sh
```

## Prerequisiti

- PostgreSQL client (`psql`) installato
- Accesso al database `gestionale` con user `postgres`
- Se hai credenziali diverse, modifica le variabili negli script:
  ```bash
  DB_NAME="tuo_database"
  DB_USER="tuo_user"
  ```

## Note

- I dati di **Vinted** sono già estratti separatamente in `../sources/vinted/`
- Dopo l'export, esegui `dbt run` per aggiornare il Data Warehouse
