# Setup

### 1. Installazione dipendenze

```bash
pip install -r requirements.txt
```

### 2. Esegue dbt

```bash
cd warehouse/dw_videogiochi

# Carica seed (country_codes)
dbt seed

# Esegue tutti i modelli
dbt run

# Esegue i test
dbt test
```