# Data Warehouse Videogiochi Usati - Documentazione Completa

## Indice della Documentazione

Questa documentazione fornisce una guida completa alla progettazione, implementazione e utilizzo del Data Warehouse per la gestione di vendite e acquisti di videogiochi usati.

---

## 📚 Struttura della Documentazione

### [01. Sorgenti Dati](01_sorgenti_dati.md)
**Argomenti trattati**:
- Overview delle sorgenti (Vinted, eBay, Manual, CEX, PostgreSQL)
- Schema dettagliato di ogni sorgente
- Formati dati (JSON, CSV, PostgreSQL)
- Mappatura concettuale tra sorgenti
- Granularità e cardinalità
- Analisi qualità dei dati e strategie di pulizia

**Quando consultare**: Per comprendere la struttura e il contenuto delle sorgenti dati, i problemi di qualità identificati e le strategie di integrazione.

**Pagine**: ~40 | **Diagrammi**: 5

---

### [02. Trasformazioni ELT](02_trasformazioni_elt.md)
**Argomenti trattati**:
- Architettura ELT con DuckDB + dbt
- Layer Staging (pulizia e parsing)
- Layer ODS (schema riconciliato 3NF)
- Layer DWH (Star Schema)
- Trasformazioni specifiche:
  - Parsing JSON arrays (Vinted)
  - UNION multi-sorgente
  - Denormalizzazione per Star Schema
  - Calcolo misure derivate
  - Gestione SCD Type 2

**Quando consultare**: Per capire come i dati vengono trasformati dalle sorgenti raw fino al modello dimensionale finale.

**Pagine**: ~35 | **Codice SQL**: 15 esempi

---

### [03. Schema Riconciliato (ODS)](03_schema_riconciliato.md)
**Argomenti trattati**:
- Diagramma ER completo dello schema ODS
- DDL dettagliato di tutte le 11 tabelle
- Relazioni e vincoli di integrità
- Normalizazione (1NF, 2NF, 3NF)
- Tracciabilità prodotti (purchase → sale)
- Indicizzazione per performance

**Quando consultare**: Per comprendere lo schema intermedio in Terza Forma Normale che integra tutte le sorgenti.

**Pagine**: ~32 | **Tabelle**: 11

---

### [04. DFM Concettuale](04_dfm_concettuale.md)
**Argomenti trattati**:
- Metodologia Kimball (Bottom-Up)
- Bus Matrix con dimensioni conformi
- Analisi fatti: FACT_SALES e FACT_PURCHASES
- Identificazione misure (additive, semi-additive, non-additive)
- Progettazione dimensioni:
  - Gerarchie (Tempo, Prodotto, Geografia)
  - SCD Type 2 per storicizzazione
  - Role-Playing Dimensions
- Star Schema vs Snowflake Schema
- Cardinalità stimate

**Quando consultare**: Per la progettazione concettuale del modello dimensionale secondo la metodologia Kimball.

**Pagine**: ~38 | **Diagrammi**: 8

---

### [05. Schema Logico DWH](05_schema_logico_dwh.md)
**Argomenti trattati**:
- Diagramma Star Schema completo
- DDL dettagliato:
  - 5 Dimensioni (dim_tempo, dim_prodotto, dim_cliente, dim_piattaforma, dim_geografia)
  - 2 Fact Tables (fact_sales, fact_purchases)
- Strategia di indicizzazione
- Gestione SCD Type 2 (pattern e procedure)
- Vincoli di integrità referenziale
- Confronto ODS vs DWH
- Cardinalità e stime di crescita

**Quando consultare**: Per lo schema logico finale implementato, con tutte le specifiche tecniche.

**Pagine**: ~42 | **Tabelle DDL**: 7

---

### [06. Query di Analisi](06_query_analisi.md)
**Argomenti trattati**:
- 11 query di analisi pre-costruite:
  1. Profitto per categoria/mese/piattaforma
  2. Performance per piattaforma
  3. Analisi geografica
  4. Segmentazione clienti
  5. Rotazione magazzino
  6. Top prodotti per profitto
  7. Drill-Across acquisti→vendite
  8. Trend Year-over-Year
  9. Confronto prezzi vs CEX
  10. KPI Dashboard
  11. Analisi stagionalità
- Pattern SQL avanzati (Window Functions, CTE, Drill-Across)
- Insights di business per ogni query
- Performance stimate

**Quando consultare**: Per comprendere come sfruttare il DW per analisi di business concrete.

**Pagine**: ~45 | **Query SQL**: 11

---

### [07. Deployment e Uso](07_deployment_uso.md)
**Argomenti trattati**:
- Setup iniziale (requisiti, installazione)
- Processo di build completo (step-by-step)
- Verifica deployment
- Manutenzione e refresh dati
- Troubleshooting errori comuni
- Integrazione con BI Tools (Tableau, Power BI, Metabase, Superset)
- Backup e disaster recovery
- Monitoraggio performance
- Automazione con cron
- Best practices

**Quando consultare**: Per implementare, deployare e mantenere il Data Warehouse in produzione.

**Pagine**: ~38 | **Script**: 8

---

## 🎯 Guida Rapida per Tipologia di Utente

### Per Studenti / Tesi
**Percorso consigliato**:
1. **[01_sorgenti_dati.md]** → Comprensione delle sorgenti
2. **[04_dfm_concettuale.md]** → Progettazione concettuale (Kimball)
3. **[03_schema_riconciliato.md]** → Schema intermedio 3NF
4. **[05_schema_logico_dwh.md]** → Schema finale Star Schema
5. **[02_trasformazioni_elt.md]** → Implementazione ELT
6. **[06_query_analisi.md]** → Analisi e casi d'uso

**Capitoli tesi suggeriti**:
- Cap. 1: Introduzione e Contesto → README.md
- Cap. 2: Analisi Sorgenti Dati → 01_sorgenti_dati.md
- Cap. 3: Progettazione Concettuale → 04_dfm_concettuale.md
- Cap. 4: Schema Riconciliato → 03_schema_riconciliato.md
- Cap. 5: Schema Logico DW → 05_schema_logico_dwh.md
- Cap. 6: Implementazione ELT → 02_trasformazioni_elt.md
- Cap. 7: Analisi e Query → 06_query_analisi.md
- Cap. 8: Deployment e Conclusioni → 07_deployment_uso.md

### Per Sviluppatori
**Percorso consigliato**:
1. **[07_deployment_uso.md]** → Setup e deployment
2. **[02_trasformazioni_elt.md]** → Architettura ELT e dbt
3. **[05_schema_logico_dwh.md]** → Schema implementato
4. **[06_query_analisi.md]** → Query di esempio

### Per Analisti di Business
**Percorso consigliato**:
1. **[06_query_analisi.md]** → Query e insights
2. **[04_dfm_concettuale.md]** → Comprensione fatti e dimensioni
3. **[07_deployment_uso.md]** (sezione 7.6) → Utilizzo pratico

### Per DBA / Data Engineers
**Percorso consigliato**:
1. **[05_schema_logico_dwh.md]** → DDL e indici
2. **[03_schema_riconciliato.md]** → Schema ODS
3. **[02_trasformazioni_elt.md]** → Pipeline ETL
4. **[07_deployment_uso.md]** → Manutenzione e backup

---

## 📊 Metriche della Documentazione

| Documento | Pagine | Diagrammi | Tabelle DDL | Query SQL | Esempi |
|-----------|--------|-----------|-------------|-----------|--------|
| 01_sorgenti_dati | 40 | 5 | 0 | 0 | 10 |
| 02_trasformazioni_elt | 35 | 6 | 0 | 15 | 12 |
| 03_schema_riconciliato | 32 | 3 | 11 | 8 | 5 |
| 04_dfm_concettuale | 38 | 8 | 2 | 5 | 15 |
| 05_schema_logico_dwh | 42 | 4 | 7 | 12 | 10 |
| 06_query_analisi | 45 | 2 | 0 | 11 | 11 |
| 07_deployment_uso | 38 | 2 | 0 | 8 | 20 |
| **TOTALE** | **270** | **30** | **20** | **59** | **83** |

---

## 🔍 Ricerca per Argomento

### Architettura e Metodologia
- **ELT vs ETL**: [02_trasformazioni_elt.md](02_trasformazioni_elt.md#21-elt-vs-etl)
- **Metodologia Kimball**: [04_dfm_concettuale.md](04_dfm_concettuale.md#41-metodologia-kimball)
- **Star vs Snowflake**: [04_dfm_concettuale.md](04_dfm_concettuale.md#48-star-schema-vs-snowflake-decisione-finale)
- **Architettura 3-Layer**: [02_trasformazioni_elt.md](02_trasformazioni_elt.md#22-architettura-3-layer)

### Sorgenti Dati
- **Schema Vinted (JSON)**: [01_sorgenti_dati.md](01_sorgenti_dati.md#12-dettaglio-sorgenti-transazionali)
- **Schema eBay/Manual (PostgreSQL)**: [01_sorgenti_dati.md](01_sorgenti_dati.md#122-ebay-postgresql-export--csv)
- **Qualità dei dati**: [01_sorgenti_dati.md](01_sorgenti_dati.md#16-qualit%C3%A0-dei-dati)
- **Parsing JSON**: [02_trasformazioni_elt.md](02_trasformazioni_elt.md#242-parsing-json-vinted)

### Modellazione
- **Bus Matrix**: [04_dfm_concettuale.md](04_dfm_concettuale.md#42-bus-matrix)
- **Fact Tables**: [04_dfm_concettuale.md](04_dfm_concettuale.md#43-analisi-fatti)
- **Dimensioni Conformi**: [04_dfm_concettuale.md](04_dfm_concettuale.md#46-dimensioni-conformi)
- **SCD Type 2**: [05_schema_logico_dwh.md](05_schema_logico_dwh.md#56-gestione-scd-type-2)
- **Granularità**: [04_dfm_concettuale.md](04_dfm_concettuale.md#431-granularit%C3%A0-della-fact-sales)

### Implementazione
- **dbt Models**: [02_trasformazioni_elt.md](02_trasformazioni_elt.md#23-layer-staging)
- **DDL Completo**: [05_schema_logico_dwh.md](05_schema_logico_dwh.md#52-ddl-completo-delle-dimensioni)
- **Indici**: [05_schema_logico_dwh.md](05_schema_logico_dwh.md#54-indici-e-ottimizzazioni)
- **Normalizzazione 3NF**: [03_schema_riconciliato.md](03_schema_riconciliato.md#35-verifica-normalizzazione)

### Query e Analisi
- **Drill-Across**: [06_query_analisi.md](06_query_analisi.md#q7-drill-across-acquisti--vendite)
- **Window Functions**: [06_query_analisi.md](06_query_analisi.md#q8-trend-year-over-year)
- **KPI Dashboard**: [06_query_analisi.md](06_query_analisi.md#q10-dashboard-kpi-esecutiva)
- **Performance Query**: [06_query_analisi.md](06_query_analisi.md#64-performance-delle-query)

### Deployment e Manutenzione
- **Setup**: [07_deployment_uso.md](07_deployment_uso.md#71-setup-iniziale)
- **Build Completo**: [07_deployment_uso.md](07_deployment_uso.md#72-processo-di-build-completo)
- **Troubleshooting**: [07_deployment_uso.md](07_deployment_uso.md#75-troubleshooting)
- **Backup**: [07_deployment_uso.md](07_deployment_uso.md#78-backup-e-disaster-recovery)
- **Automazione**: [07_deployment_uso.md](07_deployment_uso.md#710-automazione-con-cron)

---

## 🛠 Tool e Tecnologie

### Stack Tecnologico
- **DuckDB** (v1.0+): Database analitico embedded
- **dbt-duckdb** (v1.8+): Trasformazioni ELT
- **PostgreSQL** (v14+): Database sorgente operazionale
- **Python** (v3.11+): Scripting e automazione

### Collegamenti Esterni
- [DuckDB Documentation](https://duckdb.org/docs/)
- [dbt Documentation](https://docs.getdbt.com/)
- [Kimball Methodology](https://www.kimballgroup.com/)
- [Star Schema Tutorial](https://www.kimballgroup.com/data-warehouse-business-intelligence-resources/kimball-techniques/dimensional-modeling-techniques/star-schema-olap-cube/)

---

## 📈 Statistiche del Progetto

### Modelli dbt
- **Staging**: 24 views (Vinted, eBay, Manual, PostgreSQL, CEX)
- **ODS**: 11 tables (Schema 3NF riconciliato)
- **DWH**: 7 tables (5 dimensioni + 2 fact)
- **Seeds**: 1 file (country_codes.csv)
- **Macros**: 3 funzioni riutilizzabili

### Volume Dati Stimato
- **Anno 1**: ~100K transazioni, ~50 MB
- **Anno 5**: ~500K transazioni, ~250 MB
- **Dimensioni**: ~3K righe totali (stabili)

### Performance
- **Build completo**: ~10 minuti
- **Refresh incrementale**: ~30 secondi
- **Query analitiche**: <300ms (su 100K righe)

---

## 📝 Come Usare questa Documentazione

### Per Lettura Sequenziale (Tesi/Report)
Seguire l'ordine numerico dei documenti (01 → 07) per una comprensione completa dall'analisi delle sorgenti fino al deployment.

### Per Consultazione Rapida
Usare l'indice "Ricerca per Argomento" sopra per trovare rapidamente sezioni specifiche.

### Per Implementazione Pratica
Iniziare da [07_deployment_uso.md](07_deployment_uso.md) per setup e deployment, poi consultare gli altri documenti per approfondimenti.

### Per Presentazioni
Estrarre i diagrammi (30 totali) dai vari documenti per slide e presentazioni.

---

## 📞 Supporto e Contatti

Per domande o chiarimenti sulla documentazione:
- **GitHub Issues**: Aprire issue nel repository
- **Email**: [inserire email]
- **Wiki**: Documentazione aggiuntiva su GitHub Wiki

---

## 📅 Versione e Aggiornamenti

- **Versione Documentazione**: 1.0
- **Data Ultima Revisione**: 2025-01-27
- **Autore**: [Nome Autore]
- **Progetto**: Data Warehouse Videogiochi Usati

---

## 📜 Licenza

Documentazione rilasciata sotto licenza [specificare licenza].

---

**Nota**: Questa documentazione è stata progettata per essere autosufficiente e completa. Ogni documento può essere letto autonomamente, ma il percorso sequenziale offre la migliore comprensione del progetto nel suo insieme.
