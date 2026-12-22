-- Servia SQLite Local Offline-First Schema (Device Cache + Durable Sync Outbox)
-- IMPORTANT: Never store sensitive payment credentials (card numbers, UPI PINs, OTPs, bank tokens) or raw KYC documents in SQLite.

CREATE TABLE IF NOT EXISTS local_session (
    id TEXT PRIMARY KEY,
    user_id TEXT NOT NULL,
    username TEXT NOT NULL,
    full_name TEXT NOT NULL,
    phone TEXT NOT NULL,
    role TEXT NOT NULL,
    city TEXT NOT NULL DEFAULT 'Gurgaon',
    preferred_language TEXT NOT NULL DEFAULT 'en',
    access_token TEXT,
    refresh_token TEXT,
    updated_at TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS cached_categories (
    id TEXT PRIMARY KEY,
    slug TEXT NOT NULL,
    name TEXT NOT NULL,
    description TEXT,
    icon_key TEXT NOT NULL,
    color_hex TEXT NOT NULL,
    display_order INTEGER NOT NULL DEFAULT 0,
    active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS cached_services (
    id TEXT PRIMARY KEY,
    category_id TEXT NOT NULL,
    category_name TEXT NOT NULL,
    slug TEXT NOT NULL,
    name TEXT NOT NULL,
    short_description TEXT,
    description TEXT NOT NULL,
    inclusions_json TEXT NOT NULL,
    exclusions_json TEXT NOT NULL,
    base_price REAL NOT NULL,
    duration_minutes INTEGER NOT NULL,
    warranty_days INTEGER NOT NULL DEFAULT 30,
    warranty_terms TEXT,
    rating_avg REAL NOT NULL DEFAULT 4.8,
    review_count INTEGER NOT NULL DEFAULT 0,
    popular INTEGER NOT NULL DEFAULT 0,
    recommended INTEGER NOT NULL DEFAULT 0,
    emergency_supported INTEGER NOT NULL DEFAULT 0,
    active INTEGER NOT NULL DEFAULT 1
);

CREATE TABLE IF NOT EXISTS bookings (
    id TEXT PRIMARY KEY,
    booking_number TEXT,
    service_id TEXT,
    category_id TEXT,
    service_name TEXT NOT NULL,
    category TEXT NOT NULL,
    price REAL NOT NULL,
    discount_amount REAL NOT NULL DEFAULT 0,
    tax_amount REAL NOT NULL DEFAULT 0,
    total_amount REAL NOT NULL DEFAULT 0,
    city TEXT NOT NULL DEFAULT 'Gurgaon',
    scheduled_date TEXT,
    slot TEXT NOT NULL,
    address TEXT NOT NULL,
    instructions TEXT,
    coupon_code TEXT,
    is_emergency INTEGER NOT NULL DEFAULT 0,
    booking_type TEXT NOT NULL DEFAULT 'STANDARD',
    provider_name TEXT,
    status TEXT NOT NULL DEFAULT 'DRAFT',
    sync_status TEXT NOT NULL DEFAULT 'PENDING',
    server_confirmed INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT
);

CREATE TABLE IF NOT EXISTS sync_queue (
    id TEXT PRIMARY KEY,
    idempotency_key TEXT NOT NULL UNIQUE,
    entity_type TEXT NOT NULL,
    entity_id TEXT NOT NULL,
    event_type TEXT NOT NULL,
    payload TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'PENDING',
    attempts INTEGER NOT NULL DEFAULT 0,
    last_error TEXT,
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_sync_queue_status ON sync_queue(status, created_at);

CREATE TABLE IF NOT EXISTS outbox (
    id TEXT PRIMARY KEY,
    event_type TEXT NOT NULL,
    payload TEXT NOT NULL,
    created_at TEXT NOT NULL,
    attempts INTEGER DEFAULT 0
);

CREATE TABLE IF NOT EXISTS saved_addresses (
    id TEXT PRIMARY KEY,
    label TEXT NOT NULL,
    address TEXT NOT NULL,
    city TEXT NOT NULL DEFAULT 'Gurgaon',
    landmark TEXT,
    instructions TEXT,
    latitude REAL NOT NULL DEFAULT 28.4946,
    longitude REAL NOT NULL DEFAULT 77.0895,
    is_default INTEGER NOT NULL DEFAULT 0,
    sync_status TEXT NOT NULL DEFAULT 'SYNCED'
);

CREATE TABLE IF NOT EXISTS favorites (
    service_id TEXT PRIMARY KEY,
    fav_type TEXT NOT NULL DEFAULT 'SERVICE',
    created_at TEXT
);

CREATE TABLE IF NOT EXISTS cached_notifications (
    id TEXT PRIMARY KEY,
    title TEXT NOT NULL,
    body TEXT NOT NULL,
    category TEXT NOT NULL,
    is_read INTEGER NOT NULL DEFAULT 0,
    created_at TEXT NOT NULL
);
