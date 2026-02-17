# 6. Schema Logico del Data Warehouse

## 6.1 Dallo schema concettuale all'implementazione

Il Capitolo 5 ha definito il modello dimensionale a livello concettuale: quali fatti modellare, con quale granularità, quali dimensioni e quali misure. Questo capitolo descrive come quel modello è stato tradotto in uno schema fisico (Star Schema) effettivamente implementato nel database DuckDB.

Il passaggio dal concettuale al logico richiede di affrontare una serie di decisioni implementative: come generare le chiavi surrogate, come gestire i join tra fatti e dimensioni, come materializzare le tabelle per garantire performance e correttezza. Queste decisioni sono descritte nelle sezioni seguenti.

## 6.2 Diagramma Star Schema

Lo schema implementato è composto da due stelle che condividono le dimensioni conformi:

```
                              STELLA VENDITE

                         ┌──────────────────┐
                         │   DIM_TEMPO      │
                         │──────────────────│
                         │ date_sk     (PK) │
                         │ full_date        │
                         │ day_of_week      │
                         │ day_name         │
                         │ month_number     │
                         │ month_name       │
                         │ quarter          │
                         │ year             │
                         │ is_weekend       │
                         └────────┬─────────┘
                                  │
     ┌──────────────────┐         │          ┌──────────────────┐
     │  DIM_PRODOTTO    │         │          │ DIM_PIATTAFORMA  │
     │──────────────────│         │          │──────────────────│
     │ product_sk  (PK) │         │          │ platform_sk (PK) │
     │ product_id       │         │          │ platform_id      │
     │ product_name     │         │          │ platform_name    │
     │ category_id      │         │          │ platform_type    │
     │ category_name    │         │          └────────┬─────────┘
     │ cex_box_id       │         │                   │
     │ cex_exchange_price│  ┌─────┴───────────────────┴──────┐
     │ effective_date   │  │          FACT_SALES             │
     │ expiration_date  │  │─────────────────────────────────│
     │ is_current       │  │ date_sk             (FK→Tempo) │
     └────────┬─────────┘  │ product_sk        (FK→Prodotto)│
              │            │ platform_sk   (FK→Piattaforma) │
              └────────────│ geography_sk   (FK→Geografia)  │
                           │ sale_id             (Hash Key)  │
                           │ sale_item_id        (Hash Key)  │
                           │ customer_id         (Hash Key)  │
                           │ sale_price             (Misura) │
                           │ unit_cost              (Misura) │
                           │ gross_profit           (Misura) │
                           │ fees                   (Misura) │
                           │ packaging_cost         (Misura) │
                           │ sponsorship_cost       (Misura) │
                           │ shipping_cost          (Misura) │
                           │ net_profit             (Misura) │
                           │ quantity               (Misura) │
                           │ days_in_inventory (Semi-addit.) │
                           └─────────────────┬───────────────┘
                                             │
                              ┌──────────────┴─────────────┐
                              │     DIM_GEOGRAFIA          │
                              │────────────────────────────│
                              │ geography_sk   (PK)        │
                              │ country_code               │
                              │ country_name               │
                              │ city                       │
                              │ postal_code                │
                              │ shipping_zone              │
                              └────────────────────────────┘
```

```
                             STELLA ACQUISTI

                   DIM_TEMPO                    DIM_TEMPO
                  (purchase_date)              (arrival_date)
                       │                            │
                       │    ┌───────────────────┐   │
                       └────│  FACT_PURCHASES   │───┘
                            │───────────────────│
     DIM_PRODOTTO ──────────│ purchase_date_sk  │
                            │ arrival_date_sk   │
     DIM_PIATTAFORMA ───────│ product_sk        │
                            │ platform_sk       │
                            │ purchase_id (Hash Key)│
                            │ item_id      (BigInt) │
                            │ order_number (Degenerate)│
                            │ unit_price        │
                            │ quantity          │
                            │ days_to_arrival   │
                            │ arrival_delay     │
                            │ purchase_status   │
                            │ item_status       │
                            └───────────────────┘
```

La prima stella (VENDITE) ha quattro dimensioni e dieci misure. La seconda stella (ACQUISTI) condivide tre delle quattro dimensioni, con la dimensione Tempo utilizzata in modalità role-playing.

## 6.3 Chiavi surrogate

Ogni dimensione utilizza una **chiave surrogata** — un identificativo numerico generato dal Data Warehouse, indipendente dalle chiavi naturali delle sorgenti. Le chiavi surrogate sono fondamentali nello Star Schema per diversi motivi:

- **Indipendenza dalle sorgenti**: se una sorgente cambiasse il formato dei propri identificativi, il DWH non ne sarebbe impattato.
- **Performance**: le chiavi intere sono più efficienti per i join rispetto a chiavi composte o testuali.
- **Supporto SCD Type 2**: un prodotto con due versioni storiche avrà due chiavi surrogate diverse (e quindi due righe nella dimensione) pur mantenendo lo stesso `product_id` naturale.

La strategia di generazione varia per dimensione:
- **DIM_TEMPO**: la chiave surrogata è il formato YYYYMMDD della data (es. 20250315), generata algoritmicamente. È l'unica chiave surrogata con significato intrinseco.
- **DIM_PRODOTTO, DIM_PIATTAFORMA**: chiave sequenziale generata con `ROW_NUMBER()`, assegnata in ordine di creazione.
- **DIM_GEOGRAFIA**: chiave sequenziale, con il valore speciale −1 riservato al record sentinella.

Nelle fact table, le **chiavi esterne** puntano alle chiavi surrogate delle dimensioni. Il join tra fatto e dimensione avviene sempre sulla chiave surrogata, garantendo che la riga della dimensione recuperata sia quella corretta per il contesto temporale dell'evento (particolarmente rilevante quando SCD Type 2 sarà attivo).

## 6.4 Le dimensioni nel dettaglio

### DIM_TEMPO — Il calendario generato

La dimensione tempo è un calendario completo generato dalla pipeline, senza dipendenze da sorgenti esterne. Copre il periodo 2020–2027, producendo 2.922 righe — una per ogni giorno. I suoi attributi sono interamente calcolati dalle funzioni di calendario del database: il giorno della settimana, il nome del mese, il trimestre, l'anno, e il flag di fine settimana.

L'approccio di pre-generare tutte le date, anziché estrarre solo quelle effettivamente presenti nelle transazioni, ha un vantaggio analitico importante: permette di identificare i **giorni senza transazioni**. Se si analizzassero solo le date con vendite, un lunedì festivo senza vendite semplicemente non apparirebbe nei risultati, nascondendo un'informazione rilevante.

### DIM_PRODOTTO — Denormalizzazione e storicizzazione

La dimensione prodotto raccoglie in un'unica tabella denormalizzata le informazioni che nell'ODS sono distribuite su due tabelle (Product e Category). Ogni riga rappresenta un prodotto con il nome della categoria incluso direttamente, il codice a barre CEX e l'ultimo prezzo di permuta CEX disponibile.

La predisposizione SCD Type 2 (colonne `effective_date`, `expiration_date`, `is_current`) permette, se attivata, di tracciare nel tempo le variazioni degli attributi del prodotto — in particolare le variazioni dei prezzi CEX di riferimento. Nella configurazione attuale, il meccanismo non è attivo e tutte le righe hanno `is_current = true`.

La dimensione contiene circa **960 prodotti** nella configurazione iniziale, con una crescita prevista di alcune decine al mese.

### DIM_PIATTAFORMA — Piccola e stabile

Con circa 6 righe, la dimensione piattaforma è la più piccola. Ogni riga descrive un canale di compravendita con il suo tipo commerciale (MARKETPLACE per i marketplace online, DIRECT per gli acquisti diretti, STORE per i punti vendita fisici).

### DIM_GEOGRAFIA — Con record sentinella

La dimensione geografica contiene i paesi di destinazione delle spedizioni (~30 righe), classificati per zona di spedizione. Il record sentinella (geography_sk = −1) permette di gestire le vendite senza destinazione nota: nella fact table, queste vendite puntano al sentinella anziché avere una chiave esterna NULL, semplificando le query aggregate.

## 6.5 Le fact table nel dettaglio

### FACT_SALES — Il ciclo economico della vendita

La fact table delle vendite è la tabella più ricca dello schema, con 4 chiavi esterne verso le dimensioni, 3 degenerate dimensions e 10 misure.

> **Nota implementativa:** Le tre degenerate dimensions (`sale_id`, `sale_item_id`, `customer_id`) sono implementate come **Hash Key (VARCHAR)**, ereditando la struttura definita nell'ODS per garantire l'univocità tra le diverse sorgenti (Vinted ed eBay).

Il processo di costruzione di ogni riga è concettualmente il seguente:

1. Si parte da una riga `sale_item` dell'ODS (un item venduto).
2. Si risale alla vendita (`sale`) per ottenere i costi di testata (commissioni, packaging, sponsorizzazione).
3. Si risale al `purchase_item` corrispondente (tramite `item_id`) per ottenere il costo di acquisto.
4. Si risale al `purchase` per ottenere la data di acquisto (necessaria per calcolare i giorni di giacenza).
5. Si accede alla spedizione (`shipping`) per ottenere il costo e la destinazione.
6. Tutti questi dati vengono aggregati in una singola riga con la formula di profitto netto.

Il passaggio più delicato è il **punto 2**: i costi di testata (commissioni, packaging, sponsorizzazione, spedizione) sono attributi della vendita nel suo complesso, ma la fact table ha granularità item. Questi costi vengono quindi divisi equamente tra tutti gli item della stessa vendita, come discusso nel Capitolo 5.

Le chiavi esterne verso le dimensioni vengono risolte tramite join con le tabelle dimensionali: il `product_id` dell'item viene tradotto nella chiave surrogata `product_sk` tramite join con DIM_PRODOTTO (filtrando per `is_current = true`), la data di vendita viene convertita nel formato YYYYMMDD per ottenere `date_sk`, e così via.

### FACT_PURCHASES — Il ciclo logistico dell'acquisto

La fact table degli acquisti è strutturalmente più semplice: 3 chiavi dimensionali (Tempo è usata due volte, in role-playing), 3 degenerate dimensions e 5 misure tra additive e semi-additive.

Ogni riga rappresenta un item acquistato, con il prezzo pagato, le date di acquisto e arrivo, i giorni impiegati per la consegna e l'eventuale ritardo. Gli attributi di stato (`purchase_status`, `item_status`) permettono di filtrare le analisi per stato dell'ordine: ad esempio, escludere gli ordini cancellati dalle statistiche sulle performance fornitori.

La presenza del role-playing sulla dimensione tempo abilita analisi temporali su due assi diversi: si possono aggregare gli acquisti per data di ordine (per analizzare i volumi di approvvigionamento) o per data di arrivo (per analizzare i flussi in ingresso al magazzino).

## 6.6 Confronto ODS vs DWH

Per sintetizzare le differenze tra i due layer, è utile un confronto diretto:

| Aspetto | ODS (Layer 2) | DWH (Layer 3) |
|---------|---------------|----------------|
| **Schema** | Terza Forma Normale (3NF) | Star Schema (denormalizzato) |
| **Tabelle** | 11 | 6 (4 dimensioni + 2 fatti) |
| **Chiavi** | Hash MD5 (Multi-sorgente) + Naturali | Surrogate (generate) |
| **Ridondanza** | Assente (normalizzato) | Presente (denormalizzato) |
| **Join per query tipo** | 4–6 tabelle | 2–4 tabelle |
| **Ottimizzazione** | Integrità dei dati | Performance delle query |
| **Utilizzo** | Fonte per il DWH | Analisi e reporting |

L'ODS serve come base stabile, normalizzata e verificabile da cui il DWH deriva le sue tabelle denormalizzate. Modificare i dati a monte (nell'ODS) si propaga automaticamente al DWH tramite la pipeline dbt.

## 6.7 Cardinalità e volumi

Una stima dei volumi attesi per le tabelle del DWH:

| Tabella | Righe iniziali | Crescita stimata |
|---------|---------------|------------------|
| DIM_TEMPO | 2.922 | Stabile (pre-generata) |
| DIM_PRODOTTO | ~960 | +20–50 / mese |
| DIM_PIATTAFORMA | 6 | Molto rara |
| DIM_GEOGRAFIA | ~30 | Molto rara |
| FACT_SALES | ~3.000 | +200–400 / mese |
| FACT_PURCHASES | ~3.000 | +100–200 / mese |

Con questi volumi, le query analitiche si eseguono in pochi millisecondi. DuckDB, con la sua architettura colonnare e l'esecuzione vettorizzata, è ampiamente sovradimensionato per questa scala — il che è un vantaggio: lascia margine per una crescita significativa dell'attività senza richiedere migrazione a infrastrutture più complesse.
