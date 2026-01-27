# Export Queries - PostgreSQL to CSV

Questa directory contiene le query SQL per estrarre i dati dal database PostgreSQL operazionale e convertirli in CSV per l'integrazione nel Data Warehouse.

## Struttura File

### eBay Queries (5 file)
Query per estrarre dati dalla piattaforma eBay (filtro: `Platform.name = 'eBay'`)

- `ebay-sales-export.sql` - Vendite eBay
- `ebay-sale-items-export.sql` - Item venduti su eBay
- `ebay-purchases-export.sql` - Acquisti da eBay
- `ebay-purchase-items-export.sql` - Item acquistati su eBay
- `ebay-shipping-export.sql` - Spedizioni eBay

### Manual/Direct Queries (5 file)
Query per estrarre dati da piattaforme dirette (filtro: `Platform.type = 'DIRECT'`)
Include: Subito, Wallapop, vendite in persona, etc.

- `manual-sales-export.sql` - Vendite dirette
- `manual-sale-items-export.sql` - Item venduti direttamente
- `manual-purchases-export.sql` - Acquisti diretti
- `manual-purchase-items-export.sql` - Item acquistati direttamente
- `manual-shipping-export.sql` - Spedizioni dirette

## Utilizzo

### Tramite script automatici
```bash
cd /Users/ferra/Developing/ids-group/warehouse/scripts

# Esporta tutti i dati eBay
./export_ebay.sh

# Esporta tutti i dati Manual/Direct
./export_manual.sh
```

### Esecuzione manuale singola query
```bash
# Esporta solo le vendite eBay
psql -U postgres -d gestionale << EOF
\copy ($(cat export-queries/ebay-sales-export.sql)) TO '../sources/ebay/sales.csv' WITH CSV HEADER;
EOF
```

### Test query (senza export)
```bash
# Testa la query e visualizza i primi 10 risultati
psql -U postgres -d gestionale -f export-queries/ebay-sales-export.sql | head -10
```

## Output

I CSV vengono generati nelle seguenti directory:
- `../sources/ebay/*.csv` - 5 file CSV per eBay
- `../sources/manual/*.csv` - 5 file CSV per Manual/Direct

## Note

- Tutte le query ordinano i risultati per data decrescente (più recenti prima)
- Le query includono solo dati delle piattaforme specificate nei filtri WHERE
- I campi sono rinominati per coerenza con lo schema del Data Warehouse
- Le query effettuano JOIN con le tabelle master (Customer, Platform, ProductModel, Category) per includere dati denormalizzati
