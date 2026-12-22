-- Servia PostgreSQL Production Migration V2 (Full Domain Schema)
-- Matches backend/src/main/resources/db/migration/V1__init_servia_schema.sql

-- Note: Keep V1__servia_schema.sql preserved for legacy bootstrap compatibility.
-- Execute backend/src/main/resources/db/migration/V1__init_servia_schema.sql via Flyway on PostgreSQL 15+.
-- Additional PostgreSQL-specific performance indexes:
CREATE INDEX IF NOT EXISTS idx_pg_bookings_city_date ON bookings(city, scheduled_date);
CREATE INDEX IF NOT EXISTS idx_pg_notifications_user_unread ON notifications(user_id, is_read);
CREATE INDEX IF NOT EXISTS idx_pg_chat_messages_conv ON chat_messages(conversation_id, created_at);
CREATE INDEX IF NOT EXISTS idx_pg_demo_payments_booking ON demo_payments(booking_id);
CREATE INDEX IF NOT EXISTS idx_pg_support_tickets_status ON support_tickets(status);
