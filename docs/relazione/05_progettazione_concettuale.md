# 5. Progettazione Concettuale (DFM)

## 5.1 Dalla 3NF allo Star Schema

Con lo schema riconciliato dell'ODS disponibile, il passo successivo è la progettazione del modello dimensionale — il cuore del Data Warehouse. Questo passaggio segue la metodologia Kimball, che prevede quattro fasi: identificare i processi di business da analizzare, dichiarare la granularità dei fatti, identificare le dimensioni e identificare le misure.

Il risultato è uno **Star Schema**: un modello centrato sulle fact table (che registrano gli eventi misurabili del business) e circondato da dimension table (che descrivono il contesto in cui gli eventi avvengono). Lo Star Schema sacrifica la normalizzazione dell'ODS in favore della semplicità di interrogazione: le query analitiche richiedono pochi join e seguono un pattern intuitivo.

## 5.2 Bus Matrix

La Bus Matrix è lo strumento di Kimball che mappa i processi di business sulle dimensioni di analisi, mostrando quali dimensioni sono condivise (conformi) tra i diversi processi. Nel nostro caso:

```
Processo         │ Tempo │ Prodotto │ Piattaf. │ Geograf.
─────────────────┼───────┼──────────┼──────────┼─────────
1. VENDITE       │   X   │    X     │     X    │    X
2. ACQUISTI      │   X   │    X     │     X    │    -
```

Le prime tre dimensioni — Tempo, Prodotto e Piattaforma — sono **conformi**: sono condivise tra vendite e acquisti con la stessa struttura e lo stesso significato. Questa conformità è ciò che abilita le analisi *drill-across*, ovvero query che combinano metriche di acquisto e di vendita per lo stesso prodotto o nella stessa finestra temporale.

La dimensione Geografia, invece, è utilizzata **solo per le vendite**, dove rappresenta la destinazione della spedizione. Come discusso nel Capitolo 4, le sorgenti di acquisto non forniscono il paese del fornitore, rendendo impossibile una dimensione geografica per gli acquisti.

Un'assenza significativa nella Bus Matrix è quella della **dimensione Cliente**. Il cliente (l'acquirente dei nostri prodotti) è presente nei dati di vendita con un semplice identificativo numerico, privo di attributi descrittivi utili per l'analisi (come segmento, area geografica del cliente o storico acquisti). In assenza di attributi che giustifichino una dimensione separata, il cliente è stato gestito come **degenerate dimension**: il suo identificativo viene conservato direttamente nella fact table delle vendite, senza creare una tabella dimensionale dedicata. Questa scelta potrà essere rivista in futuro qualora si rendessero disponibili dati anagrafici più ricchi.

## 5.3 Analisi dei fatti

### 5.3.1 FACT_SALES — Vendite

**Granularità:** una riga per ogni singolo item venduto. Se una vendita include tre articoli, genera tre righe nella fact table, ciascuna con il proprio prezzo, costo e profitto.

Questa scelta di granularità — la più fine possibile — massimizza la flessibilità analitica: è sempre possibile aggregare i dati a livelli superiori (per vendita, per giorno, per piattaforma), mentre il percorso inverso (disaggregare dati già aggregati) non è possibile.

**Misure additive** (sommabili su tutte le dimensioni):

| Misura | Descrizione |
|--------|-------------|
| `sale_price` | Prezzo di vendita dell'item |
| `unit_cost` | Costo di acquisto dell'item (dal purchase corrispondente) |
| `gross_profit` | Profitto lordo: sale_price − unit_cost |
| `fees` | Commissioni della piattaforma, allocate proporzionalmente |
| `packaging_cost` | Costo di packaging, allocato proporzionalmente |
| `sponsorship_cost` | Costo di sponsorizzazione, allocato proporzionalmente |
| `shipping_cost` | Costo di spedizione, allocato proporzionalmente |
| `net_profit` | Profitto netto finale |
| `quantity` | Sempre 1 (per la granularità scelta) |

Il **profitto netto** è la misura più significativa dal punto di vista del business, e viene calcolata come:

```
net_profit = sale_price − unit_cost − fees − packaging_cost − sponsorship_cost − shipping_cost
```

Un aspetto importante di questa formula è l'**allocazione proporzionale dei costi**. Commissioni, packaging, sponsorizzazione e spedizione sono registrati a livello di vendita (testata), non di singolo item. Poiché la granularità della fact table è a livello item, questi costi vengono divisi equamente tra tutti gli item della stessa vendita. Ad esempio, se una vendita ha €10 di commissioni e include 2 item, ciascun item riceve €5 di commissioni allocate. Questa allocazione è una semplificazione: in realtà, le commissioni potrebbero essere proporzionali al prezzo di ciascun item. Tuttavia, l'allocazione uniforme è stata ritenuta accettabile per questa scala operativa.

**Misura semi-additiva:**

| Misura | Descrizione |
|--------|-------------|
| `days_in_inventory` | Giorni trascorsi tra l'acquisto e la vendita dell'item |

Questa misura è definita semi-additiva perché la sua somma non ha un significato analitico chiaro (la somma dei giorni di giacenza di 100 item non è un KPI utile), mentre la sua **media** sì: i giorni medi di giacenza indicano la velocità di rotazione del magazzino, una metrica operativa fondamentale.

**Degenerate dimensions:**

Alcuni attributi presenti nella fact table non sono né misure né chiavi esterne verso dimensioni, ma identificativi utili per il drill-down: `sale_id` (per risalire alla vendita), `sale_item_id` (per identificare la riga specifica) e `customer_id` (per identificare il cliente). Questi attributi sono detti *degenerate dimensions* nel vocabolario Kimball: vivono direttamente nella fact table perché non giustificano una tabella dimensionale separata.

### 5.3.2 FACT_PURCHASES — Acquisti

**Granularità:** una riga per ogni singolo item acquistato. Simmetrica rispetto alle vendite.

**Misure additive:**

| Misura | Descrizione |
|--------|-------------|
| `unit_price` | Prezzo di acquisto dell'item |
| `quantity` | Sempre 1 |

**Misure semi-additive:**

| Misura | Descrizione |
|--------|-------------|
| `days_to_arrival` | Giorni tra l'ordine e l'arrivo effettivo |
| `arrival_delay` | Differenza tra arrivo effettivo e arrivo previsto (negativo = anticipo) |

Queste misure logistiche permettono di valutare l'affidabilità dei fornitori e dei canali di acquisto: un `arrival_delay` sistematicamente positivo su un canale indica ritardi ricorrenti.

**Attributi snapshot:**

La fact table degli acquisti include due attributi di stato — `purchase_status` (stato dell'ordine) e `item_status` (stato dell'item fisico) — che fotografano la situazione al momento del caricamento. Questi attributi permettono analisi come il conteggio degli item attualmente in stock (`item_status = 'AVAILABLE'`) o la percentuale di ordini cancellati.

**Degenerate dimensions:** `purchase_id`, `item_id` e `order_number`.

## 5.4 Analisi delle dimensioni

### 5.4.1 DIM_TEMPO

La dimensione tempo è comune a entrambi i processi ed è l'unica dimensione non derivata dai dati operativi: viene **generata algoritmicamente** come un calendario completo dal 2020 al 2027 (~2.922 righe).

**Gerarchia:**
```
Anno → Trimestre → Mese → Settimana → Giorno
```

Oltre alla gerarchia temporale, la dimensione include attributi descrittivi come il nome del giorno della settimana, il flag di fine settimana e un flag festività (predisposto per un eventuale arricchimento con il calendario delle festività italiane).

La chiave surrogata utilizza il formato **YYYYMMDD** (ad esempio, 20250315 per il 15 marzo 2025), che ha il duplice vantaggio di essere leggibile in fase di debug e di mantenere l'ordinamento cronologico naturale.

**Role-playing dimension:** nella fact table degli acquisti, la dimensione tempo viene utilizzata **due volte** con ruoli diversi — una per la data di acquisto (`purchase_date_sk`) e una per la data di arrivo (`arrival_date_sk`). È la stessa tabella fisica, referenziata da due chiavi esterne diverse. Questo pattern, chiamato *role-playing dimension*, è un caso d'uso classico della dimensione tempo.

### 5.4.2 DIM_PRODOTTO

La dimensione prodotto è conforme tra vendite e acquisti: lo stesso prodotto che compare in un ordine di acquisto può apparire in una vendita. La conformità è garantita dall'uso dello stesso `product_id` come chiave naturale.

Rispetto allo schema ODS, la dimensione prodotto è **denormalizzata**: il nome della categoria, che nell'ODS risiede nella tabella Category separata, viene incluso direttamente nella dimensione. Questa denormalizzazione è una scelta consapevole dello Star Schema — si rinuncia alla 3NF in favore dell'eliminazione di un join nelle query analitiche. La scelta è giustificata dalla bassa cardinalità delle categorie (~10 valori) e dalla loro stabilità nel tempo.

La dimensione include anche i **prezzi CEX di riferimento** (prezzo di ritiro, prezzo di permuta, prezzo di vendita), ottenuti dall'ultimo listino disponibile. Questo arricchimento permette analisi di competitività direttamente dalla dimensione, senza join aggiuntivi con tabelle esterne.

**SCD Type 2 (Slowly Changing Dimension):** la dimensione prodotto è strutturalmente predisposta per gestire variazioni storiche tramite il pattern SCD Type 2. Ogni riga ha tre colonne aggiuntive — `effective_date`, `expiration_date` e `is_current` — che permettono di mantenere più versioni dello stesso prodotto nel tempo. Se, ad esempio, il prezzo CEX di riferimento cambiasse, si potrebbe creare una nuova versione del record con la nuova data di inizio validità, mantenendo la versione precedente per le analisi storiche. Nella configurazione attuale, il meccanismo SCD2 è predisposto (tutte le righe hanno `is_current = true`) ma non attivamente gestito: l'attivazione è prevista tramite l'integrazione con dbt snapshots in un contesto di produzione.

### 5.4.3 DIM_PIATTAFORMA

La dimensione piattaforma è conforme tra vendite e acquisti e contiene le informazioni sulle piattaforme di compravendita: nome, tipo (MARKETPLACE, DIRECT, STORE) e chiave naturale.

È una **dimensione piccola** (~10 righe), relativamente statica: le piattaforme utilizzate cambiano raramente. Per questa ragione non è stato implementato alcun meccanismo di storicizzazione (SCD).

### 5.4.4 DIM_GEOGRAFIA

La dimensione geografica è utilizzata **solo per le vendite**, dove rappresenta la destinazione della spedizione. Contiene il codice e il nome del paese, e la zona di spedizione (NAZIONALE per l'Italia, EU per i paesi dell'Unione Europea, EXTRA_EU per il resto del mondo).

La dimensione include un **record sentinella** con geography_sk = −1 e country_code = "NA" (Not Available), utilizzato per gestire le vendite senza spedizione associata o con destinazione sconosciuta. Questo pattern evita la presenza di valori NULL nelle chiavi esterne della fact table, semplificando le query analitiche: un filtro su `geography_sk != -1` esclude le vendite senza geografia, mentre senza il sentinella sarebbe necessario un controllo `IS NOT NULL`.

## 5.5 Star Schema vs Snowflake

Una decisione di design fondamentale riguarda la scelta tra **Star Schema** e **Snowflake Schema**. Lo Snowflake Schema mantiene la normalizzazione anche nelle dimensioni: ad esempio, la categoria sarebbe una tabella separata collegata alla dimensione prodotto tramite una chiave esterna, formando una "fioritura" (da cui il nome snowflake).

La scelta è ricaduta sullo **Star Schema** per diversi motivi:

- **Semplicità delle query**: nello Star Schema ogni dimensione è una singola tabella. Le query analitiche richiedono un join per dimensione, con un pattern prevedibile e leggibile. Nello Snowflake, ogni dimensione potrebbe richiedere più join per risalire la gerarchia.
- **Bassa cardinalità delle gerarchie**: le categorie sono circa 10, le piattaforme circa 10, le zone di spedizione 3. Con cardinalità così basse, la normalizzazione non produce benefici significativi in termini di risparmio di spazio, mentre aggiunge complessità.
- **Performance**: lo Star Schema, con meno join, è generalmente più performante per le query analitiche. I motori OLAP (incluso DuckDB) ottimizzano particolarmente bene i join a stella.

Lo Snowflake Schema sarebbe stato preferibile in presenza di gerarchie profonde (ad esempio: Reparto → Categoria → Sotto-categoria → Prodotto) con alta cardinalità, dove la denormalizzazione avrebbe comportato una significativa duplicazione di dati.

## 5.6 Riepilogo del modello dimensionale

Il modello dimensionale progettato si compone di:

- **2 Fact Table**: FACT_SALES (vendite a livello item) e FACT_PURCHASES (acquisti a livello item)
- **4 Dimensioni**: DIM_TEMPO (conforme, role-playing), DIM_PRODOTTO (conforme, con SCD2 predisposto), DIM_PIATTAFORMA (conforme), DIM_GEOGRAFIA (solo vendite, con sentinella)
- **3 Dimensioni Degenerate**: customer_id, sale_id/purchase_id, order_number
- **9 Misure additive** e **3 misure semi-additive** distribuite tra le due fact table

Le dimensioni conformi abilitano analisi drill-across tra acquisti e vendite, permettendo di rispondere a domande come: "Per ogni prodotto, qual è il margine tra il costo medio di acquisto e il prezzo medio di vendita?" o "Quale piattaforma ha il miglior rapporto tra costo di approvvigionamento e ricavo di vendita?".
