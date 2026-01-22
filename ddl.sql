-- ============================================
-- DATA WAREHOUSE - SCHEMA LOGICO
-- Import in Visual Paradigm: Tools > DB > Reverse Database
-- ============================================

-- ============================================
-- DIMENSIONI
-- ============================================

CREATE TABLE DIM_TEMPO (
    date_sk             INTEGER         PRIMARY KEY,
    full_date           DATE            NOT NULL,
    day_of_week         SMALLINT        NOT NULL,
    day_name            VARCHAR(15)     NOT NULL,
    day_of_month        SMALLINT        NOT NULL,
    week_of_year        SMALLINT        NOT NULL,
    month_number        SMALLINT        NOT NULL,
    month_name          VARCHAR(15)     NOT NULL,
    quarter             SMALLINT        NOT NULL,
    year                SMALLINT        NOT NULL,
    is_weekend          BOOLEAN         NOT NULL,
    is_holiday          BOOLEAN         NOT NULL
);

CREATE TABLE DIM_PRODOTTO (
    product_sk          INTEGER         PRIMARY KEY,
    product_id          INTEGER         NOT NULL,
    product_name        VARCHAR(255)    NOT NULL,
    category_id         INTEGER         NOT NULL,
    category_name       VARCHAR(100)    NOT NULL,
    primary_sku         VARCHAR(50),
    region              VARCHAR(20),
    shop_price          DECIMAL(10,2),
    cex_cash_price      DECIMAL(10,2),
    cex_exchange_price  DECIMAL(10,2),
    cex_sell_price      DECIMAL(10,2),
    effective_date      DATE            NOT NULL,
    expiration_date     DATE            NOT NULL,
    is_current          BOOLEAN         NOT NULL
);

CREATE TABLE DIM_CLIENTE (
    customer_sk         INTEGER         PRIMARY KEY,
    customer_id         INTEGER         NOT NULL,
    username            VARCHAR(100)    NOT NULL,
    email               VARCHAR(255),
    phone               VARCHAR(50),
    customer_segment    VARCHAR(20)     NOT NULL,
    first_purchase_date DATE,
    lifetime_value      DECIMAL(12,2)   DEFAULT 0,
    total_orders        INTEGER         DEFAULT 0,
    vinted_reputation   DECIMAL(3,2),
    effective_date      DATE            NOT NULL,
    expiration_date     DATE            NOT NULL,
    is_current          BOOLEAN         NOT NULL
);

CREATE TABLE DIM_PIATTAFORMA (
    platform_sk         INTEGER         PRIMARY KEY,
    platform_id         INTEGER         NOT NULL,
    platform_name       VARCHAR(50)     NOT NULL,
    platform_type       VARCHAR(20)     NOT NULL,
    commission_rate     DECIMAL(5,4)
);

CREATE TABLE DIM_GEOGRAFIA (
    geography_sk        INTEGER         PRIMARY KEY,
    country_code        CHAR(2)         NOT NULL,
    country_name        VARCHAR(100)    NOT NULL,
    city                VARCHAR(100),
    postal_code         VARCHAR(20),
    shipping_zone       VARCHAR(20)     NOT NULL
);

-- ============================================
-- FATTI
-- ============================================

CREATE TABLE FACT_SALES (
    sale_line_sk        BIGINT          PRIMARY KEY,
    date_sk             INTEGER         NOT NULL,
    product_sk          INTEGER         NOT NULL,
    customer_sk         INTEGER         NOT NULL,
    platform_sk         INTEGER         NOT NULL,
    geography_sk        INTEGER         NOT NULL,
    sale_id             INTEGER         NOT NULL,
    sale_history_id     INTEGER         NOT NULL,
    sale_price          DECIMAL(10,2)   NOT NULL,
    unit_cost           DECIMAL(10,2)   NOT NULL,
    gross_profit        DECIMAL(10,2)   NOT NULL,
    fees                DECIMAL(10,2)   NOT NULL,
    packaging_cost      DECIMAL(10,2)   NOT NULL,
    sponsorship_cost    DECIMAL(10,2)   NOT NULL,
    shipping_cost       DECIMAL(10,2)   NOT NULL,
    net_profit          DECIMAL(10,2)   NOT NULL,
    quantity            INTEGER         NOT NULL DEFAULT 1,
    days_in_inventory   INTEGER,
    FOREIGN KEY (date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (product_sk) REFERENCES DIM_PRODOTTO(product_sk),
    FOREIGN KEY (customer_sk) REFERENCES DIM_CLIENTE(customer_sk),
    FOREIGN KEY (platform_sk) REFERENCES DIM_PIATTAFORMA(platform_sk),
    FOREIGN KEY (geography_sk) REFERENCES DIM_GEOGRAFIA(geography_sk)
);

CREATE TABLE FACT_PURCHASES (
    purchase_line_sk    BIGINT          PRIMARY KEY,
    purchase_date_sk    INTEGER         NOT NULL,
    arrival_date_sk     INTEGER,
    product_sk          INTEGER         NOT NULL,
    platform_sk         INTEGER         NOT NULL,
    supplier_geo_sk     INTEGER,
    purchase_id         INTEGER         NOT NULL,
    product_item_id     INTEGER         NOT NULL,
    order_number        VARCHAR(100)    NOT NULL,
    tracking_code       VARCHAR(100),
    unit_price          DECIMAL(10,2)   NOT NULL,
    quantity            INTEGER         NOT NULL DEFAULT 1,
    days_to_arrival     INTEGER,
    arrival_delay       INTEGER,
    purchase_status     VARCHAR(20)     NOT NULL,
    item_status         VARCHAR(20)     NOT NULL,
    is_problematic      BOOLEAN         NOT NULL DEFAULT FALSE,
    FOREIGN KEY (purchase_date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (arrival_date_sk) REFERENCES DIM_TEMPO(date_sk),
    FOREIGN KEY (product_sk) REFERENCES DIM_PRODOTTO(product_sk),
    FOREIGN KEY (platform_sk) REFERENCES DIM_PIATTAFORMA(platform_sk),
    FOREIGN KEY (supplier_geo_sk) REFERENCES DIM_GEOGRAFIA(geography_sk)
);

