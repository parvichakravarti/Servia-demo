-- V3 additive migration: completes core Servia local schema.
PRAGMA foreign_keys = ON;

-- extend users (SQLite allows ADD COLUMN)
ALTER TABLE users ADD COLUMN username TEXT;
ALTER TABLE users ADD COLUMN uuid TEXT;
ALTER TABLE users ADD COLUMN password_salt TEXT;
ALTER TABLE users ADD COLUMN is_active INTEGER NOT NULL DEFAULT 1;
ALTER TABLE users ADD COLUMN is_blocked INTEGER NOT NULL DEFAULT 0;
ALTER TABLE users ADD COLUMN profile_photo TEXT;
ALTER TABLE users ADD COLUMN updated_at TEXT;
ALTER TABLE users ADD COLUMN last_login_at TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_username ON users(username);
CREATE UNIQUE INDEX IF NOT EXISTS idx_users_uuid ON users(uuid);

CREATE TABLE IF NOT EXISTS sessions (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  token TEXT NOT NULL UNIQUE,
  role TEXT NOT NULL,
  created_at TEXT NOT NULL,
  expires_at TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1,
  device_info TEXT
);
CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions(user_id);
CREATE INDEX IF NOT EXISTS idx_sessions_token ON sessions(token);

CREATE TABLE IF NOT EXISTS login_history (
  id TEXT PRIMARY KEY,
  user_id INTEGER,
  username TEXT,
  role TEXT,
  success INTEGER NOT NULL,
  message TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS customers (
  user_id INTEGER PRIMARY KEY,
  uuid TEXT,
  full_name TEXT,
  phone TEXT,
  email TEXT,
  address TEXT,
  city TEXT,
  dob TEXT,
  gender TEXT,
  created_at TEXT
);

CREATE TABLE IF NOT EXISTS addresses (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  label TEXT NOT NULL,
  line1 TEXT NOT NULL,
  line2 TEXT,
  city TEXT,
  state TEXT,
  pincode TEXT,
  latitude REAL,
  longitude REAL,
  is_default INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_addresses_user ON addresses(user_id);

CREATE TABLE IF NOT EXISTS service_categories (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  icon TEXT,
  image TEXT,
  sort_order INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL
);
CREATE UNIQUE INDEX IF NOT EXISTS idx_service_categories_name ON service_categories(name);

CREATE TABLE IF NOT EXISTS services (
  id TEXT PRIMARY KEY,
  category_id TEXT,
  category_name TEXT NOT NULL,
  name TEXT NOT NULL,
  description TEXT NOT NULL,
  image TEXT,
  price REAL NOT NULL,
  duration_minutes INTEGER NOT NULL DEFAULT 60,
  warranty TEXT,
  inclusions TEXT,
  exclusions TEXT,
  availability TEXT NOT NULL DEFAULT 'Available',
  is_active INTEGER NOT NULL DEFAULT 1,
  rating REAL NOT NULL DEFAULT 4.5,
  review_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT
);
CREATE INDEX IF NOT EXISTS idx_services_category ON services(category_name);
CREATE INDEX IF NOT EXISTS idx_services_active ON services(is_active);

CREATE TABLE IF NOT EXISTS bookings_v2 (
  id TEXT PRIMARY KEY,
  booking_number TEXT NOT NULL,
  customer_user_id INTEGER,
  customer_name TEXT,
  customer_phone TEXT,
  provider_user_id INTEGER,
  provider_name TEXT,
  service_id TEXT,
  service_name TEXT NOT NULL,
  category_name TEXT NOT NULL,
  price REAL NOT NULL,
  discount_amount REAL NOT NULL DEFAULT 0,
  tax_amount REAL NOT NULL DEFAULT 0,
  total_amount REAL NOT NULL,
  address_id TEXT,
  address_text TEXT NOT NULL,
  scheduled_date TEXT NOT NULL,
  scheduled_slot TEXT NOT NULL,
  instructions TEXT,
  status TEXT NOT NULL DEFAULT 'REQUESTED',
  payment_status TEXT NOT NULL DEFAULT 'PENDING',
  payment_method TEXT,
  coupon_code TEXT,
  otp_code TEXT,
  cancel_reason TEXT,
  reject_reason TEXT,
  reschedule_count INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_bookings_v2_customer ON bookings_v2(customer_user_id);
CREATE INDEX IF NOT EXISTS idx_bookings_v2_provider ON bookings_v2(provider_user_id);
CREATE INDEX IF NOT EXISTS idx_bookings_v2_status ON bookings_v2(status);
CREATE INDEX IF NOT EXISTS idx_bookings_v2_created ON bookings_v2(created_at);

CREATE TABLE IF NOT EXISTS booking_photos (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL,
  phase TEXT NOT NULL,
  local_path TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS reviews_v2 (
  id TEXT PRIMARY KEY,
  booking_id TEXT NOT NULL UNIQUE,
  customer_user_id INTEGER,
  customer_name TEXT,
  provider_user_id INTEGER,
  provider_name TEXT,
  service_name TEXT,
  rating INTEGER NOT NULL,
  comment TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS provider_availability (
  id TEXT PRIMARY KEY,
  provider_user_id INTEGER NOT NULL,
  day_of_week TEXT NOT NULL,
  start_time TEXT NOT NULL,
  end_time TEXT NOT NULL,
  is_available INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS provider_service_areas (
  id TEXT PRIMARY KEY,
  provider_user_id INTEGER NOT NULL,
  area_name TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS provider_earnings (
  id TEXT PRIMARY KEY,
  provider_user_id INTEGER NOT NULL,
  booking_id TEXT,
  amount REAL NOT NULL,
  commission_amount REAL NOT NULL DEFAULT 0,
  net_amount REAL NOT NULL,
  status TEXT NOT NULL DEFAULT 'EARNED',
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS notifications_v2 (
  id TEXT PRIMARY KEY,
  user_id INTEGER,
  role TEXT,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  type TEXT NOT NULL DEFAULT 'general',
  is_read INTEGER NOT NULL DEFAULT 0,
  data TEXT,
  created_at TEXT NOT NULL
);
CREATE INDEX IF NOT EXISTS idx_notifications_user ON notifications_v2(user_id);

CREATE TABLE IF NOT EXISTS favorites_v2 (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  item_type TEXT NOT NULL,
  item_id TEXT NOT NULL,
  name TEXT,
  created_at TEXT NOT NULL,
  UNIQUE(user_id, item_type, item_id)
);

CREATE TABLE IF NOT EXISTS recently_viewed (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  service_id TEXT NOT NULL,
  viewed_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS coupons_v2 (
  id TEXT PRIMARY KEY,
  code TEXT NOT NULL UNIQUE,
  title TEXT,
  description TEXT,
  discount_type TEXT NOT NULL,
  discount_value REAL NOT NULL,
  min_booking_amount REAL NOT NULL DEFAULT 0,
  max_discount REAL,
  start_date TEXT,
  end_date TEXT,
  usage_limit INTEGER,
  per_customer_limit INTEGER,
  used_count INTEGER NOT NULL DEFAULT 0,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS coupon_usage_v2 (
  id TEXT PRIMARY KEY,
  coupon_code TEXT NOT NULL,
  user_id INTEGER,
  booking_id TEXT,
  discount_amount REAL NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS loyalty_points (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  points INTEGER NOT NULL,
  type TEXT NOT NULL,
  note TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS referrals (
  id TEXT PRIMARY KEY,
  referrer_user_id INTEGER NOT NULL,
  referred_name TEXT,
  referred_phone TEXT,
  code TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'PENDING',
  reward_amount REAL NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS memberships (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  plan_name TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'ACTIVE',
  price REAL NOT NULL DEFAULT 0,
  benefits TEXT,
  started_at TEXT NOT NULL,
  expires_at TEXT
);

CREATE TABLE IF NOT EXISTS amc_plans (
  id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  description TEXT,
  price REAL NOT NULL,
  duration_months INTEGER NOT NULL DEFAULT 12,
  services_included TEXT,
  is_active INTEGER NOT NULL DEFAULT 1,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS amc_subscriptions (
  id TEXT PRIMARY KEY,
  user_id INTEGER NOT NULL,
  plan_id TEXT NOT NULL,
  plan_name TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'ACTIVE',
  start_date TEXT NOT NULL,
  end_date TEXT NOT NULL,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS sos_reports (
  id TEXT PRIMARY KEY,
  user_id INTEGER,
  booking_id TEXT,
  type TEXT NOT NULL,
  description TEXT,
  status TEXT NOT NULL DEFAULT 'OPEN',
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS audit_logs_v2 (
  id TEXT PRIMARY KEY,
  actor_user_id INTEGER,
  actor_role TEXT,
  action TEXT NOT NULL,
  entity_type TEXT,
  entity_id TEXT,
  details TEXT,
  created_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS app_settings_v2 (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
