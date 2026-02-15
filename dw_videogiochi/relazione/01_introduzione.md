# 1. Introduzione

## 1.1 Contesto di business

Il progetto nasce nell'ambito di un'attività imprenditoriale di compravendita di videogiochi usati. L'attività consiste nell'acquistare videogiochi, accessori e console da privati attraverso diversi canali — principalmente marketplace online come Vinted ed eBay, ma anche tramite acquisti diretti — per poi rivenderli sugli stessi o su altri canali, generando un margine di profitto.

Con la crescita del volume delle transazioni, è emersa la necessità di passare da una gestione informale dei dati, basata su fogli di calcolo e consultazione manuale del gestionale, a un sistema strutturato che permettesse di rispondere a domande di business fondamentali:

- **Quali prodotti sono più profittevoli?** Non tutti i videogiochi generano lo stesso margine: alcuni titoli molto richiesti si vendono rapidamente con buon profitto, mentre altri restano in magazzino a lungo erodendo il capitale investito.
- **Quale piattaforma di vendita conviene di più?** Ogni marketplace ha commissioni diverse, tempi di vendita diversi e un pubblico diverso. Capire dove concentrare gli sforzi è cruciale.
- **Quanto tempo resta un prodotto in magazzino?** La rotazione del magazzino è un indicatore chiave: un articolo invenduto per settimane rappresenta capitale immobilizzato.
- **Come variano le vendite nel tempo?** Identificare pattern stagionali (ad esempio il picco natalizio) permette di pianificare gli approvvigionamenti in anticipo.
- **I nostri prezzi sono competitivi?** Confrontare i prezzi di vendita con quelli di riferimento del mercato (ad esempio i listini CEX) aiuta a calibrare la strategia di prezzo.

Queste domande, apparentemente semplici, richiedono di incrociare dati provenienti da sorgenti diverse, con formati diversi e livelli di dettaglio diversi. È proprio questo il problema che un Data Warehouse è progettato per risolvere.

## 1.2 Obiettivi del progetto

L'obiettivo principale è la progettazione e l'implementazione di un Data Warehouse che integri tutte le sorgenti dati dell'attività in un unico modello analitico, ottimizzato per rispondere alle domande di business descritte.

In termini più specifici, il progetto si propone di:

1. **Integrare dati eterogenei**: unificare in uno schema coerente i dati provenienti da Vinted (formato JSON), eBay e acquisti manuali (CSV da PostgreSQL), il database operativo PostgreSQL (master data) e i listini CEX (CSV da scraping).

2. **Costruire uno schema riconciliato**: creare un livello intermedio in Terza Forma Normale (3NF) che riconcili le differenze tra le sorgenti, risolvendo problemi di formati, naming e granularità diverse.

3. **Progettare un modello dimensionale**: partendo dallo schema riconciliato, progettare uno Star Schema secondo la metodologia Kimball, con fact table e dimensioni conformi che abilitino analisi multidimensionali.

4. **Implementare una pipeline ELT funzionante**: non limitarsi alla progettazione teorica, ma realizzare un sistema che carichi, trasformi e materializzi effettivamente i dati, pronto per l'interrogazione.

## 1.3 Approccio metodologico

### Kimball: la scelta del Bottom-Up

Per la progettazione del Data Warehouse è stata adottata la **metodologia Kimball** (approccio bottom-up), in contrapposizione all'approccio top-down di Inmon. La scelta è motivata da diversi fattori:

- **Scala del progetto**: l'attività ha un volume di dati contenuto (nell'ordine delle migliaia di transazioni) e processi di business ben definiti. L'approccio Kimball, che parte dai singoli processi per costruire data mart indipendenti, è più adatto a contesti di questa dimensione rispetto all'approccio Inmon, che richiede la progettazione di un enterprise data model completo prima di produrre qualsiasi risultato analitico.

- **Tempo di delivery**: Kimball permette un'implementazione incrementale — si parte da un singolo processo (ad esempio le vendite), si costruisce il relativo data mart, e si ottengono risultati utili in tempi brevi. Processi aggiuntivi possono essere integrati successivamente grazie alle dimensioni conformi.

- **Semplicità di interrogazione**: lo Star Schema prodotto dalla metodologia Kimball è intuitivo per gli utenti di business. Le query analitiche richiedono pochi join e seguono un pattern prevedibile (fact table al centro, dimensioni intorno).

In questo progetto sono stati modellati **due processi di business**:
- **Vendite** (FACT_SALES): ogni riga rappresenta un singolo item venduto, con tutte le metriche economiche associate.
- **Acquisti** (FACT_PURCHASES): ogni riga rappresenta un singolo item acquistato, con i dati logistici di arrivo e i costi.

Le dimensioni conformi (Tempo, Prodotto, Piattaforma, Geografia) sono condivise tra i due processi, abilitando analisi *drill-across* che collegano il ciclo di acquisto a quello di vendita.

## 1.4 Architettura complessiva

L'architettura adottata segue un modello a **tre livelli** (layer), ciascuno con un ruolo specifico nella pipeline di trasformazione dei dati:

```
Sorgenti              Layer 1           Layer 2           Layer 3
─────────         ─────────────     ─────────────     ─────────────
Vinted (JSON)  ──►│  STAGING   │──►│    ODS      │──►│    DWH      │
eBay (CSV)     ──►│  (Views)   │   │  (Tabelle   │   │  (Star      │
Manual (CSV)   ──►│            │   │   3NF)      │   │   Schema)   │
PostgreSQL     ──►│  Pulizia,  │   │             │   │             │
CEX (CSV)      ──►│  Casting,  │   │ Integrazione│   │ Dimensioni, │
                  │  Parsing   │   │ Riconciliaz.│   │ Fatti,      │
                  └────────────┘   └─────────────┘   │ Misure      │
                                                     └─────────────┘
```

- **Staging** (Layer 1): viste SQL che leggono i dati grezzi, li puliscono e li normalizzano (casting dei tipi, parsing JSON, standardizzazione dei nomi).
- **ODS — Operational Data Store** (Layer 2): tabelle fisiche in Terza Forma Normale che integrano tutte le sorgenti in uno schema riconciliato unico.
- **DWH — Data Warehouse** (Layer 3): tabelle fisiche organizzate in Star Schema, ottimizzate per le query analitiche.

L'intera pipeline è implementata con **dbt** (data build tool), uno strumento che permette di definire le trasformazioni come modelli SQL versionati in Git, con test automatici, documentazione integrata e gestione delle dipendenze. Il database di destinazione è **DuckDB**, un database analitico embedded particolarmente adatto a scenari di questa scala.

## 1.5 Struttura della relazione

La relazione è organizzata nei seguenti capitoli:

- **Capitolo 2 — Sorgenti dati**: descrive le sorgenti dati utilizzate, i loro formati, i problemi di qualità identificati e le strategie di integrazione adottate.
- **Capitolo 3 — Architettura e scelte tecnologiche**: motiva le scelte architetturali (ELT vs ETL, DuckDB, dbt) e descrive il funzionamento della pipeline.
- **Capitolo 4 — Schema Riconciliato (ODS)**: presenta lo schema in Terza Forma Normale che integra tutte le sorgenti, con il diagramma ER e le decisioni di modellazione.
- **Capitolo 5 — Progettazione concettuale (DFM)**: descrive la progettazione del modello dimensionale secondo la metodologia Kimball: Bus Matrix, analisi dei fatti, identificazione delle misure e delle dimensioni.
- **Capitolo 6 — Schema Logico del Data Warehouse**: presenta lo Star Schema implementato, con i dettagli delle fact table, delle dimensioni e delle scelte progettuali (SCD Type 2, degenerate dimensions, role-playing dimensions).
- **Capitolo 7 — Conclusioni**: riassume il lavoro svolto, i risultati ottenuti e le possibili evoluzioni future.
