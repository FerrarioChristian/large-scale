# Vinted Data Export - PostgreSQL to JSON

Questo progetto contiene gli script e le query SQL per esportare i dati delle vendite e degli acquisti Vinted dal database PostgreSQL in formato JSON, simulando le risposte dell'API Vinted.

## 📁 File Creati

```
warehouse/scripts/vinted-export-scripts/
├── vinted-sales-export-query.sql          # Query per estrarre le vendite Vinted
├── vinted-purchases-export-query.sql      # Query per estrarre gli acquisti Vinted
├── cex-products-export-query.sql          # Query per estrarre i prodotti CEX
├── cex-price-history-export-query.sql     # Query per estrarre lo storico prezzi CEX
├── csv-to-vinted-json.js                  # Script Node.js per convertire sales CSV → JSON
├── csv-to-vinted-purchases-json.js        # Script Node.js per convertire purchases CSV → JSON
├── package.json                            # Dipendenze per gli script
└── VINTED-EXPORT-README.md                # Questo file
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
            "productModelId": 42,
            "cexBoxId": "SPSXBO001234",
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

## 🎮 Esportazione dei Dati CEX

### Prodotti CEX

Query per esportare tutti i prodotti CEX attivi:

```bash
psql -h localhost -U your_user -d your_database \
  -f cex-products-export-query.sql \
  -o cex-products.csv \
  --csv
```

**Campi esportati:**
- `product_id`: ID interno del prodotto
- `box_id`: Codice univoco CEX (es. "SPSXBO001234")
- `box_name`: Nome del prodotto
- `category_name`: Categoria CEX
- `platform_id`: ID piattaforma (riferimento interno)
- `cash_price`: Prezzo di ritiro in contanti
- `exchange_price`: Prezzo di ritiro in cambio
- `sell_price`: Prezzo di vendita al pubblico
- `image_url`: URL dell'immagine del prodotto
- `price_last_changed`: Ultima modifica del prezzo
- `is_active`: Se il prodotto è attivo
- `last_synced_at`: Ultima sincronizzazione con CEX
- `created_at`: Data creazione record
- `updated_at`: Data ultimo aggiornamento

### Storico Prezzi CEX

Query per esportare lo storico completo dei prezzi:

```bash
psql -h localhost -U your_user -d your_database \
  -f cex-price-history-export-query.sql \
  -o cex-price-history.csv \
  --csv
```

**Campi esportati:**
- `history_id`: ID dello storico
- `product_id`: ID del prodotto
- `box_id`: Codice CEX del prodotto
- `box_name`: Nome del prodotto
- `category_name`: Categoria
- `cash_price`: Prezzo ritiro contanti in quel momento
- `exchange_price`: Prezzo ritiro cambio in quel momento
- `sell_price`: Prezzo vendita in quel momento
- `recorded_at`: Quando è stato registrato questo prezzo
- `price_last_changed`: Quando CEX ha cambiato questo prezzo

**Note:**
- Lo storico è ordinato per data decrescente (più recenti prima)
- Include il `box_id` per facilitare il matching con i prodotti
- Ogni riga rappresenta uno snapshot dei prezzi in un dato momento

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
- **`productModelId`**: Da `ProductModel.id` - **ID del prodotto nell'ERP**
- **`cexBoxId`**: Da `ProductModel.cexBoxId` - **Campo chiave per il matching con CEX**

### Integrazione con CEX

**IMPORTANTE:** I prodotti Vinted sono già pre-matchati con i prodotti CEX nel database.

Nel sistema reale, un operatore umano matcha manualmente i prodotti Vinted con i prodotti CEX tramite il `cexBoxId`. Per questo progetto universitario, il database simula che questo matching sia già avvenuto:

- Ogni `ProductModel` nel database ha un campo `cexBoxId` che referenzia il prodotto CEX corrispondente
- Gli script includono automaticamente il `cexBoxId` in ogni item del JSON esportato
- Se un prodotto non è matchato, il campo `cexBoxId` sarà `null`

**Esempio di item con productModelId e cexBoxId:**
```json
{
  "id": 1000001,
  "title": "PS5 DualSense Controller",
  "productModelId": 42,         // ← ID del ProductModel nell'ERP
  "cexBoxId": "SPSXBO001234",  // ← Riferimento al prodotto CEX
  "status": "sold",
  "price": {
    "amount": "45.00",
    "currency_code": "EUR"
  }
}
```

Questo permette di:
- Tracciare i prezzi CEX per prodotti venduti/acquistati su Vinted
- Fare analisi comparative tra piattaforme
- Calcolare margini di profitto basandosi sui prezzi CEX
- Implementare strategie di pricing dinamico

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

Questi dati sono perfetti per:

### Fonti Dati Multiple

1. **Vinted Sales** (vendite) - Ricavi dalla piattaforma
2. **Vinted Purchases** (acquisti) - Costi di approvvigionamento
3. **CEX Products** (catalogo prodotti) - Prezzi di riferimento mercato
4. **CEX Price History** (storico prezzi) - Trend di mercato nel tempo

### Analisi Possibili

- **Margin Analysis**: Confrontare prezzi vendita Vinted con prezzi acquisto/CEX
- **Market Trends**: Analizzare variazioni prezzi CEX nel tempo
- **Product Matching**: Usare `cexBoxId` e `productModelId` per collegare le fonti
- **Time Series**: Storico prezzi CEX + transazioni Vinted per previsioni
- **Dashboard Analytics**: Creare visualizzazioni multi-sorgente
- **ETL Pipeline**: Simulare caricamento da fonti eterogenee (JSON + CSV)
- **Data Warehouse**: Costruire modelli dimensionali con fact e dimension tables
- **Machine Learning**: Predizione prezzi ottimali basata su storico CEX e vendite Vinted

## 📄 License

Uso interno / Progetto universitario

---

**Creato per:** Progetto universitario
**Data:** 2025-01-26
