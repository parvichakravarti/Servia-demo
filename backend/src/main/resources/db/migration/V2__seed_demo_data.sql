-- Servia Seed Reference Data (Roles, Categories, Services, Cities, Coupons, AMC Plans, Settings)
-- Demo user accounts with BCrypt hashes are seeded idempotently by DemoDataSeeder.java.

INSERT INTO roles (id, name, description) VALUES
('role-cust-0001', 'ROLE_CUSTOMER', 'Home services customer portal access'),
('role-prov-0002', 'ROLE_PROVIDER', 'Service partner portal access'),
('role-admn-0003', 'ROLE_ADMIN', 'Platform administrator portal access');

INSERT INTO service_categories (id, slug, name, description, icon_key, color_hex, display_order, active) VALUES
('cat-elec-01', 'electrician', 'Electrician', 'Wiring, MCB, switches, fans, lights and inverter installation', 'electrical_services', '#FFF2C7', 1, TRUE),
('cat-plum-02', 'plumbing', 'Plumbing', 'Leakage repair, taps, pipes, bathroom fittings and drainage', 'plumbing', '#FFE6EC', 2, TRUE),
('cat-cln-03', 'cleaning', 'Cleaning', 'Full home, kitchen, bathroom, sofa and carpet deep cleaning', 'cleaning_services', '#FFEAD9', 3, TRUE),
('cat-ac-04', 'ac-repair', 'AC Repair & Maintenance', 'Foam-jet AC service, gas refill, installation and PCB check', 'ac_unit', '#E2F2FF', 4, TRUE),
('cat-app-05', 'appliance-repair', 'Appliance Repair', 'RO purifier, washing machine, refrigerator and microwave care', 'kitchen', '#E4F7F4', 5, TRUE),
('cat-pnt-06', 'painting', 'Painting', 'Interior/exterior wall painting, waterproofing and texture finishes', 'format_paint', '#FDE8D7', 6, TRUE),
('cat-crp-07', 'carpenter', 'Carpenter', 'Furniture repair, door locks, hinges, modular shelf fitting', 'carpenter', '#EFE5DC', 7, TRUE),
('cat-pst-08', 'pest-control', 'Pest Control', 'Cockroach, termite, bed-bug and general home pest treatment', 'pest_control', '#F2E8FF', 8, TRUE),
('cat-sln-09', 'salon-beauty', 'Salon & Beauty', 'At-home grooming, haircut, facial and spa therapies', 'spa', '#FCE4EC', 9, TRUE),
('cat-oth-10', 'other-services', 'Other Home Services', 'Disinfection, smart lock setup, handyman and society maintenance', 'home_repair_service', '#E8EAF6', 10, TRUE);

INSERT INTO service_areas (id, city, area_name, postal_code, latitude, longitude, radius_km, active) VALUES
('area-ggn-01', 'Gurgaon', 'DLF Phase 3', '122002', 28.4946, 77.0895, 18.0, TRUE),
('area-ggn-02', 'Gurgaon', 'Sector 29 & Golf Course Road', '122009', 28.4697, 77.0630, 18.0, TRUE),
('area-del-01', 'Delhi', 'South Extension & Saket', '110017', 28.5245, 77.2066, 20.0, TRUE),
('area-noi-01', 'Noida', 'Sector 62 & Indirapuram', '201309', 28.6279, 77.3649, 18.0, TRUE),
('area-mum-01', 'Mumbai', 'Bandra & Andheri West', '400050', 19.0596, 72.8295, 20.0, TRUE),
('area-pun-01', 'Pune', 'Kothrud & Baner', '411038', 18.5074, 73.8077, 18.0, TRUE),
('area-blr-01', 'Bengaluru', 'Indiranagar & Koramangala', '560038', 12.9784, 77.6408, 20.0, TRUE);

INSERT INTO services (id, category_id, slug, name, short_description, description, inclusions_json, exclusions_json, base_price, duration_minutes, warranty_days, warranty_terms, rating_avg, review_count, popular, recommended, emergency_supported, dynamic_pricing_factor, active) VALUES
('svc-ac-deep', 'cat-ac-04', 'ac-deep-cleaning', 'AC Deep Cleaning & Service', 'Foam-jet coil wash, filter clean & cooling check', 'Complete split/window AC foam-jet indoor & outdoor cleaning with drain line flush, airflow check and temperature verification.', '["Foam-jet indoor coil wash","Blower & filter sanitization","Drain pipe flush & leak check","30-day service warranty"]', '["Gas top-up if refrigerant is empty","Spare PCB or compressor parts"]', 599.00, 45, 30, '30-day free re-visit on cooling or water leakage issues', 4.92, 1420, TRUE, TRUE, TRUE, 1.00, TRUE),
('svc-sofa-cln', 'cat-cln-03', 'sofa-carpet-cleaning', 'Sofa & Carpet Deep Cleaning', 'Injection-extraction shampooing & sanitization', 'Deep fabric shampooing, stain spot-treatment, vacuum extraction and quick-dry finish for 5-seater sofas or living room carpets.', '["Dry vacuuming & dust extraction","Fabric-safe shampoo treatment","Wet extraction & sanitizing"]', '["Leather re-dyeing","Permanent ink/bleach stains"]', 899.00, 90, 15, '15-day odour & spot satisfaction check', 4.84, 980, TRUE, TRUE, FALSE, 1.00, TRUE),
('svc-elec-exp', 'cat-elec-01', 'expert-electrician', 'Expert Electrician Visit', 'Switches, MCB, ceiling fan & wiring inspection', 'Background-verified electrician for switchboard repair, ceiling fan mounting, MCB trip diagnostics and appliance socket fixes.', '["Safety voltage & earthing test","Up to 2 switch/fan fixes labor","Post-work cleanup"]', '["Concealed wall chiselling","Cost of new MCB/cables"]', 249.00, 30, 30, '30-day workmanship warranty on installed parts', 4.90, 2310, TRUE, TRUE, TRUE, 1.00, TRUE),
('svc-plumb-fix', 'cat-plum-02', 'plumbing-leakage-repair', 'Plumbing & Leakage Repair', 'Tap, mixer, flush tank & pipe leakage fix', 'Quick diagnosis and repair of dripping taps, sink traps, flush valves and bathroom pipeline leakages.', '["Leakage pressure check","Washer/cartridge replacement labor","Drainage flow verification"]', '["Tile breaking / civil waterproofing","Cost of new sanitaryware"]', 299.00, 30, 30, '30-day leak-free workmanship guarantee', 4.81, 860, TRUE, FALSE, TRUE, 1.00, TRUE),
('svc-ro-srv', 'cat-app-05', 'ro-water-purifier-service', 'RO Water Purifier Service', 'Sediment/carbon filter clean & TDS calibration', 'Comprehensive RO + UV purifier servicing including membrane check, tank sanitization and TDS meter testing.', '["TDS & pH check","Pre-filter & tank sanitization","Leak & pump pressure test"]', '["RO membrane/UV lamp hardware cost"]', 449.00, 40, 30, '30-day leakage and TDS calibration support', 4.75, 740, FALSE, TRUE, FALSE, 1.00, TRUE),
('svc-pest-full', 'cat-pst-08', 'full-home-pest-control', 'Full Home Pest Control', 'Odourless gel & spray treatment for 2-3 BHK', 'Child- and pet-friendly herbal gel and residual spray treatment targeting cockroaches, ants and silverfish.', '["Gel baiting in kitchen cabinets","Perimeter herbal spray","15-day follow-up inspection"]', '["Wood-borer/termite drilling treatment"]', 1199.00, 60, 90, '90-day pest-free re-service warranty', 4.88, 512, TRUE, FALSE, FALSE, 1.00, TRUE),
('svc-paint-room', 'cat-pnt-06', 'room-express-painting', 'Express Wall Painting & Touchup', 'Dust-free sanding, primer & low-VOC coat', 'Single room refresh with furniture masking, putty touchup, primer coat and 2 coats of washable emulsion.', '["Floor & furniture masking","Minor crack putty fill","2 coats finish labor"]', '["Scaffolding for >12ft exterior walls"]', 2499.00, 240, 180, '6-month flaking & finish warranty', 4.78, 310, FALSE, TRUE, FALSE, 1.00, TRUE),
('svc-carp-fix', 'cat-crp-07', 'carpenter-furniture-care', 'Carpenter & Door Lock Care', 'Hinges, wardrobe channels, locks & shelves', 'Skilled carpenter for door alignment, smart/mortise lock fitting, drawer channels and wall shelf mounting.', '["Precision alignment & drill setup","Standard screw/anchor fasteners"]', '["Custom full-kitchen modular build"]', 349.00, 45, 30, '30-day fitting alignment warranty', 4.83, 450, FALSE, FALSE, FALSE, 1.00, TRUE),
('svc-salon-home', 'cat-sln-09', 'salon-grooming-at-home', 'Salon & Glow Facial at Home', 'Hygienic single-use kits & certified stylists', 'Relaxing salon grooming package at home with sanitized tools, single-use disposables and herbal skincare.', '["Single-use disposable kit","Detan & glow facial","Cleanup after session"]', '["Bridal airbrush makeup"]', 999.00, 75, 7, '7-day service satisfaction support', 4.89, 690, TRUE, TRUE, FALSE, 1.00, TRUE),
('svc-other-lock', 'cat-oth-10', 'smart-home-handyman', 'Smart Lock & Home Setup', 'Video doorbell, smart lock & TV wall mount', 'Trained technician for smart door lock setup, Wi-Fi doorbell installation and heavy TV wall mounting.', '["Laser level mounting","App pairing walkthrough","Safety load test"]', '["Smart device hardware purchase"]', 649.00, 60, 30, '30-day installation warranty', 4.86, 285, FALSE, TRUE, FALSE, 1.00, TRUE);

INSERT INTO pricing_rules (id, name, city, category_id, rule_type, multiplier, flat_surcharge, active) VALUES
('rule-emg-01', 'Emergency Express Dispatch', NULL, NULL, 'EMERGENCY', 1.00, 149.00, TRUE),
('rule-peak-02', 'Weekend Peak Demand', 'Mumbai', NULL, 'PEAK_HOUR', 1.10, 0.00, TRUE);

INSERT INTO coupons (id, code, title, description, discount_type, discount_value, min_booking_amount, max_discount_amount, start_at, expires_at, usage_limit, used_count, active) VALUES
('cpn-first50', 'FIRST50', '50% Off First Home Service', 'Up to INR 200 off on your first Servia booking', 'PERCENT', 50.00, 199.00, 200.00, CURRENT_TIMESTAMP, TIMESTAMP '2028-12-31 23:59:59+00', 5000, 12, TRUE),
('cpn-servia100', 'SERVIA100', 'Flat INR 100 Off', 'Flat INR 100 off on orders above INR 499', 'FIXED', 100.00, 499.00, 100.00, CURRENT_TIMESTAMP, TIMESTAMP '2028-12-31 23:59:59+00', 5000, 8, TRUE),
('cpn-plus20', 'PLUS20', 'Servia Plus 20% Off', 'Special 20% discount for members', 'PERCENT', 20.00, 299.00, 300.00, CURRENT_TIMESTAMP, TIMESTAMP '2028-12-31 23:59:59+00', 5000, 3, TRUE);

INSERT INTO amc_plans (id, name, category_id, description, visits_included, duration_months, price, active) VALUES
('amc-ac-year', 'Annual AC Care Shield (4 Visits)', 'cat-ac-04', 'Four scheduled foam-jet AC services per year with priority emergency dispatch and zero visit fee.', 4, 12, 1899.00, TRUE),
('amc-home-care', 'Complete Home Plumbing & Electrical AMC', 'cat-elec-01', 'Six preventive electrical & plumbing inspection visits across 12 months.', 6, 12, 2499.00, TRUE),
('amc-ro-care', 'PureWater RO Annual Care Plan', 'cat-app-05', 'Three filter cleanings + TDS calibrations + priority breakdown visits.', 3, 12, 1199.00, TRUE);

INSERT INTO app_settings (setting_key, setting_value, description) VALUES
('platform.commission_percent', '15', 'Default demo platform commission percentage on completed bookings'),
('invoice.tax_rate_percent', '18', 'Simulated GST percentage shown on demo invoices'),
('cancellation.free_window_hours', '4', 'Hours before slot when customer cancellation is penalty-free'),
('cancellation.late_fee_inr', '99', 'Simulated late cancellation fee when cancelled within 4 hours'),
('tracking.demo_mode', 'true', 'Provider live GPS coordinates are simulated in demo mode'),
('payment.demo_mode', 'true', 'All payments, wallets, refunds and payouts operate in DEMO / TEST MODE only');

INSERT INTO notification_templates (template_key, title_template, body_template, channel) VALUES
('BOOKING_CREATED', 'Booking {{bookingNumber}} Created', 'Your booking for {{serviceName}} is scheduled for {{slot}}.', 'IN_APP_DEMO'),
('PROVIDER_ASSIGNED', 'Expert Assigned to {{bookingNumber}}', '{{providerName}} has been assigned to your booking.', 'IN_APP_DEMO'),
('JOB_COMPLETED', 'Service Completed - {{bookingNumber}}', 'Your service is complete. View your demo invoice and leave a review.', 'IN_APP_DEMO');
