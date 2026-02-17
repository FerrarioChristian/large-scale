# 4. Schema Riconciliato (ODS)

## 4.1 Il ruolo dello schema riconciliato

Prima di poter costruire il modello dimensionale del Data Warehouse, è necessario integrare le diverse sorgenti in un unico schema coerente. Questo è il compito dell'**Operational Data Store** (ODS): uno strato intermedio che riconcilia le differenze tra le sorgenti — formati, naming, granularità — e produce uno schema relazionale normalizzato in Terza Forma Normale (3NF).

L'ODS non è il Data Warehouse: non è ottimizzato per le query analitiche e mantiene la struttura normalizzata tipica di un database operativo. Il suo valore sta nell'essere un **punto di integrazione unico**: tutte le sorgenti confluiscono qui, e tutti i livelli successivi (dimensioni e fatti del DWH) si alimentano da qui. Questo disaccoppiamento ha un vantaggio pratico significativo: se in futuro si aggiungesse una nuova sorgente dati (ad esempio un nuovo marketplace), sarebbe sufficiente creare i modelli di staging per la nuova sorgente e aggiornare i modelli ODS con una nuova clausola UNION, senza toccare il layer DWH.

## 4.2 Le tabelle dello schema

Lo schema ODS è composto da **11 tabelle** che possono essere raggruppate in quattro aree funzionali:

### Anagrafiche

Le tabelle anagrafiche contengono i dati di riferimento dell'attività, relativamente stabili nel tempo.

**Platform** rappresenta i canali di compravendita — Vinted, eBay, CEX, Diretto, Weloco, Le Magliettine — con la classificazione del tipo (MARKETPLACE, DIRECT, STORE). È alimentata direttamente dal database PostgreSQL operativo.

**Category** contiene le categorie merceologiche dei prodotti: Videogiochi, Controller, Console, Tastiere e simili. Anch'essa proviene da PostgreSQL.

**Product** è l'anagrafica dei prodotti (modelli), con il nome, il riferimento alla categoria e l'eventuale codice a barre CEX (`cex_box_id`) che permette il collegamento con i listini prezzi di mercato. Ha origine nel PostgreSQL operativo.

**Customer** raccoglie i dati dei clienti acquirenti. A differenza delle altre anagrafiche, i clienti non provengono direttamente da PostgreSQL ma vengono **estratti dalle transazioni di vendita**: il buyer delle vendite Vinted e il customer delle vendite eBay. Questa scelta è necessaria perché il Data Warehouse deve tracciare anche clienti che potrebbero non essere presenti nel database operativo.

### Transazioni di acquisto

**Purchase** contiene le testate degli ordini di acquisto, integrate da due sorgenti: gli acquisti Vinted (dal file `purchases.json`) e gli acquisti manuali/diretti (dal file `purchases.csv`). Per ogni ordine sono registrati la piattaforma, la data, l'importo totale, lo stato (INCOMING, AVAILABLE, CANCELED), il tracking e le date di arrivo previste ed effettive.

**Purchase_item** contiene il dettaglio degli item acquistati, con il prezzo unitario e lo stato dell'item. Ogni riga rappresenta un singolo articolo fisico con il suo identificativo univoco (`item_id`), il prodotto di riferimento e il collegamento all'ordine di acquisto. Questa tabella è il punto di partenza della tracciabilità: è da qui che parte il ciclo di vita dell'item in magazzino.

### Transazioni di vendita

**Sale** contiene le testate delle vendite, integrate da Vinted (`sales.json`) e da eBay (`sales.csv`). Oltre alla data e alla piattaforma, registra i costi associati alla vendita — commissioni della piattaforma (`fees`), costi di packaging e costi di sponsorizzazione — che verranno poi allocati ai singoli item nel Data Warehouse.

**Sale_item** contiene il dettaglio degli item venduti, con il prezzo di vendita per singolo articolo. La colonna `item_id` è la stessa chiave presente in `purchase_item`: è questo collegamento che permette di tracciare un articolo dall'acquisto alla vendita e di calcolare il profitto per singolo item.

**Shipping** registra i dati di spedizione delle vendite: destinazione, costo, assicurazione, tracking e data di consegna. Ogni vendita ha al più una spedizione associata. La destinazione viene normalizzata al codice ISO del paese, collegandosi alla tabella Geography.

### Dati di contesto

**Geography** contiene l'elenco dei paesi verso cui sono state effettuate spedizioni, con il nome completo e la zona di spedizione (NAZIONALE, EU, EXTRA_EU). Non è alimentata da una sorgente specifica, ma viene **costruita dinamicamente** estraendo i codici paese distinti dalle spedizioni Vinted, eBay e manuali, e arricchendoli con il seed dei codici paese per ottenere il nome del paese e la zona.

**Cex_price** contiene lo storico dei prezzi CEX per i prodotti presenti nel loro catalogo. Il collegamento con i prodotti dell'attività avviene tramite il codice a barre (`cex_box_id`), permettendo di confrontare i prezzi di vendita con i listini di mercato.

## 4.3 Diagramma ER

Il diagramma seguente mostra le relazioni tra le 11 tabelle dello schema ODS:

```
┌─────────────────────────────────────────────────────────────────┐
│                   SCHEMA RICONCILIATO (ODS - 3NF)               │
└─────────────────────────────────────────────────────────────────┘

                    ┌─────────────┐
                    │  PLATFORM   │
                    ├─────────────┤
                    │PK platform_id│
                    │   name      │
                    │   type      │
                    └──────┬──────┘
                           │
              ┌────────────┴────────────┐
              │                         │
       ┌──────▼──────┐           ┌──────▼──────┐
       │  PURCHASE   │           │    SALE     │
       ├─────────────┤           ├─────────────┤
       │PK purchase_id│ ◄hash    │PK sale_id   │ ◄hash
       │   src_purch_id│         │   src_sale_id│
       │FK platform_id│          │FK platform_id│
       │   order_num │           │FK customer_id├───┐ ◄hash
       │   date      │           │   date      │   │
       │   total     │           │   total     │   │
       │   status    │           │   fees      │   │
       │   tracking  │           │   packaging │   │
       └──────┬──────┘           └──────┬──────┘   │
              │                         │           │
       ┌──────▼──────┐           ┌──────▼──────┐   │
       │PURCHASE_ITEM│           │  SALE_ITEM  │   │
       ├─────────────┤           ├─────────────┤   │
       │PK item_id   │◄──────────│FK item_id   │   │
       │FK purchase_id│ ◄hash    │PK sale_item_id│ ◄hash
       │FK product_id│           │FK sale_id   │ ◄hash
       │   unit_price│           │   sale_price│   │
       │   status    │           └─────────────┘   │
       └──────┬──────┘                              │
              │                                     │
              │           ┌─────────────┐           │
              │           │  CUSTOMER   │◄──────────┘
              │           ├─────────────┤
              │           │PK customer_id│ ◄hash
              │           │   src_cust_id│
              │           │   username  │
              │           │   email     │
              │           └─────────────┘
              │
              │           ┌─────────────┐         ┌──────────────┐
              └──────────►│  PRODUCT    │         │  CATEGORY    │
                          ├─────────────┤    ┌───►├──────────────┤
                          │PK product_id│    │    │PK category_id│
                          │FK category_id├───┘    │   name       │
                          │   name      │         └──────────────┘
                          │   cex_box_id│
                          └─────────────┘

       ┌─────────────┐           ┌──────────────┐
       │  SHIPPING   │           │  GEOGRAPHY   │
       ├─────────────┤           ├─────────────┤
       │PK shipping_id│ ◄hash   │PK country_code│
       │FK sale_id   │ ◄hash    │   country_name│
       │FK dest_cc   ├──────────►│   city       │
       │   tracking  │           │   zone       │
       │   carrier   │           └──────────────┘
       │   price     │
       └─────────────┘

       ┌─────────────┐
       │  CEX_PRICE  │
       ├─────────────┤
       │PK price_id  │
       │FK product_id│
       │   cash_price│
       │   sell_price│
       │   date      │
       └─────────────┘

       ◄hash = chiave generata con Hash Key (VARCHAR MD5)
```

La relazione centrale del diagramma è quella tra **Purchase_item** e **Sale_item**, collegate tramite `item_id`: è questo collegamento che materializza la tracciabilità dell'item fisico attraverso il suo ciclo di vita, dall'acquisto alla vendita.

## 4.4 Decisioni di modellazione

### Il problema delle collisioni di ID tra sorgenti

Il problema centrale dell'integrazione multi-sorgente riguarda gli **identificativi**: le tabelle `sale`, `purchase`, `customer` e `shipping` sono alimentate da sorgenti diverse (Vinted + eBay per le vendite, Vinted + Manuale per gli acquisti). Ogni sorgente genera i propri ID internamente, e nulla impedisce che una vendita Vinted e una vendita eBay abbiano lo stesso ID numerico (ad esempio, entrambe con `sale_id = 42`). Se entrambe venissero inserite nell'ODS con lo stesso ID, una sovrascrivrebbe l'altra — con risultati catastrofici per l'integrità dei dati.

Per risolvere questo problema è stato adottato l'approccio **Hash Key**, ispirato alla metodologia Data Vault. La chiave primaria di ogni tabella multi-sorgente viene generata come hash deterministico della coppia `(platform_name, source_id)` tramite la funzione `MD5`:

```sql
sale_id = MD5(platform_name || '-' || source_sale_id)
-- Esempio: MD5('Vinted-42')  → 'a1b2c3d4...'
--          MD5('eBay-42')    → 'x9y8z7w6...'  ← completamente diverso
```

Lo stesso ID numerico (`42`), provenendo da piattaforme diverse, produce hash completamente diversi. La collisione è risolta alla radice.

Sono stati valutati tre approcci alternativi:

| Approccio | Descrizione | Motivazione scelta/scarto |
|-----------|-------------|---------------------------|
| **Lookup** | Inserire il padre (sale), recuperare l'ID auto-incrementale, usarlo come FK nel figlio | Richiede sequenzialità rigida: il figlio non può essere processato finché il padre non è nel database. Incompatibile con il modello dbt, dove ogni modello è una query SQL indipendente |
| **Natural Key temporanea** | Caricare in staging con gli ID originali, poi fare una JOIN per risolvere l'ID surrogato | Più adatto a grossi volumi con tabelle di staging dedicate; aggiunge complessità senza benefici per la scala del progetto |
| **Hash Key** ✅ | Generare l'ID come hash deterministico di `(platform_name, source_id)` | **Scelto.** Deterministico, lookup-free, idempotente. Ogni modello calcola le proprie FK in autonomia |

Il vantaggio chiave dell'approccio Hash Key è l'**indipendenza tra modelli**: la tabella `sale_item` può calcolare la propria FK verso `sale` applicando la stessa formula hash — `MD5(platform_name || '-' || source_sale_id)` — senza dover interrogare la tabella `sale` per sapere quale ID le è stato assegnato. Questo è particolarmente vantaggioso nel contesto dbt, dove ogni modello è una query SQL autonoma.

La formula hash è incapsulata in una **macro dbt** riutilizzabile (`generate_surrogate_key`), che accetta una lista di campi e produce l'hash MD5 della loro concatenazione:

```sql
{% macro generate_surrogate_key(field_list) %}
    md5(coalesce(cast(field1 as varchar), '') || '-' || coalesce(cast(field2 as varchar), ''))
{% endmacro %}
```

Le chiavi hash sono di tipo **VARCHAR** (stringa esadecimale di 32 caratteri). Per mantenere la tracciabilità, ogni tabella conserva anche l'ID originale della sorgente in una colonna dedicata (`source_sale_id`, `source_purchase_id`, `source_customer_id`).

Le tabelle interessate da questo pattern sono:

| Tabella | PK (hash) | Input hash | Sorgenti |
|---------|-----------|------------|----------|
| `sale` | `sale_id` | `platform_name + source_sale_id` | Vinted, eBay |
| `sale_item` | `sale_item_id` | `platform_name + source_sale_id + item_id` | Vinted, eBay |
| `shipping` | `shipping_id` | `platform_name + source_shipping_id` | Vinted, eBay |
| `customer` | `customer_id` | `platform_name + source_customer_id` | Vinted, eBay |
| `purchase` | `purchase_id` | `platform_name + source_purchase_id` | Vinted, Manuale |

Le tabelle **non** interessate sono quelle alimentate da una singola sorgente: `product`, `category`, `platform` (da PostgreSQL), `cex_price` (da CEX) e `purchase_item` (il cui `item_id` è un identificativo globale dell'inventario interno, univoco per definizione). La tabella `geography` usa il codice ISO come chiave naturale.

### Chiave primaria di Geography

La tabella Geography utilizza come chiave primaria il **codice ISO del paese** (`country_code`) anziché una chiave surrogata. Questa scelta è motivata dal fatto che i codici ISO sono stabili, univoci e universalmente riconosciuti: non c'è il rischio che cambino nel tempo, e il loro uso diretto evita un join aggiuntivo per la decodifica. La chiave surrogata viene introdotta successivamente, solo nel livello DWH, dove il pattern Star Schema lo richiede.

### Clienti dalle transazioni

Come accennato, i clienti vengono estratti dalle transazioni di vendita (l'acquirente Vinted e il customer eBay) piuttosto che dalla tabella Customer di PostgreSQL. Questa scelta riflette una realtà operativa: il database gestionale registra i clienti nel momento in cui interagiscono con il sistema, ma il Data Warehouse potrebbe dover analizzare anche transazioni storiche con clienti non ancora presenti nel gestionale. Estrarre i clienti direttamente dalle vendite garantisce completezza.

### Assenza di source_country_code negli acquisti

Lo schema non include un riferimento geografico per gli acquisti (paese del fornitore). Questa è una **limitazione delle sorgenti**: né Vinted né i canali manuali forniscono l'informazione sul paese di provenienza degli articoli acquistati. Anziché forzare un valore fittizio, si è scelto di non modellare un dato non disponibile. Questa limitazione si propaga al Data Warehouse, dove la dimensione geografica è utilizzata solo per le vendite.

## 4.5 Normalizzazione

Lo schema ODS rispetta la **Terza Forma Normale** (3NF):

- **1NF** — Tutti i valori sono atomici: le strutture JSON annidate di Vinted sono state esplose nel layer di staging, e ogni cella contiene un singolo valore.
- **2NF** — Tutti gli attributi non-chiave dipendono dall'intera chiave primaria. Nelle tabelle con chiave semplice (come `sale`) questo è automaticamente garantito; nelle tabelle con granularità item (`purchase_item`, `sale_item`), ogni attributo dipende dall'identificativo dell'item.
- **3NF** — Non esistono dipendenze transitive: ad esempio, il nome della categoria non è replicato nella tabella Product (dove compare solo `category_id`), ma risiede nella tabella Category dedicata. La denormalizzazione verrà introdotta solo nel livello DWH, dove è una scelta progettuale consapevole.

## 4.6 Pattern di integrazione

L'integrazione delle sorgenti nell'ODS segue quattro pattern ricorrenti:

**UNION delle sorgenti omologhe.** Le vendite Vinted e le vendite eBay vengono unite nella tabella `sale` tramite UNION ALL, dopo essere state portate alla stessa struttura nel layer di staging. Lo stesso avviene per gli acquisti (Vinted + Manual), gli item venduti, gli item acquistati e le spedizioni. In ogni caso, il riferimento alla piattaforma (`platform_id`) permette di risalire alla sorgente di provenienza.

**Risoluzione delle chiavi esterne.** I dati transazionali arrivano con riferimenti testuali (es. `platform_name = "Vinted"`) che devono essere sostituiti con chiavi esterne numeriche. Questo avviene tramite join con le tabelle anagrafiche: il nome della piattaforma viene sostituito con il `platform_id` corrispondente.

**Hash Key per la disambiguazione multi-sorgente.** Le tabelle alimentate da più sorgenti utilizzano chiavi hash deterministiche per prevenire collisioni di ID (come descritto nella Sezione 4.4). Ogni modello calcola le proprie FK in autonomia applicando la stessa formula hash, senza dipendere dall'ordine di caricamento o da lookup a runtime. Questo pattern è fondamentale per garantire l'integrità referenziale in un contesto dove i modelli dbt vengono eseguiti come query SQL indipendenti.

**Costruzione dinamica di tabelle derivate.** Alcune tabelle, come Geography e Customer, non corrispondono a una singola sorgente ma vengono costruite aggregando informazioni da più sorgenti. Geography, ad esempio, raccoglie i codici paese distinti da tutte le spedizioni e li arricchisce con il seed dei codici paese. Customer raccoglie gli identificativi dei clienti da tutte le vendite Vinted ed eBay, con hash key che prevengono le collisioni tra piattaforme.
