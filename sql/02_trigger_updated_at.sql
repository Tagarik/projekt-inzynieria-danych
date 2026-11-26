-- Zadanie (*): trigger automatycznie aktualizujacy znacznik czasu zmiany rekordu

CREATE OR REPLACE FUNCTION set_updated_at()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_customer_segments_updated_at ON customer_segments;
CREATE TRIGGER trg_customer_segments_updated_at BEFORE UPDATE ON customer_segments
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_customers_updated_at ON customers;
CREATE TRIGGER trg_customers_updated_at BEFORE UPDATE ON customers
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_addresses_updated_at ON addresses;
CREATE TRIGGER trg_addresses_updated_at BEFORE UPDATE ON addresses
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

DROP TRIGGER IF EXISTS trg_orders_updated_at ON orders;
CREATE TRIGGER trg_orders_updated_at BEFORE UPDATE ON orders
    FOR EACH ROW EXECUTE FUNCTION set_updated_at();

-- Test triggera: UPDATE BEZ recznego ustawiania updated_at, potem porownanie czasow
-- SELECT customer_id, phone, created_at, updated_at FROM customers WHERE customer_id = 2;
-- UPDATE customers SET phone = '+48 999 888 777' WHERE customer_id = 2;
-- SELECT customer_id, phone, created_at, updated_at FROM customers WHERE customer_id = 2;
