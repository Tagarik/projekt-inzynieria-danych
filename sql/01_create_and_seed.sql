-- Punkt 3: utworzenie bazy zrodlowej i poczatkowy zapis rekordow (PostgreSQL / Neon)

-- 0. Czyszczenie (kolejnosc odwrotna do zaleznosci)
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS addresses CASCADE;
DROP TABLE IF EXISTS customers CASCADE;
DROP TABLE IF EXISTS customer_segments CASCADE;

-- 1. Slownik segmentow
CREATE TABLE customer_segments (
    segment_id    SERIAL PRIMARY KEY,
    segment_name  VARCHAR(50)   NOT NULL UNIQUE,
    discount_pct  NUMERIC(4,2)  NOT NULL DEFAULT 0 CHECK (discount_pct BETWEEN 0 AND 100),
    updated_at    TIMESTAMPTZ   NOT NULL DEFAULT NOW()
);

-- 2. Klienci
CREATE TABLE customers (
    customer_id  SERIAL PRIMARY KEY,
    first_name   VARCHAR(100) NOT NULL,
    last_name    VARCHAR(100) NOT NULL,
    email        VARCHAR(255) NOT NULL UNIQUE,
    phone        VARCHAR(30),
    segment_id   INTEGER      NOT NULL REFERENCES customer_segments(segment_id),
    created_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- 3. Adresy klientow
CREATE TABLE addresses (
    address_id    SERIAL PRIMARY KEY,
    customer_id   INTEGER      NOT NULL REFERENCES customers(customer_id),
    address_type  VARCHAR(20)  NOT NULL CHECK (address_type IN ('BILLING', 'SHIPPING')),
    street        VARCHAR(200) NOT NULL,
    city          VARCHAR(100) NOT NULL,
    postal_code   VARCHAR(20)  NOT NULL,
    country       VARCHAR(100) NOT NULL,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- 4. Zamowienia
CREATE TABLE orders (
    order_id      SERIAL PRIMARY KEY,
    customer_id   INTEGER        NOT NULL REFERENCES customers(customer_id),
    order_date    DATE           NOT NULL,
    status        VARCHAR(20)    NOT NULL CHECK (status IN ('NEW', 'PAID', 'SHIPPED', 'CANCELLED')),
    total_amount  NUMERIC(10,2)  NOT NULL CHECK (total_amount >= 0),
    created_at    TIMESTAMPTZ    NOT NULL DEFAULT NOW(),
    updated_at    TIMESTAMPTZ    NOT NULL DEFAULT NOW()
);

-- 5. Dane poczatkowe
INSERT INTO customer_segments (segment_name, discount_pct) VALUES
    ('Standard', 0),
    ('Premium', 5),
    ('VIP', 10);

INSERT INTO customers (first_name, last_name, email, phone, segment_id) VALUES
    ('Anna',      'Kowalska',    'anna.kowalska@example.com',      '+48 501 100 200', 1),
    ('Jan',       'Nowak',       'jan.nowak@example.com',          '+48 502 200 300', 2),
    ('Piotr',     'Wiśniewski',  'piotr.wisniewski@example.com',   '+48 503 300 400', 1),
    ('Maria',     'Wójcik',      'maria.wojcik@example.com',       '+48 504 400 500', 3),
    ('Katarzyna', 'Zielińska',   'katarzyna.zielinska@example.com', NULL,             2);

INSERT INTO addresses (customer_id, address_type, street, city, postal_code, country) VALUES
    (1, 'BILLING',  'ul. Kwiatowa 5',      'Warszawa', '00-001', 'Polska'),
    (1, 'SHIPPING', 'ul. Słoneczna 12/4',  'Warszawa', '00-002', 'Polska'),
    (2, 'BILLING',  'ul. Długa 20',        'Kraków',   '30-001', 'Polska'),
    (3, 'BILLING',  'ul. Polna 8',         'Gdańsk',   '80-001', 'Polska'),
    (4, 'BILLING',  'ul. Lipowa 3',        'Wrocław',  '50-001', 'Polska'),
    (4, 'SHIPPING', 'ul. Leśna 14',        'Poznań',   '60-001', 'Polska'),
    (5, 'BILLING',  'ul. Ogrodowa 7',      'Łódź',     '90-001', 'Polska');

INSERT INTO orders (customer_id, order_date, status, total_amount) VALUES
    (1, '2026-09-01', 'SHIPPED',   249.99),
    (1, '2026-09-15', 'PAID',      120.50),
    (2, '2026-09-20', 'NEW',        89.00),
    (3, '2026-09-22', 'CANCELLED', 310.00),
    (4, '2026-10-02', 'SHIPPED',   999.90),
    (4, '2026-10-10', 'PAID',       45.00),
    (5, '2026-10-12', 'NEW',       175.25);

-- 6. Kontrola: 3 segmenty, 5 klientow, 7 adresow, 7 zamowien
SELECT 'customer_segments' AS tabela, COUNT(*) AS liczba_rekordow FROM customer_segments
UNION ALL SELECT 'customers', COUNT(*) FROM customers
UNION ALL SELECT 'addresses', COUNT(*) FROM addresses
UNION ALL SELECT 'orders',    COUNT(*) FROM orders;
