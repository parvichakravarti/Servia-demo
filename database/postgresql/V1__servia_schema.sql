CREATE TABLE IF NOT EXISTS servia_bookings (id VARCHAR(64) PRIMARY KEY, customer_id VARCHAR(64), provider_id VARCHAR(64), service_id VARCHAR(64), service_name VARCHAR(200) NOT NULL, category VARCHAR(100), price NUMERIC(12,2) NOT NULL, slot VARCHAR(120), address TEXT, status VARCHAR(32) NOT NULL DEFAULT 'PENDING', client_booking_id VARCHAR(64) UNIQUE, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW());
CREATE INDEX IF NOT EXISTS idx_servia_bookings_status ON servia_bookings(status);
CREATE INDEX IF NOT EXISTS idx_servia_bookings_created ON servia_bookings(created_at DESC);
CREATE TABLE IF NOT EXISTS servia_payment_events (id VARCHAR(64) PRIMARY KEY, booking_id VARCHAR(64), gateway VARCHAR(40), amount NUMERIC(12,2), status VARCHAR(32), created_at TIMESTAMPTZ DEFAULT NOW());
CREATE TABLE IF NOT EXISTS servia_sync_receipts (client_event_id VARCHAR(64) PRIMARY KEY, event_type VARCHAR(80), processed_at TIMESTAMPTZ DEFAULT NOW());
