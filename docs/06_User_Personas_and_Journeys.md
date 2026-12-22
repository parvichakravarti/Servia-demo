# User Personas and Journeys

**Project:** Servia Software — On-Demand Home Services Platform  
**Document ID:** SERVIA-DOC-06  
**Version:** 1.0  
**Status:** Baseline specification (update during implementation)  
**Date:** 18 December 2026

## 1. Purpose

Maps primary personas and end-to-end journeys.

## 2. Scope and design baseline

Customer journey: select location, discover service, inspect inclusions and price, select address/slot, confirm booking, pay or choose supported payment mode, track provider, verify start OTP, receive completion proof, rate and review. Provider journey: register, submit KYC, wait for approval, set service area/availability, go online, accept/decline lead, navigate, verify start OTP, upload evidence, complete job, receive earnings and request payout. Admin journey: review operations, manage catalog and partners, monitor bookings, resolve disputes and reconcile finance.

## 3. Core platform decisions

- **Frontend:** Flutter and Dart, one codebase with role-aware Customer, Provider and Admin experiences.
- **Client state:** Riverpod (recommended).
- **Local persistence:** SQLite, preferably through Drift or an equivalent maintained abstraction.
- **Backend:** Java with Spring Boot, exposing versioned REST APIs.
- **Server database:** PostgreSQL is the authoritative online data store.
- **Web hosting:** Vercel hosts the Flutter Web static build. It does not replace the Java application host or PostgreSQL host.
- **Offline model:** SQLite is device-local cache plus durable outbox. It is not a second live central database and does not automatically replicate with PostgreSQL.
- **Integrations:** SMS OTP, payment gateway, Firebase Cloud Messaging, maps/geocoding, private object storage and optional real-time transport.
- **Currency and market:** INR / India-first assumptions; confirm taxes, privacy, payment and consumer obligations with qualified advisors.

## 4. Functional design guidance

1. Treat the backend as authoritative for identity, role permissions, pricing, service availability, dispatch, booking state, payment state, commission and payouts.
2. Validate ownership and role on every protected API, not only in the Flutter navigation.
3. Use stable IDs, timestamps, idempotency keys and audit history for important commands.
4. Distinguish demo data and sandbox integrations from production behavior.
5. Provide loading, empty, error, offline, pending-sync and success states in the UI.
6. Keep personal information and uploaded documents private and accessible only to authorized actors.

## 5. Quality and security requirements

- Use HTTPS for all remote traffic.
- Keep credentials and signing keys out of source control and frontend bundles.
- Validate all inputs on the server.
- Apply rate limits to OTP, login, search, uploads and sensitive operations.
- Use database constraints and transactions for booking and financial invariants.
- Redact tokens, OTPs, payment data and sensitive documents from logs.
- Test migrations, retries, duplicate requests, concurrency and recovery paths.

## 6. Deliverables and verification

The implementation team should produce the relevant diagrams, API schemas, migration scripts, source modules, automated tests, screenshots, runbooks and evidence described by this document. A requirement is not complete merely because a screen or button exists; the full client/API/database workflow must work and be tested.

## 7. Open decisions to confirm

- Exact OTP/SMS vendor and sender registration.
- Payment gateway, settlement model and supported payment methods.
- Maps provider, API key restrictions and location retention.
- Hosting provider/region for Spring Boot and PostgreSQL.
- Tax invoice requirements and commission calculation basis.
- KYC provider, document retention and review policy.
- Cancellation/refund rules and customer/provider dispute policy.
- Launch cities, service-area granularity and expected traffic.
- Supported Android/iOS/browser versions and release targets.

## 8. Change history

| Version | Date | Change |
|---|---|---|
| 1.0 | 18-Dec-2026 | Initial Servia documentation baseline |
