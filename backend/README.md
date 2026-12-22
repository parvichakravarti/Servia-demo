# Servia Spring Boot API

Java 21 / Spring Boot 3.4.3 API. Run `mvn spring-boot:run`. Defaults to in-memory H2 for local demo. Configure PostgreSQL through `DATABASE_URL`, `DATABASE_USERNAME`, `DATABASE_PASSWORD`, and `DATABASE_DRIVER=org.postgresql.Driver`.

Endpoints: `/api/health`, `/api/auth/demo-login`, `/api/services`, `/api/bookings`, `/api/provider/leads`, `/api/admin/stats`, `/api/payments/demo`, `/api/reviews`, `/api/coupons/validate`.

This is a functional demo API, not a production payment/authentication system. See root README for required production hardening.
