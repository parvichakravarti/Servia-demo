# Implementation gap after incremental upgrade - updated 20 December 2026

This document replaces the earlier gap list. Most previously listed gaps are now implemented for the local SQLite demo; remaining production gaps are listed at the end.

## Implemented since the earlier gap list

- Stronger password storage (salted iterative SHA-256), local sessions, role tabs with mismatch rejection and enforced role-based authorization inside database/repository business rules.
- Provider registration/profile, KYC references, admin review lifecycle (approve/reject/suspend with confirmation for destructive actions), availability and online status.
- Provider job inbox, accept/decline, reassignment, arrive, OTP start, completion notes, cancellation, earnings (15% demo commission), reviews and invoice PDFs.
- Customer profile/address/favourites management, booking reschedule/rebook, payment history, wallet top-up, refund requests, membership/AMC, loyalty/referrals, SOS, support and chat/notifications.
- Coupon administration and checkout integration, coupon limits/expiry, loyalty crediting on completion.
- Admin CRUD for services/categories/coupons/users, provider management, manual assignment, booking filters/search, refunds, support, SOS/audit logs, announcements, clipboard JSON backup and summary PDF.
- SQLite-derived dashboards/charts for customer, provider and admin; responsive layouts and animations; loading/empty/error/success states; skeletons.
- Repository interfaces + SQLite implementations + Riverpod DI providers; typed models; shared validators; shared UI widgets; portal files split with `part`.
- Automated unit, model, validation, database, persistence, repository/workflow, PDF and widget tests (91 passing).

## Remaining gaps / not production-ready

- Real payment gateway integration, real refund settlement and payout/escrow ledger; current money flows are labelled local simulations.
- Real SMS/email OTP delivery and push notifications; OTP is a local demo value.
- Secure KYC/photo object storage, document upload service and real verification/moderation; current documents are local text/path references.
- Real-time chat/notifications/support synchronization across devices; current data is local SQLite only.
- GPS/live tracking/ETA, masked calling, maps and dispatch integrations.
- Production authentication hardening (Argon2id/bcrypt/scrypt, secure keystore, TLS/backend RBAC, rate limiting, observability).
- Admin backup restore/import workflow; only clipboard JSON export exists.
- Strict feature-first architecture refactor: shared domain/data live in `lib/core`, role UI in `lib/features`, and some portal screens call the shared SQLite data source directly. Repository interfaces and DI exist but are not used by every UI action.
- Cleanup/decision on preserved scaffold: `backend/`, `deployment/`, empty `.gitkeep` feature folders and unused `lib/core/network/servia_api.dart` / `http` dependency.
- Release builds and testing on Android, iOS, Windows, macOS, Linux, real tablets and low-end devices; only a Chrome debug smoke run was performed in the final pass.

## Release gate

Do not describe this archive as production-ready. It is a feature-complete local demo for the requested workflows, verified with the commands and results in `README.md`, `DELIVERY_STATUS.md` and `docs/99_Final_Implementation_and_Verification_Report.md`.
