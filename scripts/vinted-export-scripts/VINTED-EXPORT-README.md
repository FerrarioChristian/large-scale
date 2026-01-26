# Vinted Data Export - PostgreSQL to JSON

Questo progetto contiene gli script e le query SQL per esportare i dati delle vendite e degli acquisti Vinted dal database PostgreSQL in formato JSON, simulando le risposte dell'API Vinted.

## 📁 File Creati

```
ids-group/
├── vinted-sales-export-query.sql          # Query per estrarre le vendite
├── vinted-purchases-export-query.sql      # Query per estrarre gli acquisti
├── csv-to-vinted-json.js                  # Script Node.js per convertire sales CSV → JSON
├── csv-to-vinted-purchases-json.js        # Script Node.js per convertire purchases CSV → JSON
├── vinted-export-scripts/
│   └── package.json                       # Dipendenze per gli script
└── VINTED-EXPORT-README.md               # Questo file
```

## 🚀 Installazione

### 1. Installa le dipendenze Node.js

```bash
cd vinted-export-scripts
npm install
```

Questo installerà la libreria `csv-parse` necessaria per parsare i file CSV.

## 📊 Esportazione delle Vendite (Sales)

### Step 1: Esporta i dati da PostgreSQL

Ci sono diversi modi per eseguire la query ed esportare in CSV:

#### Opzione A: Usando psql da terminale

```bash
psql -h localhost -U your_user -d your_database \
  -f vinted-sales-export-query.sql \
  -o vinted-sales.csv \
  --csv
```

#### Opzione B: Usando COPY in psql

Apri una sessione psql e esegui:

```sql
-- Copia il contenuto della query da vinted-sales-export-query.sql
-- e poi esegui:
\copy (
  -- [incolla qui la query completa]
) TO '/path/to/vinted-sales.csv' WITH CSV HEADER;
```

#### Opzione C: Usando un client PostgreSQL (DBeaver, pgAdmin, etc.)

1. Apri il file `vinted-sales-export-query.sql`
2. Esegui la query
3. Esporta i risultati in formato CSV con header

### Step 2: Converti il CSV in JSON

```bash
node csv-to-vinted-json.js vinted-sales.csv vinted-sales.json
```

Questo creerà un file `vinted-sales.json` con il formato:

```json
[
  {
    "transaction": {
      "id": 123456789,
      "user_msg_thread_id": 987654321,
      "seller_id": 1,
      "buyer_id": 456789,
      "item_id": 1000001,
      "offer_id": 555444333,
      "status": 1,
      "status_updated_at": "2025-01-15T10:30:00.000Z",
      "shipment": {
        "id": 111222333,
        "status": 3,
        "status_title": "Delivered"
      },
      "buyer": {
        "id": 456789,
        "login": "buyer_username",
        "country_code": "IT"
      },
      "seller": {
        "id": 1,
        "login": "your_account",
        "country_code": "IT"
      },
      "order": {
        "items": [
          {
            "id": 1000001,
            "title": "Product Name",
            "price": {
              "amount": "25.00",
              "currency_code": "EUR"
            }
          }
        ]
      }
      // ... altri campi
    }
  }
]
```

## 🛒 Esportazione degli Acquisti (Purchases)

### Step 1: Esporta i dati da PostgreSQL

Stesso processo delle vendite, ma usando `vinted-purchases-export-query.sql`:

```bash
psql -h localhost -U your_user -d your_database \
  -f vinted-purchases-export-query.sql \
  -o vinted-purchases.csv \
  --csv
```

### Step 2: Converti il CSV in JSON

```bash
node csv-to-vinted-purchases-json.js vinted-purchases.csv vinted-purchases.json
```

La struttura JSON è identica a quella delle vendite, ma con `user_side: "buyer"` invece di `"seller"`.

## 📝 Note Importanti

### Campi Generati Automaticamente

Alcuni campi non sono presenti nel database e vengono generati automaticamente dagli script:

- **`offer_id`**: Numero casuale (potrebbe essere necessario generarlo in modo più coerente)
- **`status`**: Impostato a `1` (completato) per default
- **`bundle_discount`**: Struttura predefinita per sconti
- **`package_size`**: Informazioni predefinite per il pacco standard
- **`service_fee`**: Calcolato dal campo `fees` della tabella `Sale`

### Campi dal Database

Questi campi vengono estratti direttamente dal database:

- **`transaction_id`**: Da `VintedTransaction.transactionId`
- **`conversation_id`**: Da `VintedTransaction.conversationId`
- **`shipment_id`**: Da `VintedTransaction.vintedShipmentId`
- **`buyer_id`**: Da `VintedTransaction.vintedCustomerId` (per sales) o `VintedAccount.id` (per purchases)
- **`seller_id`**: Da `VintedAccount.id` (per sales) o `VintedTransaction.vintedCustomerId` (per purchases)
- **`sale_price`**: Da `Sale.salePrice`
- **`fees`**: Da `Sale.fees`
- **`items`**: Da `SaleHistory` + `ProductItem` + `ProductModel`

### Personalizzazione

Se hai bisogno di modificare la struttura JSON o aggiungere campi:

1. Modifica la funzione `transformRow()` negli script JavaScript
2. Aggiungi i campi necessari nella query SQL se devono venire dal database

## 🔧 Troubleshooting

### Errore: "csv-parse not found"

```bash
cd vinted-export-scripts
npm install
```

### Errore: "Input file not found"

Assicurati che il file CSV esista e che il path sia corretto:

```bash
ls -la *.csv
```

### Query SQL non funziona

Verifica la connessione al database:

```bash
psql -h localhost -U your_user -d your_database -c "SELECT version();"
```

### JSON non valido

Verifica che il CSV sia stato generato correttamente con header:

```bash
head -n 5 vinted-sales.csv
```

## 📚 Struttura del Database

Le query fanno join su queste tabelle:

**Per le Vendite:**
- `VintedTransaction` (principale)
- `Sale` (dati vendita)
- `SaleHistory` (prodotti venduti)
- `ProductItem` + `ProductModel` (dettagli prodotti)
- `Customer` (acquirente)
- `VintedAccount` (account venditore)
- `Shipping` (spedizione)

**Per gli Acquisti:**
- `VintedTransaction` (principale)
- `Purchase` (dati acquisto)
- `ProductItem` + `ProductModel` (prodotti acquistati)
- `VintedAccount` (account acquirente - noi)

## 🎯 Utilizzo per Progetto Universitario

Questi dati simulati sono perfetti per:

- Testare sistemi di data analysis
- Simulare fonti dati multiple (sales vs purchases)
- Prototipare dashboard analytics
- Testing di API mock
- Machine learning su dati transazionali

## 📄 License

Uso interno / Progetto universitario

---

**Creato per:** Progetto universitario
**Data:** 2025-01-26
