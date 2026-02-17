# 3. Architettura e Scelte Tecnologiche

## 3.1 ELT vs ETL

La pipeline di trasformazione dei dati segue un approccio **ELT** (Extract-Load-Transform), in contrapposizione al tradizionale ETL (Extract-Transform-Load). La differenza è apparentemente sottile — si invertono le fasi di Load e Transform — ma ha implicazioni profonde sull'architettura.

Nell'approccio ETL tradizionale, i dati vengono estratti dalle sorgenti, trasformati su un server dedicato (tipicamente con strumenti come Talend o Informatica) e solo successivamente caricati nel database di destinazione. Il database riceve dati già puliti e strutturati, ma il processo di trasformazione avviene "fuori" dal motore analitico.

Nell'approccio ELT, invece, i dati grezzi vengono prima caricati nel database di destinazione — o resi accessibili ad esso — e tutte le trasformazioni vengono eseguite all'interno del database stesso, sfruttandone il motore SQL. In pratica: il database analitico legge direttamente i file CSV e JSON delle sorgenti, e le trasformazioni sono espresse come query SQL.

Nel contesto di questo progetto, l'approccio ELT è stato preferito per diverse ragioni:

- **Semplicità infrastrutturale**: non è necessario un server ETL separato. Un'unica macchina con DuckDB è sufficiente per leggere le sorgenti e produrre il Data Warehouse.
- **Versionamento delle trasformazioni**: le trasformazioni, essendo query SQL, possono essere gestite in un repository Git come qualsiasi codice sorgente. Ogni modifica è tracciata, reversibile e revisionabile.
- **Ispezionabilità**: in caso di anomalie nei dati, è possibile interrogare qualsiasi livello intermedio della pipeline con una semplice query SQL, senza dover ricostruire il flusso di un tool ETL.
- **Sfruttamento del motore database**: DuckDB è progettato per esecuzioni analitiche ad alte prestazioni. Delegare le trasformazioni al suo motore SQL significa sfruttare ottimizzazioni che un tool ETL esterno non potrebbe applicare.

## 3.2 Stack tecnologico

### 3.2.1 DuckDB

**DuckDB** è un database analitico embedded — ovvero un motore SQL che gira come libreria all'interno del processo applicativo, senza necessità di un server separato. L'intero database è contenuto in un singolo file su disco (`warehouse.duckdb`), esattamente come SQLite, ma con un'architettura colonnare ottimizzata per carichi di lavoro analitici (OLAP) anziché transazionali (OLTP).

Le caratteristiche che lo rendono adatto a questo progetto sono:

- **Lettura nativa di formati eterogenei**: DuckDB è in grado di leggere direttamente file CSV, JSON e Parquet come se fossero tabelle SQL. Questo elimina la necessità di strumenti di ingestione separati.
- **Connessione a PostgreSQL**: tramite l'estensione `postgres_scanner`, DuckDB può eseguire query su tabelle PostgreSQL remote come se fossero tabelle locali. Le anagrafiche del database operativo vengono lette in tempo reale, senza esportazione.
- **Prestazioni analitiche**: l'architettura colonnare e l'esecuzione vettorizzata garantiscono ottime performance su aggregazioni e scansioni tipiche delle query analitiche.
- **Zero amministrazione**: non richiede installazione di un server, gestione di utenti, configurazione di rete. È una libreria Python che opera su un file locale.

In termini di scalabilità, DuckDB è ampiamente sufficiente per il volume di dati del progetto (nell'ordine delle decine di migliaia di transazioni). Per volumi molto superiori — milioni di transazioni — si potrebbe migrare a un database cloud come BigQuery o Snowflake senza modificare la logica delle trasformazioni, grazie alla compatibilità SQL.

### 3.2.2 dbt (data build tool)

**dbt** è il framework che orchestra le trasformazioni SQL all'interno del database. Ogni trasformazione è definita come un **modello** — un file SQL con logica Jinja che produce una tabella o una vista nel database. dbt si occupa di:

- **Risolvere le dipendenze**: i modelli possono referenziare altri modelli tramite la funzione `ref()`. dbt analizza queste dipendenze e costruisce un grafo (DAG — Directed Acyclic Graph) che determina l'ordine corretto di esecuzione. Ad esempio, la fact table delle vendite dipende dalle dimensioni, che a loro volta dipendono dalle tabelle ODS, che dipendono dalle viste di staging.
- **Materializzare i risultati**: ogni modello può essere materializzato come `view` (calcolato on-demand), `table` (persistente) o `incremental` (aggiornamento differenziale). La scelta della materializzazione è un'importante decisione di design, discussa nella sezione successiva.
- **Testare i dati**: dbt permette di definire test dichiarativi sui modelli — unicità delle chiavi primarie, non-nullità di colonne obbligatorie, integrità delle chiavi esterne — che vengono eseguiti automaticamente per verificare la correttezza dei dati prodotti.
- **Documentare lo schema**: i contratti di schema (definiti in file YAML) descrivono ogni colonna con il suo tipo e la sua descrizione, fungendo sia da documentazione che da vincolo: se un modello produce dati che non rispettano il contratto, la pipeline si interrompe con un errore.

In questo progetto, la pipeline dbt comprende **33 modelli** organizzati nei tre layer dell'architettura, oltre a 94 test automatici e 1 file seed.

## 3.3 Architettura a tre layer

### 3.3.1 Layer 1: Staging (Views)

Il primo livello della pipeline ha il compito di **leggere i dati grezzi e renderli omogenei**. Ogni sorgente ha uno o più modelli di staging che eseguono operazioni di pulizia elementare:

- **Casting dei tipi**: i campi letti da CSV o JSON arrivano come stringhe e devono essere convertiti nel tipo corretto (date, numeri decimali, interi).
- **Parsing JSON**: le strutture annidate dei file Vinted vengono "esplose" per ottenere una riga per ogni item, e i campi vengono estratti dall'oggetto JSON.
- **Rinomina e standardizzazione**: i nomi delle colonne vengono uniformati tra le diverse sorgenti, preparando il terreno per l'integrazione nel livello successivo.

I modelli di staging sono materializzati come **viste** (VIEW), il che significa che non occupano spazio su disco: vengono ricalcolati al volo ogni volta che un modello a valle li referenzia. Questa scelta è motivata dal fatto che lo staging è un livello di passaggio: i dati vengono letti, trasformati e immediatamente consumati dal livello ODS. Materializzarli come tabelle aggiungerebbe una fase di scrittura senza benefici di performance.

### 3.3.2 Layer 2: ODS — Operational Data Store (Tabelle)

Il secondo livello è il cuore dell'integrazione. L'ODS produce uno **schema riconciliato in Terza Forma Normale** (3NF) che unifica tutte le sorgenti in un unico modello coerente. Le operazioni principali di questo livello sono:

- **UNION delle sorgenti multiple**: le vendite Vinted e le vendite eBay vengono unite in un'unica tabella `sale`. Analogamente, gli acquisti Vinted e gli acquisti Manual convergono nella tabella `purchase`. Ogni riga mantiene il riferimento alla piattaforma di provenienza.
- **Risoluzione delle chiavi esterne**: i nomi delle piattaforme presenti nelle sorgenti (es. "Vinted", "Ebay") vengono sostituiti con le chiavi esterne corrispondenti, tramite join con l'anagrafica delle piattaforme letta da PostgreSQL.
- **Integrazione geografica**: i codici paese e i nomi delle destinazioni di spedizione vengono normalizzati e arricchiti con il seed dei codici paese per determinare la zona di spedizione.

I modelli ODS sono materializzati come **tabelle incrementali**: alla prima esecuzione vengono create ex novo, mentre alle esecuzioni successive vengono aggiornate solo le righe nuove o modificate (identificate tramite il timestamp `updated_at`). Questo comportamento incrementale è fondamentale per le performance in produzione, dove non è accettabile ricostruire l'intero schema ad ogni aggiornamento.

Lo schema ODS comprende 11 tabelle con vincoli di integrità referenziale (chiavi primarie e chiavi esterne) e sarà descritto in dettaglio nel Capitolo 4.

### 3.3.3 Layer 3: DWH — Data Warehouse (Tabelle)

Il terzo livello trasforma lo schema normalizzato dell'ODS nel modello dimensionale (Star Schema) ottimizzato per l'analisi. Le operazioni caratteristiche di questo livello sono:

- **Denormalizzazione**: attributi che nell'ODS risiedono in tabelle separate vengono accorpati nelle dimensioni. Ad esempio, la dimensione prodotto include il nome della categoria, evitando un join aggiuntivo in fase di query.
- **Generazione di surrogate key**: ogni dimensione riceve una chiave surrogata numerica, indipendente dalle chiavi naturali delle sorgenti, che viene utilizzata come chiave esterna nelle fact table.
- **Calcolo delle misure derivate**: le fact table contengono misure calcolate a partire dai dati grezzi, come il profitto lordo (prezzo di vendita meno costo di acquisto), il profitto netto (al netto di commissioni, packaging, sponsorizzazione e spedizione) e i giorni di giacenza in magazzino.
- **Generazione della dimensione tempo**: a differenza delle altre dimensioni, che derivano dai dati operativi, la dimensione tempo viene generata interamente dal modello SQL, producendo un calendario completo dal 2020 al 2027 con attributi gerarchici (anno, trimestre, mese, settimana, giorno) e attributi derivati (giorno della settimana, fine settimana).

Anche i modelli DWH sono materializzati come tabelle incrementali e il loro schema sarà descritto in dettaglio nel Capitolo 6.

## 3.4 Caricamento incrementale

Un aspetto importante dell'architettura è la gestione del **caricamento incrementale**. In un contesto operativo, i dati delle sorgenti crescono nel tempo: ogni giorno si aggiungono nuove vendite e nuovi acquisti. Ricostruire l'intero Data Warehouse ad ogni aggiornamento sarebbe inefficiente e, al crescere dei volumi, proibitivo.

La strategia adottata sfrutta la materializzazione incrementale di dbt: ogni modello ODS e DWH è configurato per distinguere tra la prima esecuzione (full load) e le successive (incremental load). Alla prima esecuzione, vengono processati tutti i record disponibili. Alle esecuzioni successive, vengono processati solo i record con un timestamp `updated_at` successivo all'ultima esecuzione, riducendo drasticamente il tempo di elaborazione.

Nella pratica, questo si traduce in un ciclo operativo molto efficiente: il build completo iniziale richiede circa 10 secondi, mentre un refresh incrementale successivo si completa in pochi secondi, indipendentemente dal volume totale dei dati.

## 3.5 Contratti e test

Un ultimo aspetto architetturale rilevante è il sistema di **garanzia della qualità** integrato nella pipeline. Ogni modello dbt ha un contratto di schema (definito in un file YAML) che specifica:

- I nomi e i tipi di dato di ogni colonna prodotta dal modello.
- I vincoli di integrità: chiavi primarie, chiavi esterne, unicità, non-nullità.
- I test sui dati: ad esempio, che `platform_type` assuma solo i valori previsti (MARKETPLACE, DIRECT, STORE).

Quando la pipeline viene eseguita, dbt verifica che i dati prodotti rispettino questi contratti. Se una colonna ha un tipo diverso da quello dichiarato, o se una chiave primaria non è unica, l'esecuzione si interrompe segnalando l'errore. Questo approccio — noto come "data contracts" — garantisce che eventuali anomalie nelle sorgenti vengano intercettate prima di propagarsi al Data Warehouse, dove potrebbero generare risultati analitici errati.

Il progetto include **94 test automatici** che coprono l'intero schema, dalla staging al DWH.
