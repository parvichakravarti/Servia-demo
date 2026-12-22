-- Servia Full Relational Schema (PostgreSQL & H2 PostgreSQL-mode compatible)
-- Uses UUID string primary keys (VARCHAR(36)) for offline-first idempotency and multi-platform portability.

CREATE TABLE IF NOT EXISTS roles (
    id VARCHAR(36) PRIMARY KEY,
    name VARCHAR(50) NOT NULL UNIQUE,
    description VARCHAR(255),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS users (
    id VARCHAR(36) PRIMARY KEY,
    username VARCHAR(64) NOT NULL UNIQUE,
    full_name VARCHAR(120) NOT NULL,
    email VARCHAR(160),
    phone VARCHAR(20) NOT NULL UNIQUE,
    password_hash VARCHAR(255) NOT NULL,
    avatar_url VARCHAR(500),
    preferred_language VARCHAR(10) NOT NULL DEFAULT 'en',
    city VARCHAR(80) NOT NULL DEFAULT 'Gurgaon',
    account_status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    failed_login_attempts INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_users_phone ON users(phone);
CREATE INDEX IF NOT EXISTS idx_users_status ON users(account_status);

CREATE TABLE IF NOT EXISTS user_roles (
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    role_id VARCHAR(36) NOT NULL REFERENCES roles(id) ON DELETE CASCADE,
    PRIMARY KEY (user_id, role_id)
);

CREATE TABLE IF NOT EXISTS refresh_tokens (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    token_hash VARCHAR(255) NOT NULL UNIQUE,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    revoked BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS corporate_accounts (
    id VARCHAR(36) PRIMARY KEY,
    owner_user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    company_name VARCHAR(160) NOT NULL,
    gst_number_demo VARCHAR(40),
    city VARCHAR(80) NOT NULL,
    credit_limit_demo NUMERIC(12, 2) NOT NULL DEFAULT 50000.00,
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS family_accounts (
    id VARCHAR(36) PRIMARY KEY,
    owner_user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    family_name VARCHAR(120) NOT NULL,
    member_phones_json TEXT NOT NULL DEFAULT '[]',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS customers (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    loyalty_tier VARCHAR(32) NOT NULL DEFAULT 'SILVER',
    referral_code VARCHAR(32) NOT NULL UNIQUE,
    referred_by_code VARCHAR(32),
    corporate_account_id VARCHAR(36) REFERENCES corporate_accounts(id),
    family_account_id VARCHAR(36) REFERENCES family_accounts(id),
    emergency_contact_phone VARCHAR(20),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS providers (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    business_name VARCHAR(160) NOT NULL,
    bio TEXT,
    experience_years INTEGER NOT NULL DEFAULT 1,
    service_city VARCHAR(80) NOT NULL DEFAULT 'Gurgaon',
    service_area VARCHAR(160) NOT NULL DEFAULT 'DLF Phase 3',
    latitude DOUBLE PRECISION NOT NULL DEFAULT 28.4946,
    longitude DOUBLE PRECISION NOT NULL DEFAULT 77.0895,
    verification_status VARCHAR(32) NOT NULL DEFAULT 'PENDING_VERIFICATION',
    background_verified BOOLEAN NOT NULL DEFAULT FALSE,
    verified_badge BOOLEAN NOT NULL DEFAULT FALSE,
    online_available BOOLEAN NOT NULL DEFAULT TRUE,
    rating_avg NUMERIC(3, 2) NOT NULL DEFAULT 4.80,
    total_reviews INTEGER NOT NULL DEFAULT 0,
    completed_jobs INTEGER NOT NULL DEFAULT 0,
    cancelled_jobs INTEGER NOT NULL DEFAULT 0,
    accepted_jobs INTEGER NOT NULL DEFAULT 0,
    total_offers INTEGER NOT NULL DEFAULT 0,
    ranking_score NUMERIC(6, 2) NOT NULL DEFAULT 80.00,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_providers_city_status ON providers(service_city, verification_status);
CREATE INDEX IF NOT EXISTS idx_providers_online ON providers(online_available);

CREATE TABLE IF NOT EXISTS provider_kyc (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id) ON DELETE CASCADE,
    doc_type VARCHAR(32) NOT NULL,
    doc_number_masked VARCHAR(64),
    file_name VARCHAR(255) NOT NULL,
    storage_key VARCHAR(255) NOT NULL,
    mime_type VARCHAR(100) NOT NULL DEFAULT 'application/pdf',
    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    reviewer_id VARCHAR(36) REFERENCES users(id),
    review_notes TEXT,
    reviewed_at TIMESTAMP WITH TIME ZONE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS service_categories (
    id VARCHAR(36) PRIMARY KEY,
    slug VARCHAR(64) NOT NULL UNIQUE,
    name VARCHAR(120) NOT NULL,
    description TEXT,
    icon_key VARCHAR(64) NOT NULL DEFAULT 'home_repair_service',
    color_hex VARCHAR(16) NOT NULL DEFAULT '#FFEAD9',
    display_order INTEGER NOT NULL DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS provider_skills (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id) ON DELETE CASCADE,
    category_id VARCHAR(36) NOT NULL REFERENCES service_categories(id),
    skill_name VARCHAR(120) NOT NULL,
    certified BOOLEAN NOT NULL DEFAULT FALSE
);

CREATE TABLE IF NOT EXISTS provider_availability (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id) ON DELETE CASCADE,
    day_of_week VARCHAR(16) NOT NULL,
    start_time VARCHAR(10) NOT NULL DEFAULT '09:00',
    end_time VARCHAR(10) NOT NULL DEFAULT '20:00',
    break_start VARCHAR(10) DEFAULT '13:00',
    break_end VARCHAR(10) DEFAULT '14:00',
    is_leave BOOLEAN NOT NULL DEFAULT FALSE,
    leave_date VARCHAR(20),
    leave_reason VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS provider_attendance (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id) ON DELETE CASCADE,
    attendance_date VARCHAR(20) NOT NULL,
    check_in_at TIMESTAMP WITH TIME ZONE,
    check_out_at TIMESTAMP WITH TIME ZONE,
    status VARCHAR(24) NOT NULL DEFAULT 'PRESENT',
    notes VARCHAR(255)
);

CREATE TABLE IF NOT EXISTS service_areas (
    id VARCHAR(36) PRIMARY KEY,
    city VARCHAR(80) NOT NULL,
    area_name VARCHAR(120) NOT NULL,
    postal_code VARCHAR(16),
    latitude DOUBLE PRECISION NOT NULL,
    longitude DOUBLE PRECISION NOT NULL,
    radius_km DOUBLE PRECISION NOT NULL DEFAULT 15.0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS services (
    id VARCHAR(36) PRIMARY KEY,
    category_id VARCHAR(36) NOT NULL REFERENCES service_categories(id),
    slug VARCHAR(80) NOT NULL UNIQUE,
    name VARCHAR(160) NOT NULL,
    short_description VARCHAR(255),
    description TEXT NOT NULL,
    inclusions_json TEXT NOT NULL DEFAULT '[]',
    exclusions_json TEXT NOT NULL DEFAULT '[]',
    base_price NUMERIC(12, 2) NOT NULL,
    duration_minutes INTEGER NOT NULL DEFAULT 45,
    warranty_days INTEGER NOT NULL DEFAULT 30,
    warranty_terms VARCHAR(255),
    image_url VARCHAR(500),
    rating_avg NUMERIC(3, 2) NOT NULL DEFAULT 4.80,
    review_count INTEGER NOT NULL DEFAULT 0,
    popular BOOLEAN NOT NULL DEFAULT FALSE,
    recommended BOOLEAN NOT NULL DEFAULT FALSE,
    emergency_supported BOOLEAN NOT NULL DEFAULT FALSE,
    dynamic_pricing_factor NUMERIC(5, 2) NOT NULL DEFAULT 1.00,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_services_category ON services(category_id);
CREATE INDEX IF NOT EXISTS idx_services_active ON services(active);

CREATE TABLE IF NOT EXISTS pricing_rules (
    id VARCHAR(36) PRIMARY KEY,
    name VARCHAR(120) NOT NULL,
    city VARCHAR(80),
    category_id VARCHAR(36) REFERENCES service_categories(id),
    rule_type VARCHAR(32) NOT NULL,
    multiplier NUMERIC(5, 2) NOT NULL DEFAULT 1.00,
    flat_surcharge NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS addresses (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    label VARCHAR(24) NOT NULL DEFAULT 'HOME',
    line1 VARCHAR(255) NOT NULL,
    line2 VARCHAR(255),
    landmark VARCHAR(160),
    city VARCHAR(80) NOT NULL,
    postal_code VARCHAR(16),
    latitude DOUBLE PRECISION NOT NULL DEFAULT 28.4946,
    longitude DOUBLE PRECISION NOT NULL DEFAULT 77.0895,
    instructions VARCHAR(255),
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_addresses_user ON addresses(user_id);

CREATE TABLE IF NOT EXISTS bookings (
    id VARCHAR(36) PRIMARY KEY,
    booking_number VARCHAR(32) NOT NULL UNIQUE,
    client_booking_id VARCHAR(64) UNIQUE,
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    provider_id VARCHAR(36) REFERENCES providers(id),
    service_id VARCHAR(36) NOT NULL REFERENCES services(id),
    category_id VARCHAR(36) NOT NULL REFERENCES service_categories(id),
    address_id VARCHAR(36) REFERENCES addresses(id),
    service_name VARCHAR(200) NOT NULL,
    category_name VARCHAR(120) NOT NULL,
    city VARCHAR(80) NOT NULL,
    address_snapshot TEXT NOT NULL,
    latitude DOUBLE PRECISION NOT NULL DEFAULT 28.4946,
    longitude DOUBLE PRECISION NOT NULL DEFAULT 77.0895,
    scheduled_date VARCHAR(20) NOT NULL,
    slot_label VARCHAR(80) NOT NULL,
    instructions TEXT,
    booking_type VARCHAR(24) NOT NULL DEFAULT 'STANDARD',
    recurrence_pattern VARCHAR(32),
    is_emergency BOOLEAN NOT NULL DEFAULT FALSE,
    base_amount NUMERIC(12, 2) NOT NULL,
    surcharge_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    discount_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    tax_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    total_amount NUMERIC(12, 2) NOT NULL,
    coupon_code VARCHAR(40),
    status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    cancellation_reason VARCHAR(255),
    rejection_reason VARCHAR(255),
    warranty_expires_at TIMESTAMP WITH TIME ZONE,
    sync_status VARCHAR(24) NOT NULL DEFAULT 'SYNCED',
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_bookings_customer ON bookings(customer_id);
CREATE INDEX IF NOT EXISTS idx_bookings_provider ON bookings(provider_id);
CREATE INDEX IF NOT EXISTS idx_bookings_status ON bookings(status);
CREATE INDEX IF NOT EXISTS idx_bookings_created ON bookings(created_at DESC);

CREATE TABLE IF NOT EXISTS booking_status_history (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
    from_status VARCHAR(32),
    to_status VARCHAR(32) NOT NULL,
    changed_by_user_id VARCHAR(36) REFERENCES users(id),
    actor_role VARCHAR(32) NOT NULL,
    reason VARCHAR(255),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS booking_assignments (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id),
    assignment_mode VARCHAR(24) NOT NULL DEFAULT 'AUTO',
    match_score NUMERIC(6, 2) NOT NULL DEFAULT 0.00,
    status VARCHAR(24) NOT NULL DEFAULT 'OFFERED',
    rejection_reason VARCHAR(255),
    assigned_by_user_id VARCHAR(36) REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    responded_at TIMESTAMP WITH TIME ZONE
);

CREATE TABLE IF NOT EXISTS booking_otp (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE CASCADE,
    otp_code VARCHAR(10) NOT NULL,
    verified BOOLEAN NOT NULL DEFAULT FALSE,
    attempts INTEGER NOT NULL DEFAULT 0,
    generated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    verified_at TIMESTAMP WITH TIME ZONE
);

CREATE TABLE IF NOT EXISTS booking_photos (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
    photo_type VARCHAR(24) NOT NULL,
    file_name VARCHAR(255) NOT NULL,
    storage_key VARCHAR(255) NOT NULL,
    caption VARCHAR(255),
    uploaded_by_user_id VARCHAR(36) REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS reviews (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE CASCADE,
    service_id VARCHAR(36) NOT NULL REFERENCES services(id),
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    provider_id VARCHAR(36) REFERENCES providers(id),
    rating INTEGER NOT NULL,
    comment TEXT,
    photo_url VARCHAR(500),
    reported BOOLEAN NOT NULL DEFAULT FALSE,
    report_reason VARCHAR(255),
    moderation_status VARCHAR(24) NOT NULL DEFAULT 'PUBLISHED',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS favourites (
    id VARCHAR(36) PRIMARY KEY,
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    service_id VARCHAR(36) REFERENCES services(id) ON DELETE CASCADE,
    provider_id VARCHAR(36) REFERENCES providers(id) ON DELETE CASCADE,
    fav_type VARCHAR(20) NOT NULL DEFAULT 'SERVICE',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS coupons (
    id VARCHAR(36) PRIMARY KEY,
    code VARCHAR(40) NOT NULL UNIQUE,
    title VARCHAR(120) NOT NULL,
    description VARCHAR(255),
    discount_type VARCHAR(16) NOT NULL DEFAULT 'PERCENT',
    discount_value NUMERIC(12, 2) NOT NULL,
    min_booking_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    max_discount_amount NUMERIC(12, 2) NOT NULL DEFAULT 500.00,
    start_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    usage_limit INTEGER NOT NULL DEFAULT 1000,
    used_count INTEGER NOT NULL DEFAULT 0,
    active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS coupon_usage (
    id VARCHAR(36) PRIMARY KEY,
    coupon_id VARCHAR(36) NOT NULL REFERENCES coupons(id),
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id),
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    discount_applied NUMERIC(12, 2) NOT NULL,
    used_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS demo_payments (
    id VARCHAR(36) PRIMARY KEY,
    idempotency_key VARCHAR(64) NOT NULL UNIQUE,
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id) ON DELETE CASCADE,
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    method VARCHAR(32) NOT NULL,
    amount NUMERIC(12, 2) NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'PENDING',
    gateway_ref VARCHAR(100) NOT NULL,
    failure_reason VARCHAR(255),
    demo_mode BOOLEAN NOT NULL DEFAULT TRUE,
    real_money_charged BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS demo_refunds (
    id VARCHAR(36) PRIMARY KEY,
    payment_id VARCHAR(36) NOT NULL REFERENCES demo_payments(id),
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id),
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    amount NUMERIC(12, 2) NOT NULL,
    reason TEXT NOT NULL,
    status VARCHAR(32) NOT NULL DEFAULT 'REQUESTED',
    admin_notes TEXT,
    reviewed_by_user_id VARCHAR(36) REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS demo_invoices (
    id VARCHAR(36) PRIMARY KEY,
    invoice_number VARCHAR(40) NOT NULL UNIQUE,
    booking_id VARCHAR(36) NOT NULL UNIQUE REFERENCES bookings(id),
    payment_id VARCHAR(36) REFERENCES demo_payments(id),
    customer_name VARCHAR(120) NOT NULL,
    provider_name VARCHAR(160),
    service_name VARCHAR(200) NOT NULL,
    subtotal_amount NUMERIC(12, 2) NOT NULL,
    discount_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    tax_rate_percent NUMERIC(5, 2) NOT NULL DEFAULT 18.00,
    tax_amount NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    total_amount NUMERIC(12, 2) NOT NULL,
    demo_label VARCHAR(80) NOT NULL DEFAULT 'DEMO / TEST INVOICE - NO REAL CHARGE',
    issued_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS wallets_demo (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL UNIQUE REFERENCES users(id) ON DELETE CASCADE,
    balance NUMERIC(12, 2) NOT NULL DEFAULT 0.00,
    currency VARCHAR(8) NOT NULL DEFAULT 'INR',
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS wallet_transactions_demo (
    id VARCHAR(36) PRIMARY KEY,
    wallet_id VARCHAR(36) NOT NULL REFERENCES wallets_demo(id) ON DELETE CASCADE,
    tx_type VARCHAR(16) NOT NULL,
    amount NUMERIC(12, 2) NOT NULL,
    title VARCHAR(160) NOT NULL,
    reference_id VARCHAR(64),
    demo_mode BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS loyalty_points (
    id VARCHAR(36) PRIMARY KEY,
    customer_id VARCHAR(36) NOT NULL UNIQUE REFERENCES customers(id) ON DELETE CASCADE,
    points_balance INTEGER NOT NULL DEFAULT 0,
    lifetime_earned INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS loyalty_transactions (
    id VARCHAR(36) PRIMARY KEY,
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id) ON DELETE CASCADE,
    points_delta INTEGER NOT NULL,
    reason VARCHAR(160) NOT NULL,
    reference_id VARCHAR(64),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS notifications (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    title VARCHAR(160) NOT NULL,
    body TEXT NOT NULL,
    category VARCHAR(32) NOT NULL DEFAULT 'BOOKING',
    reference_id VARCHAR(64),
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    channel VARCHAR(24) NOT NULL DEFAULT 'IN_APP_DEMO',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS notification_preferences (
    user_id VARCHAR(36) PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
    booking_updates BOOLEAN NOT NULL DEFAULT TRUE,
    promotions BOOLEAN NOT NULL DEFAULT TRUE,
    reminders BOOLEAN NOT NULL DEFAULT TRUE,
    chat_messages BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS chat_conversations (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL UNIQUE REFERENCES bookings(id) ON DELETE CASCADE,
    customer_user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    provider_user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    masked_customer_phone VARCHAR(24) NOT NULL,
    masked_provider_phone VARCHAR(24) NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS chat_messages (
    id VARCHAR(36) PRIMARY KEY,
    conversation_id VARCHAR(36) NOT NULL REFERENCES chat_conversations(id) ON DELETE CASCADE,
    sender_user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    sender_role VARCHAR(24) NOT NULL,
    message_text TEXT NOT NULL,
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS support_tickets (
    id VARCHAR(36) PRIMARY KEY,
    ticket_number VARCHAR(32) NOT NULL UNIQUE,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    user_role VARCHAR(24) NOT NULL,
    booking_id VARCHAR(36) REFERENCES bookings(id),
    category VARCHAR(40) NOT NULL,
    subject VARCHAR(200) NOT NULL,
    description TEXT NOT NULL,
    attachment_key VARCHAR(255),
    status VARCHAR(24) NOT NULL DEFAULT 'OPEN',
    assigned_admin_id VARCHAR(36) REFERENCES users(id),
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS support_messages (
    id VARCHAR(36) PRIMARY KEY,
    ticket_id VARCHAR(36) NOT NULL REFERENCES support_tickets(id) ON DELETE CASCADE,
    sender_user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    sender_role VARCHAR(24) NOT NULL,
    message_text TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS provider_earnings_demo (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id),
    booking_id VARCHAR(36) NOT NULL UNIQUE REFERENCES bookings(id),
    gross_amount NUMERIC(12, 2) NOT NULL,
    commission_percent NUMERIC(5, 2) NOT NULL,
    commission_amount NUMERIC(12, 2) NOT NULL,
    net_amount NUMERIC(12, 2) NOT NULL,
    payout_status VARCHAR(24) NOT NULL DEFAULT 'PENDING',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS provider_payouts_demo (
    id VARCHAR(36) PRIMARY KEY,
    provider_id VARCHAR(36) NOT NULL REFERENCES providers(id),
    amount NUMERIC(12, 2) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'PROCESSED_DEMO',
    reference_code VARCHAR(64) NOT NULL,
    demo_mode BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS memberships_demo (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    plan_code VARCHAR(32) NOT NULL,
    plan_name VARCHAR(120) NOT NULL,
    discount_percent INTEGER NOT NULL DEFAULT 15,
    price_demo NUMERIC(12, 2) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    started_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL
);

CREATE TABLE IF NOT EXISTS amc_plans (
    id VARCHAR(36) PRIMARY KEY,
    name VARCHAR(140) NOT NULL,
    category_id VARCHAR(36) NOT NULL REFERENCES service_categories(id),
    description TEXT NOT NULL,
    visits_included INTEGER NOT NULL DEFAULT 4,
    duration_months INTEGER NOT NULL DEFAULT 12,
    price NUMERIC(12, 2) NOT NULL,
    active BOOLEAN NOT NULL DEFAULT TRUE
);

CREATE TABLE IF NOT EXISTS amc_subscriptions (
    id VARCHAR(36) PRIMARY KEY,
    plan_id VARCHAR(36) NOT NULL REFERENCES amc_plans(id),
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    visits_remaining INTEGER NOT NULL DEFAULT 4,
    started_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL
);

CREATE TABLE IF NOT EXISTS referrals_demo (
    id VARCHAR(36) PRIMARY KEY,
    referrer_customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    referred_phone VARCHAR(20) NOT NULL,
    referral_code VARCHAR(32) NOT NULL,
    reward_points INTEGER NOT NULL DEFAULT 250,
    status VARCHAR(24) NOT NULL DEFAULT 'INVITED',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS insurance_claims_demo (
    id VARCHAR(36) PRIMARY KEY,
    booking_id VARCHAR(36) NOT NULL REFERENCES bookings(id),
    customer_id VARCHAR(36) NOT NULL REFERENCES customers(id),
    claim_number VARCHAR(32) NOT NULL UNIQUE,
    incident_summary TEXT NOT NULL,
    claim_amount_demo NUMERIC(12, 2) NOT NULL,
    status VARCHAR(24) NOT NULL DEFAULT 'SUBMITTED',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS sos_alerts (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    user_role VARCHAR(24) NOT NULL,
    booking_id VARCHAR(36) REFERENCES bookings(id),
    latitude DOUBLE PRECISION NOT NULL DEFAULT 28.4946,
    longitude DOUBLE PRECISION NOT NULL DEFAULT 77.0895,
    notes VARCHAR(255),
    status VARCHAR(24) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS fraud_flags (
    id VARCHAR(36) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL REFERENCES users(id),
    rule_code VARCHAR(64) NOT NULL,
    severity VARCHAR(20) NOT NULL DEFAULT 'MEDIUM',
    details TEXT NOT NULL,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS app_settings (
    setting_key VARCHAR(80) PRIMARY KEY,
    setting_value VARCHAR(255) NOT NULL,
    description VARCHAR(255),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS notification_templates (
    template_key VARCHAR(80) PRIMARY KEY,
    title_template VARCHAR(160) NOT NULL,
    body_template TEXT NOT NULL,
    channel VARCHAR(24) NOT NULL DEFAULT 'PUSH_DEMO',
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS audit_logs (
    id VARCHAR(36) PRIMARY KEY,
    actor_user_id VARCHAR(36),
    actor_role VARCHAR(32) NOT NULL,
    action VARCHAR(80) NOT NULL,
    entity_type VARCHAR(64) NOT NULL,
    entity_id VARCHAR(64),
    details TEXT,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_audit_logs_created ON audit_logs(created_at DESC);

CREATE TABLE IF NOT EXISTS sync_receipts (
    client_event_id VARCHAR(64) PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL,
    event_type VARCHAR(80) NOT NULL,
    status VARCHAR(24) NOT NULL,
    server_entity_id VARCHAR(64),
    message VARCHAR(255),
    processed_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT CURRENT_TIMESTAMP
);
