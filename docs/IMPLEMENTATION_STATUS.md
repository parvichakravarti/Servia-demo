# Implementation status - 20 December 2026

## Implemented in this working copy

- Flutter app with Customer, Provider and Admin portals on one local SQLite database (`frontend/lib`).
- Three-tab login/registration with first-admin bootstrap, admin-created users, role-mismatch rejection, salted iterative SHA-256 password hashes, local sessions and blocked/deactivated account enforcement.
- Shared Material 3 design system with light/dark themes, fade + slide page transitions, hover/animated cards and nav, loading indicators, shimmer skeleton placeholders, responsive desktop sidebar / tablet rail / mobile bottom nav (with "More" sheet), responsive grids/forms/cards and styled success/error feedback.
- Customer: dashboard (welcome, search, categories, popular services, offers, upcoming/active bookings, quick actions, wallet, loyalty), catalogue search/favourites, addresses, booking sheet (schedule/slot/coupon/demo payment), bookings list with details/chat/cancel/reschedule/invoice/rebook/review, wallet top-up/payment history/refund requests, profile/password, membership/AMC, referrals/loyalty, SOS, support and notifications.
- Provider: dashboard with live earnings/availability/job stats/reviews, online switch, weekly availability editor, profile/KYC document references, job inbox, accept/decline, mark arrived, OTP verification, completion notes, photo note, cancel, chat, invoice PDF, earnings and payouts views.
- Admin: SQLite-derived analytics cards, revenue-by-day bars, bookings-by-status breakdown, KYC overview, recent audit activity, top services; booking filters/search/manual assignment; service/category CRUD; provider KYC approve/reject/suspend; users add/reset/block/deactivate; coupons CRUD; refund approve/reject; support replies/status; SOS/audit logs; announcements; clipboard JSON backup; summary PDF.
- Repository interfaces + SQLite implementations + Riverpod DI providers; typed models; shared validation; shared widgets; `part`-based splitting of large portal/sheet files.
- 91 automated tests passing: unit/model/validation, database/persistence, repository/Riverpod workflow, PDF generation and widget tests for auth, all dashboards, booking/payment/wallet/refund/profile and provider job lifecycle.
- Verification performed on 20 December 2026 with Flutter 3.50.3 / Dart 3.14.3: `flutter clean`, `flutter pub get`, `dart format lib test` (56 files, 0 changed), `flutter analyze` (0 errors, 0 warnings, 17 info-level `deprecated_member_use` notices), `flutter test` (`+91: All tests passed!`), `flutter run -d chrome --web-port 8765 --web-hostname 127.0.0.1` smoke run (login page rendered at `/#/login`, no console errors).

## Not production-complete / caveats

- Demo payments, wallet, refunds, commissions, earnings, loyalty and OTP are local simulations only; no real gateway/SMS/email.
- KYC documents and job photos are text/path references stored locally; no secure object storage.
- Chat, notifications and support are local to the single SQLite database/device; no real-time multi-device sync.
- No GPS/maps/live tracking, masked calls or push notifications.
- Admin backup is a clipboard JSON export (includes password hashes/demo data); no restore/import UI.
- Salted iterative SHA-256 is stronger than the original plain hash but not a production KDF; local sessions live in `SharedPreferences`.
- Architecture is layered (shared domain/data in `lib/core`, role presentation in `lib/features`) rather than strict per-feature vertical slices; some portal actions call the shared SQLite data source directly rather than only through repository interfaces.
- `backend/`, `deployment/`, empty `.gitkeep` feature folders and unused `lib/core/network/servia_api.dart` / `http` dependency are preserved scaffold and are not wired into the Flutter runtime.
- No release builds for Android/iOS/Windows/macOS/Linux or physical-device/tablet testing were performed in the final pass.
