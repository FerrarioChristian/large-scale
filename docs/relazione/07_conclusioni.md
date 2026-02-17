# 7. Conclusioni

## 7.1 Sintesi del lavoro svolto

Il progetto ha portato alla progettazione e all'implementazione di un Data Warehouse completo per un'attività di compravendita di videogiochi usati. Partendo da cinque sorgenti dati eterogenee — file JSON, CSV e un database PostgreSQL operativo — è stato costruito un sistema che integra, trasforma e organizza i dati in un modello analitico pronto all'uso.

Il percorso ha attraversato tutte le fasi classiche della costruzione di un Data Warehouse:

1. **Analisi delle sorgenti**: sono state studiate le strutture, i formati e le problematiche di qualità delle cinque sorgenti, identificando le sfide di integrazione (parsing JSON, standardizzazione geografica, tracciabilità degli item).

2. **Definizione dell'architettura**: è stata scelta un'architettura ELT a tre livelli (Staging → ODS → DWH) implementata con DuckDB e dbt, motivando le scelte tecnologiche in funzione della scala del progetto e dei requisiti di manutenibilità.

3. **Costruzione dello schema riconciliato**: le sorgenti sono state integrate in uno schema ODS in Terza Forma Normale composto da 11 tabelle, con vincoli di integrità referenziale e caricamento incrementale.

4. **Progettazione del modello dimensionale**: seguendo la metodologia Kimball, sono stati identificati due processi di business (vendite e acquisti), quattro dimensioni conformi e le relative misure, producendo una Bus Matrix e un modello concettuale completo.

5. **Implementazione dello Star Schema**: il modello concettuale è stato tradotto in sei tabelle fisiche (quattro dimensioni e due fact table) con chiavi surrogate, misure calcolate e meccanismi di caricamento incrementale.

Il risultato è una pipeline funzionante composta da 32 modelli dbt, che trasforma i dati grezzi in uno Star Schema interrogabile in pochi millisecondi.

## 7.2 Risultati ottenuti

Il Data Warehouse implementato risponde concretamente alle domande di business identificate in fase di analisi:

- **Profittabilità per prodotto e piattaforma**: grazie alla formula di profitto netto con allocazione proporzionale dei costi, è possibile determinare il margine effettivo di ogni singolo item venduto, aggregabile per categoria, piattaforma o periodo.

- **Performance dei canali di vendita**: la dimensione piattaforma conforme permette di confrontare volumi, ricavi e margini tra Vinted, eBay e gli altri canali, evidenziando dove concentrare gli sforzi.

- **Rotazione del magazzino**: la misura `days_in_inventory`, calcolata dalla differenza tra data di vendita e data di acquisto, permette di identificare le categorie a lento movimento e ottimizzare l'approvvigionamento.

- **Analisi temporali**: la dimensione tempo pre-generata, con la sua gerarchia anno-trimestre-mese-giorno, abilita analisi di stagionalità e trend year-over-year.

- **Competitività dei prezzi**: l'integrazione dei listini CEX nella dimensione prodotto permette il confronto diretto tra i prezzi di vendita dell'attività e quelli di mercato.

- **Ciclo completo acquisto-vendita**: le dimensioni conformi tra le due fact table abilitano analisi drill-across che collegano il costo di approvvigionamento al ricavo di vendita per lo stesso prodotto.

## 7.3 Limitazioni

Il progetto presenta alcune limitazioni, in parte derivanti dalla natura delle sorgenti dati e in parte da scelte di semplificazione:

**Dimensione cliente come degenerate dimension.** I dati disponibili sui clienti si limitano a un identificativo numerico e, talvolta, a uno username. L'assenza di attributi descrittivi (segmento, area geografica, storico acquisti) non giustifica una dimensione separata. Qualora in futuro si rendessero disponibili dati anagrafici più ricchi, sarebbe possibile introdurre una dimensione cliente completa.

**Assenza di geografia per gli acquisti.** Nessuna sorgente di acquisto fornisce il paese del fornitore. Di conseguenza, la dimensione geografica è utilizzata solo per le vendite. Questa è una limitazione intrinseca dei dati disponibili.

**SCD Type 2 predisposto ma non attivo.** La dimensione prodotto è strutturalmente preparata per gestire variazioni storiche (con le colonne `effective_date`, `expiration_date`, `is_current`), ma il meccanismo non è attivamente gestito. Attualmente tutte le righe hanno `is_current = true`. L'attivazione richiederebbe l'integrazione con dbt snapshots per rilevare automaticamente le variazioni.

**Allocazione uniforme dei costi.** I costi di testata (commissioni, packaging, sponsorizzazione, spedizione) vengono divisi equamente tra gli item di una vendita, anziché proporzionalmente al valore di ciascun item. Questa semplificazione è accettabile per la scala attuale ma potrebbe essere raffinata.

**Flag festività statico.** La dimensione tempo include un campo `is_holiday` predisposto ma sempre impostato a `false`, in assenza di un seed con il calendario delle festività italiane.

## 7.4 Possibili sviluppi futuri

Il Data Warehouse è stato progettato per essere estensibile. Tra le evoluzioni possibili:

- **Attivazione SCD Type 2**: integrare dbt snapshots per rilevare automaticamente le variazioni dei prezzi CEX e storicizzare le versioni dei prodotti, abilitando analisi come "qual era il prezzo di mercato quando abbiamo venduto questo articolo?".

- **Nuovi processi di business**: la Bus Matrix potrebbe essere estesa con fact table aggiuntive, ad esempio per la gestione dei resi o per il monitoraggio del magazzino (snapshot periodico della giacenza).

- **Arricchimento del cliente**: qualora l'applicativo gestionale venisse esteso con la raccolta di dati anagrafici dei clienti (indirizzo, preferenze, segmento), si potrebbe introdurre una dimensione cliente completa con analisi RFM (Recency, Frequency, Monetary).

- **Dashboard di Business Intelligence**: collegare il Data Warehouse a uno strumento di visualizzazione (Metabase, Superset o Tableau) per rendere le analisi accessibili tramite dashboard interattive, senza richiedere competenze SQL.

- **Automazione del refresh**: schedulare l'esecuzione periodica della pipeline dbt (ad esempio con cron o un orchestratore) per mantenere il Data Warehouse aggiornato automaticamente con i dati più recenti.

## 7.5 Considerazioni finali

Il progetto ha dimostrato come sia possibile, anche in un contesto di piccola scala, applicare con rigore le metodologie consolidate del Data Warehousing — la metodologia Kimball, lo Star Schema, le dimensioni conformi, il caricamento incrementale — ottenendo un sistema che non è un esercizio accademico ma uno strumento operativo effettivamente utilizzabile per prendere decisioni di business informate.

La scelta dello stack tecnologico — DuckDB come database embedded e dbt come framework di trasformazione — si è rivelata particolarmente adatta al contesto: ha permesso di costruire una pipeline completa e robusta senza la complessità infrastrutturale di soluzioni enterprise, mantenendo al contempo la possibilità di migrare a piattaforme cloud qualora i volumi dovessero crescere significativamente.

Il risultato più significativo, al di là della pipeline tecnica, è la capacità di rispondere a domande che prima richiedevano ore di consultazione manuale — "Quanto ho guadagnato su eBay questo mese?", "Quale categoria ha la rotazione più rapida?", "Sto vendendo sotto il prezzo di mercato?" — con query SQL eseguibili in millisecondi su un modello dati progettato esattamente per questo scopo.
