# Stima del Carico di Lavoro (Workload)

In questa sezione viene definito il **carico di lavoro analitico** (Workload) previsto per il Data Warehouse. Questa stima, elaborata preliminarmente alla fase di modellazione, ha l'obiettivo di identificare le tipologie di analisi, le frequenze di esecuzione e i profili di utenza che il sistema dovrà supportare.

La corretta definizione del workload è fondamentale per guidare le scelte progettuali, in particolare per la definizione della granularità dei fatti e la progettazione delle aggregazioni.

## 1. Profili di Utenza

Sono stati identificati tre principali profili di utilizzo del sistema:

| Profilo | Descrizione | Tipologia di Accesso | Frequenza |
| :--- | :--- | :--- | :--- |
| **Management** | Titolare dell'attività | Dashboard riepilogative (KPI) | Giornaliera / Settimanale |
| **Analista Commerciale** | Responsabile vendite/acquisti | Report dettagliati e analisi OLAP (Slice & Dice) | Ad-hoc / Settimanale |
| **Data Engineer** | Responsabile tecnico | Query di controllo qualità e monitoraggio ETL | Giornaliera (Automatica) |

## 2. Volumi di Dati Stimati

*   **Frequenza di Aggiornamento**: Batch giornaliero (notturno).
*   **Orizzonte Temporale**: 5 anni (2020-2025).
*   **Volumi previsti (a regime)**:
    *   Fatti Vendite: ~5.000 righe/anno.
    *   Fatti Acquisti: ~4.000 righe/anno.
    *   Dimensioni: Bassa cardinalità (< 100 righe per Piattaforma/Geografia, ~1.000 Prodotti).

## 3. Matrice delle Analisi Previste

Di seguito sono dettagliate le analisi prioritarie richieste al sistema, mappate sui processi di business (Fatti) e le prospettive di analisi (Dimensioni).

| ID | Descrizione Analisi | Processo (Fatto) | Dimensioni Coinvolte | Metriche Chiave | Priorità |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **A01** | **Analisi della Redditività**<br>Monitoraggio del margine netto per categoria di prodotto e canale di vendita. | Vendite | Tempo, Prodotto, Piattaforma | *Net Profit*, *ROI*, *Margin %* | Alta |
| **A02** | **Rotazione del Magazzino**<br>Analisi dei tempi di giacenza media per individuare prodotti a bassa rotazione (slow movers). | Vendite + Acquisti (Drill-across) | Tempo, Prodotto | *Avg Days in Inventory*, *Sell-through Rate* | Alta |
| **A03** | **Performance Piattaforme**<br>Confronto tra i canali di vendita (Vinted vs eBay) per valutare volumi e costi di commissione. | Vendite | Tempo, Piattaforma | *Total Sales*, *Fees Impact*, *# Transazioni* | Alta |
| **A04** | **Analisi Stagionalità**<br>Identificazione dei trend di vendita mensili/trimestrali per pianificare gli acquisti. | Vendite | Tempo (Mese, Trimestre) | *Sales Trend*, *YoY Growth* | Media |
| **A05** | **Analisi Acquisti & Fornitori**<br>Monitoraggio dei prezzi di acquisto e dei tempi di arrivo della merce. | Acquisti | Tempo, Piattaforma, Prodotto | *Unit Cost Avg*, *Arrival Delay* | Media |
| **A06** | **Analisi Geografica Spedizioni**<br>Distribuzione delle vendite per paese di destinazione e zona logistica. | Vendite | Tempo, Geografia | *Sales by Country*, *Shipping Cost* | Bassa |
| **A07** | **Competitività Prezzi**<br>Confronto tra i propri prezzi di vendita e i listini di riferimento (CEX). | Vendite | Prodotto | *Price Variance (vs CEX)* | Bassa |

## 4. Query Rappresentative (Workload Core)

Per validare il modello dimensionale, sono state identificate alcune query "tipo" che il sistema deve essere in grado di risolvere efficientemente:

1.  **Top Products**: "Quali sono i 10 prodotti che hanno generato il maggior profitto netto nell'ultimo trimestre?"
2.  **Platform Comparison**: "Confrontare il margine percentuale medio di Vinted rispetto a eBay per l'anno corrente."
3.  **Inventory Aging**: "Qual è la giacenza media dei prodotti venduti nel mese corrente, suddivisa per categoria?"
4.  **Cost Breakdown**: "Quanto incidono le commissioni e le spedizioni sul fatturato totale per ciascuna piattaforma?"

Questa stima del carico di lavoro conferma la necessità di un **modello a stella (Star Schema)** con granularità a livello di singola transazione (item), per garantire la massima flessibilità nell'aggregazione dei dati lungo tutte le dimensioni richieste.
