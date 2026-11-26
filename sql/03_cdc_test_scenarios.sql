-- Punkt 4: scenariusze testowe CDC. Wykonuj w SQL Editorze Neon,
-- a po kazdym kroku uruchom workflow w GitHub Actions (tryb incremental).

-- Test A: dodanie nowego rekordu
INSERT INTO customers (first_name, last_name, email, phone, segment_id)
VALUES ('Tomasz', 'Lewandowski', 'tomasz.lewandowski@example.com', '+48 505 500 600', 1);

-- Test B: zmiana istniejacego rekordu
-- (z triggerem z pliku 02 updated_at ustawi sie sam; bez triggera dopisz updated_at = NOW())
UPDATE customers
SET phone = '+48 600 700 800', segment_id = 3, updated_at = NOW()
WHERE customer_id = 1;

-- Test C: nowe zamowienie i zmiana statusu istniejacego (tabela zalezna)
INSERT INTO orders (customer_id, order_date, status, total_amount)
VALUES (6, CURRENT_DATE, 'NEW', 59.90);
UPDATE orders SET status = 'SHIPPED', updated_at = NOW() WHERE order_id = 3;

-- Test D: pelne odswiezenie: uruchom workflow z trybem full_refresh
