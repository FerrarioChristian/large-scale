# 2. Sorgenti Dati

## 2.1 Panoramica

Il Data Warehouse integra dati provenienti da **cinque sorgenti principali**, ciascuna con un formato, una struttura e un livello di qualità diversi. Questa eterogeneità è una delle sfide centrali del progetto: le stesse informazioni (vendite, acquisti, prodotti) sono rappresentate in modi molto diversi a seconda della piattaforma di provenienza.

Le sorgenti si dividono in due categorie logiche:

- **Sorgenti transazionali**: contengono i dati delle operazioni di compravendita. Sono tre — Vinted, eBay e Manual — e ciascuna copre un sottoinsieme diverso dei processi di business.
- **Sorgenti di riferimento**: forniscono dati anagrafici e di contesto. Il database PostgreSQL operativo contiene le anagrafiche (prodotti, categorie, piattaforme, clienti), mentre i dati CEX forniscono prezzi di mercato per il benchmarking.

| Sorgente | Tipo | Formato | Dati forniti |
|----------|------|---------|-------------|
| Vinted | Transazionale | JSON | Vendite e acquisti |
| eBay | Transazionale | CSV | Solo vendite |
| Manual | Transazionale | CSV | Solo acquisti |
| PostgreSQL | Anagrafica | Database relazionale | Prodotti, categorie, piattaforme, clienti |
| CEX | Riferimento | CSV | Prezzi di mercato |

Un aspetto importante da notare è la **complementarità** delle sorgenti transazionali: Vinted fornisce sia vendite che acquisti, eBay fornisce solo le vendite, e il canale Manual fornisce solo gli acquisti. Questo significa che ciascun processo di business (vendite e acquisti) è alimentato da più sorgenti che devono essere integrate in uno schema unificato.

## 2.2 Sorgenti transazionali

### 2.2.1 Vinted (JSON)

Vinted è il canale principale dell'attività, sia per volume di transazioni che per varietà di dati. I dati vengono esportati dal sistema gestionale in formato JSON, in due file distinti: uno per le vendite (`sales.json`) e uno per gli acquisti (`purchases.json`).

La particolarità principale di questa sorgente è la **struttura annidata**: ogni transazione contiene al suo interno un array JSON di items. Una singola vendita, ad esempio, può includere più prodotti, ciascuno con il proprio prezzo e i propri riferimenti. Questa struttura, comoda per il gestionale, rappresenta una sfida per il Data Warehouse perché richiede un'operazione di "esplosione" (unnest) per portare i dati alla granularità corretta: una riga per ogni item venduto o acquistato.

Le vendite Vinted sono ricche di informazioni: oltre ai dati economici (prezzo di vendita, commissioni, costi di packaging e sponsorizzazione), includono i dati di spedizione (destinazione, tracking, data di consegna) e l'identificativo del cliente compratore. Gli acquisti, analogamente, contengono il prezzo pagato, lo stato dell'ordine, le date di arrivo previste ed effettive, e il dettaglio degli item acquistati con i relativi costi unitari.

Un aspetto interessante è che Vinted fornisce anche il `transaction_id` — l'identificativo della transazione nel sistema Vinted — che viene utilizzato come `order_number` nello schema riconciliato, garantendo la tracciabilità con la piattaforma di origine.

### 2.2.2 eBay (CSV)

I dati eBay provengono dal database PostgreSQL operativo e sono esportati in formato CSV. A differenza di Vinted, per eBay sono disponibili **solo i dati di vendita**, articolati in tre file separati che rispecchiano la normalizzazione del database di origine:

- **sales.csv**: le transazioni di vendita (testata), con i dati economici e il riferimento al cliente.
- **sale_items.csv**: il dettaglio degli articoli venduti, con il prezzo di vendita per singolo item e il collegamento all'item fisico in magazzino (`product_item_id`).
- **shipping.csv**: i dati di spedizione, in relazione 1:1 con le vendite.

Questa struttura già normalizzata è un vantaggio rispetto a Vinted: i dati non richiedono esplosione di array JSON, ma arrivano già nella granularità giusta. Tuttavia, la separazione in tre file richiede comunque un lavoro di ricomposizione tramite join.

Un problema specifico di eBay riguarda la **destinazione di spedizione**: il campo `destination` non è standardizzato e può contenere sia codici ISO a due lettere ("IT", "FR") sia nomi di paesi per esteso ("Italia", "Francia"), rendendo necessaria una fase di normalizzazione geografica.

### 2.2.3 Manual/Direct (CSV)

Il canale Manual copre gli acquisti effettuati tramite canali diretti — Subito, Wallapop, acquisti in persona e altre piattaforme minori. Come per eBay, i dati provengono dal database PostgreSQL e sono esportati in CSV, ma in questo caso sono disponibili **solo i dati di acquisto**, in due file:

- **purchases.csv**: gli ordini di acquisto, con date, importi, tracking e stato dell'ordine.
- **purchase_items.csv**: il dettaglio degli articoli acquistati, con il prezzo unitario e lo stato dell'item (INCOMING, AVAILABLE, SOLD).

La varietà delle piattaforme di acquisto (Subito, Wallapop, In Persona, CEX, Weloco, Le Magliettine, ecc.) si riflette nella diversità dei nomi piattaforma, che devono essere riconciliati con l'anagrafica centralizzata.

### 2.2.4 Tracciabilità degli item

Un aspetto che accomuna tutte le sorgenti transazionali è il concetto di **item fisico**: ogni articolo in magazzino ha un identificativo univoco (`product_item_id` o `item_id`) che lo distingue da altri esemplari dello stesso prodotto. Questo identificativo è la chiave che collega il ciclo di acquisto a quello di vendita: lo stesso item che compare in un ordine di acquisto apparirà, una volta venduto, nel dettaglio di una vendita. 

Questa tracciabilità è fondamentale per calcolare metriche come il **profitto per singolo item** (prezzo di vendita meno costo di acquisto) e i **giorni di giacenza in magazzino** (differenza tra data di vendita e data di acquisto).

## 2.3 Sorgenti di riferimento

### 2.3.1 PostgreSQL operativo

Il database PostgreSQL del sistema gestionale contiene le **anagrafiche** dell'attività. DuckDB è in grado di connettersi direttamente a PostgreSQL tramite l'estensione `postgres_scanner`, leggendo i dati in tempo reale senza necessità di esportazione. Le tabelle utilizzate sono:

- **Platform**: l'elenco delle piattaforme di compravendita, con il tipo (MARKETPLACE, DIRECT, STORE).
- **Category**: le categorie merceologiche (Videogiochi, Controller, Console, Tastiere, ecc.).
- **ProductModel**: l'anagrafica dei prodotti, con il collegamento alla categoria e l'eventuale codice a barre CEX.

Queste tabelle fungono da **master data**: sono la fonte di verità per le anagrafiche e vengono utilizzate nel layer ODS per risolvere le chiavi esterne delle transazioni.

Per quanto riguarda i **clienti**, questi non vengono letti da PostgreSQL ma sono **estratti direttamente dalle transazioni di vendita**: il buyer delle vendite Vinted e il customer delle vendite eBay vengono raccolti e deduplicati nel layer ODS. Questa scelta garantisce che il Data Warehouse contenga tutti i clienti effettivamente coinvolti nelle transazioni, anche quelli che potrebbero non essere ancora presenti nel database operativo.

### 2.3.2 CEX (CSV)

CEX è una catena internazionale di acquisto e vendita di prodotti usati, i cui prezzi pubblici sono disponibili online. Attraverso uno scraping periodico del sito, vengono raccolti i listini prezzi in formato CSV:

- **products.csv**: il catalogo dei prodotti CEX, con i prezzi di ritiro (cash e permuta) e di vendita.
- **price_history.csv**: lo storico delle variazioni di prezzo, utile per analisi di trend.

Questi dati non alimentano le transazioni, ma servono come **benchmark di mercato**: confrontando i prezzi di vendita dell'attività con i listini CEX si può valutare la competitività dei propri prezzi e identificare opportunità di profitto. Il collegamento tra i prodotti dell'attività e quelli CEX avviene tramite il codice a barre (`cex_box_id`), presente sia nell'anagrafica prodotti che nei listini CEX.

### 2.3.3 Seed: codici paese

Oltre alle sorgenti dati, il progetto utilizza un file **seed** — un piccolo dataset statico gestito direttamente in dbt — contenente la mappatura tra codici ISO dei paesi, nomi completi e zone di spedizione (NAZIONALE, EU, EXTRA_EU). Questo seed viene utilizzato per arricchire i dati geografici estratti dalle spedizioni, associando a ciascun codice paese la zona di appartenenza per l'analisi dei costi di spedizione.

## 2.4 Problemi di qualità e strategie di integrazione

L'integrazione di sorgenti così eterogenee presenta diverse sfide. I principali problemi identificati e le relative strategie risolutive sono:

**Formati diversi per gli stessi dati.** La stessa informazione — ad esempio una vendita — è rappresentata come oggetto JSON annidato in Vinted e come combinazione di righe CSV normalizzate in eBay. La strategia è stata quella di uniformare tutto nel layer di staging, portando i dati a una struttura tabulare omogenea prima dell'integrazione.

**Destinazioni di spedizione non standardizzate.** eBay utilizza talvolta nomi di paesi per esteso ("Italia", "Francia") anziché codici ISO. Per risolvere il problema, è stato implementato un join case-insensitive con il seed dei codici paese, che mappa sia codici ISO che nomi per esteso al codice standardizzato.

**Strutture JSON annidate.** Gli items nelle transazioni Vinted sono annidati come array all'interno dell'oggetto transazione. L'esplosione di questi array — necessaria per raggiungere la granularità "un item per riga" — è stata gestita nel layer di staging tramite le funzioni native di DuckDB per il parsing JSON (`unnest`, `json_extract`).

**Assenza di dati incrociati.** Non tutte le sorgenti forniscono tutti i tipi di dati: eBay fornisce solo vendite e Manual solo acquisti. Inoltre, nessuna sorgente di acquisto fornisce il paese del fornitore, rendendo impossibile una dimensione geografica per gli acquisti. Questo limite è stato accettato e documentato come vincolo del modello.

**Clienti senza anagrafica centralizzata.** I clienti provengono dalle transazioni (il buyer su Vinted, il customer su eBay), ma le informazioni disponibili si limitano a un identificativo e, talvolta, a uno username. Per questa ragione, nel modello dimensionale il cliente è stato gestito come **degenerate dimension** (un semplice identificativo nella fact table) anziché come dimensione separata con attributi descrittivi.

## 2.5 Riepilogo delle sorgenti per processo

Per sintetizzare il flusso dei dati verso i due processi di business modellati nel Data Warehouse:

**Processo VENDITE** — alimentato da:
- Vinted `sales.json` (vendite con items annidati, spedizione inclusa)
- eBay `sales.csv` + `sale_items.csv` + `shipping.csv` (vendite normalizzate)

**Processo ACQUISTI** — alimentato da:
- Vinted `purchases.json` (acquisti con items annidati)
- Manual `purchases.csv` + `purchase_items.csv` (acquisti normalizzati)

**Anagrafiche** — condivise tra i due processi:
- PostgreSQL: prodotti, categorie, piattaforme, clienti
- CEX: prezzi di riferimento
- Seed: mappatura codici paese e zone di spedizione
