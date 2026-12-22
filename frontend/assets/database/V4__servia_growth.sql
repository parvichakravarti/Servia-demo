-- V4 additive migration: payouts, quotes, recurring/AMC visits, disputes,
-- rich chat, notification preferences and smarter dispatch metadata.
PRAGMA foreign_keys = ON;

ALTER TABLE bookings_v2 ADD COLUMN recurring_plan_id TEXT;
ALTER TABLE bookings_v2 ADD COLUMN amc_subscription_id TEXT;
ALTER TABLE bookings_v2 ADD COLUMN dispatch_score REAL;
ALTER TABLE bookings_v2 ADD COLUMN dispatch_eta_minutes INTEGER;
ALTER TABLE bookings_v2 ADD COLUMN dispatch_distance_km REAL;
CREATE INDEX IF NOT EXISTS idx_bookings_v2_recurring ON bookings_v2(recurring_plan_id);

ALTER TABLE booking_assignments ADD COLUMN accept_deadline TEXT;
ALTER TABLE booking_assignments ADD COLUMN score REAL;
ALTER TABLE booking_assignments ADD COLUMN eta_minutes INTEGER;

ALTER TABLE chat_messages ADD COLUMN attachment_path TEXT;
ALTER TABLE chat_messages ADD COLUMN message_type TEXT NOT NULL DEFAULT 'text';
ALTER TABLE chat_messages ADD COLUMN read_at TEXT;

CREATE TABLE IF NOT EXISTS payout_requests (
  id TEXT PRIMARY KEY,
  provider_user_id INTEGER NOT NULL,
  amount REAL NOT NULL,
  status TEXT NOT NULL DEFAULT 'PENDING',
  note TEXT,
  admin_note TEXT,
  requested_at TEXT NOT NULL,
  reviewed_at TEXT,
  paid_at TEXT,
  payout_ref TEXT
);
CREATE INDEX IF NOT EXISTS idx_payout_requests_provider ON payout_requests(provider_user_id);
CREATE INDEX IF NOT EXISTS idx_payout_requests_status ON payout_requests(status);

CREATE TABLE IF NOT EXISTS payout_items (
  payout_id TEXT NOT NULL,
  earning_id TEXT NOT NULL,
  amount REAL NOT NULL,
  PRIMARY KEY(payout_id, earning_id)
);
CREATE INDEX IF NOT EXISTS idx_payout_items_earning ON payout_items(earning_id);

CREATE TABLE IF NOT EXISTS booking_quotes (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL,
  provider_user_id INTEGER,
  title TEXT NOT NULL,
  note TEXT,
  status TEXT NOT NULL DEFAULT 'PENDING',
  subtotal REAL NOT NULL DEFAULT 0,
  tax_amount REAL NOT NULL DEFAULT 0,
  total_amount REAL NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  responded_at TEXT,
  response_note TEXT
);
CREATE INDEX IF NOT EXISTS idx_booking_quotes_booking ON booking_quotes(booking_id);
CREATE INDEX IF NOT EXISTS idx_booking_quotes_provider ON booking_quotes(provider_user_id);

CREATE TABLE IF NOT EXISTS booking_quote_items (
  id TEXT PRIMARY KEY,
  quote_id TEXT NOT NULL,
  description TEXT NOT NULL,
  quantity REAL NOT NULL DEFAULT 1,
  unit_price REAL NOT NULL DEFAULT 0,
  amount REAL NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_booking_quote_items_quote ON booking_quote_items(quote_id);

CREATE TABLE IF NOT EXISTS recurring_plans (
  id TEXT PRIMARY KEY,
  customer_user_id INTEGER NOT NULL,
  service_id TEXT,
  service_name TEXT NOT NULL,
  category_name TEXT NOT NULL,
  address_id TEXT,
  address_text TEXT NOT NULL,
  price REAL NOT NULL,
  frequency TEXT NOT NULL DEFAULT 'MONTHLY',
  scheduled_slot TEXT NOT NULL,
  instructions TEXT,
  payment_method TEXT,
  next_run_date TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'ACTIVE',
  amc_subscription_id TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  last_run_at TEXT,
  visits_generated INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX IF NOT EXISTS idx_recurring_plans_customer ON recurring_plans(customer_user_id);
CREATE INDEX IF NOT EXISTS idx_recurring_plans_status ON recurring_plans(status);

CREATE TABLE IF NOT EXISTS recurring_visits (
  id TEXT PRIMARY KEY,
  plan_id TEXT NOT NULL,
  booking_id TEXT,
  due_date TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'SCHEDULED',
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_recurring_visits_plan ON recurring_visits(plan_id);

CREATE TABLE IF NOT EXISTS disputes (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL,
  customer_user_id INTEGER,
  provider_user_id INTEGER,
  category TEXT NOT NULL,
  title TEXT NOT NULL,
  description TEXT NOT NULL,
  evidence_path TEXT,
  status TEXT NOT NULL DEFAULT 'OPEN',
  resolution_type TEXT,
  resolution_amount REAL,
  resolution_note TEXT,
  refund_id TEXT,
  provider_response TEXT,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL,
  resolved_at TEXT,
  resolved_by INTEGER
);
CREATE INDEX IF NOT EXISTS idx_disputes_booking ON disputes(booking_id);
CREATE INDEX IF NOT EXISTS idx_disputes_customer ON disputes(customer_user_id);
CREATE INDEX IF NOT EXISTS idx_disputes_status ON disputes(status);

CREATE TABLE IF NOT EXISTS dispute_messages (
  id TEXT PRIMARY KEY,
  dispute_id TEXT NOT NULL,
  sender_user_id INTEGER,
  sender_role TEXT NOT NULL,
  message TEXT NOT NULL,
  attachment_path TEXT,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_dispute_messages_dispute ON dispute_messages(dispute_id);

CREATE TABLE IF NOT EXISTS notification_preferences (
  user_id INTEGER NOT NULL,
  type TEXT NOT NULL,
  enabled INTEGER NOT NULL DEFAULT 1,
  updated_at TEXT NOT NULL,
  PRIMARY KEY(user_id, type)
);
