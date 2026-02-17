# Stima del Carico di Lavoro Analitico

Prima di procedere con la progettazione fisica del Data Warehouse, è stata effettuata una stima del carico di lavoro analitico (Workload) per definire i requisiti di utilizzo del sistema. Questa analisi preliminare ha permesso di identificare chi utilizzerà il dato, con quale frequenza e per rispondere a quali domande di business, guidando così le scelte architetturali verso un modello dimensionale flessibile e performante.

## Utenti e Modalità di Accesso

L'utenza del sistema è stata segmentata in tre profili principali, ciascuno con esigenze specifiche.
Il livello **Manageriale** (titolare dell'attività) necessita di una visione d'insieme ad alto livello, consultando dashboard riepilogative con frequenza giornaliera o settimanale per monitorare i principali KPI economici (fatturato, utile netto).
A un livello più operativo troviamo l'**Analista Commerciale** (responsabile vendite/acquisti), che richiede un'interazione molto più profonda con il dato: questo profilo esegue analisi "slice & dice", esplorando i dati in dettaglio per individuare trend specifici, anomalie o opportunità commercial (es. quali prodotti vendono meglio su Vinted rispetto a eBay).
Infine, il profilo tecnico (**Data Engineer**) interagisce con il sistema principalmente tramite query automatiche di controllo qualità e monitoraggio delle pipeline ETL, per garantire la consistenza del dato.

## Volumi e Frequenza di Aggiornamento

Il sistema è dimensionato per gestire un orizzonte temporale storico di circa **5 anni** (2020-2025). Sebbene i volumi assoluti siano contenuti — si stima un regime di circa **5.000 righe/anno** per le vendite e **4.000 righe/anno** per gli acquisti — la complessità risiede nella granularità richiesta (singola transazione/item) e nella necessità di storicizzare le variazioni delle dimensioni (prodotti e clienti) nel tempo. L'aggiornamento dei dati è previsto in modalità **batch giornaliero**, tipicamente eseguito in orario notturno per rendere disponibili i dati aggiornati all'inizio della giornata lavorativa successiva.

## Requisiti di Analisi

Le analisi richieste al Data Warehouse coprono diverse aree critiche del business, che hanno determinato la necessità di un modello dati riccamente connesso:

**Analisi della Redditività e Margini**
L'obiettivo prioritario è il monitoraggio puntuale del **margine netto**. A differenza dei sistemi gestionali tradizionali che spesso si limitano al fatturato, il Data Warehouse deve calcolare il profitto esatto per ogni vendita, sottraendo i costi specifici (prezzo d'acquisto) e i costi ripartiti (commissioni piattaforma, spedizione, packaging). È richiesto di poter analizzare questa redditività aggregandola per Categoria di prodotto, Canale di vendita e Periodo temporale.

**Efficienza Operativa e Rotazione Magazzino**
Un secondo filone di analisi riguarda la gestione dello stock. Il sistema deve permettere di calcolare i **tempi medi di giacenza** (Inventory Aging) per individuare i prodotti a bassa rotazione ("slow movers") che bloccano capitale. Questo richiede la capacità di collegare (drill-across) il ciclo degli acquisti con quello delle vendite per ogni singolo item.

**Confronto Piattaforme e Strategia**
Essendo un'attività multi-canale, è fondamentale confrontare le performance delle diverse piattaforme (es. Vinted vs eBay). L'analisi deve evidenziare non solo dove si vende di più in termini di volume, ma anche dove i costi accessori (commissioni e spedizioni) incidono maggiormente sul margine finale.

**Stagionalità e Trend**
Infine, il sistema deve supportare analisi temporali per identificare trend stagionali (es. picchi natalizi) e pianificare gli approvvigionamenti in anticipo, confrontando le performance dell'anno corrente con quelle degli anni precedenti (Year-over-Year).

**Benchmarking Competitivo (CEX)**
Un requisito strategico avanzato è la capacità di confrontare i propri prezzi di vendita con quelli di mercato. Utilizzando i listini di CEX (principale catena di riferimento per l'usato) come benchmark, il sistema deve poter calcolare lo scostamento percentuale tra il prezzo effettivamente applicato e il "prezzo di mercato" corrente. Questo permette di identificare sia le opportunità di arbitraggio (prodotti acquistati nettamente sotto il valore di mercato) sia eventuali strategie di pricing non competitive che rallentano le vendite.

## Query Rappresentative

Per validare la completezza del modello durante la fase di design, sono state formulate alcune "domande tipo" che il Data Warehouse deve essere in grado di risolvere in modo diretto ed efficiente:

*   "Quali sono i 10 prodotti che hanno generato il maggior profitto netto reale nell'ultimo trimestre, al netto di tutte le spese?"
*   "Qual è la giacenza media attuale dei prodotti divisi per categoria, e come si confronta con quella dell'anno scorso?"
*   "Quanto incidono le commissioni di vendita sul fatturato totale di Vinted rispetto a quelle di eBay?"
*   "Qual è il segmento di prodotti con il più alto tasso di invenduto negli ultimi 6 mesi?"
*   "Qual è lo scostamento medio percentuale tra i nostri prezzi di vendita e il prezzo di listino CEX per la categoria 'PS5 Software' nell'ultimo mese?"
