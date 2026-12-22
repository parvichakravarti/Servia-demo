# Servia upgrade notes (20 December 2026)

## From supplied archive to current working copy

Earlier incremental changes (already present in the supplied source) added SQLite `V2__servia_workflows.sql` and `V3__servia_complete.sql` migrations, demo payment records, booking status history, support/chat tables and related local methods.

Changes completed in this working copy:

- **Database**: updated local schema version 4 wiring base + V2/V3 migrations and seed; kept foreign keys and uniqueness checks; added/verified full local APIs for bookings, assignments, payments, refunds, wallet, coupons, loyalty, referrals, memberships/AMC, support, chat, notifications, SOS, reviews, provider documents/availability/earnings, audit, settings and JSON export. Added tests for CRUD, transactions/rollback, duplicate prevention, FK enforcement and persistence across reopen.
- **Security/auth**: replaced plain hashing with salted iterative SHA-256; added local sessions, role tabs with role-mismatch rejection, blocked/deactivated account enforcement, admin-only user creation/reset, and admin actor checks inside database business rules (`setProviderVerification`, `setUserFlags`, `updateRefundStatus`, `manualAssignProvider`, `adminCreateUser`).
- **Architecture**: added typed models, shared validators, repository interfaces + SQLite implementations, Riverpod DI providers (`repository_providers.dart`, `database_provider.dart`, updated `session_provider.dart` / `data_providers.dart`), and split large portal/sheet files using Dart `part` files.
- **Design system & UX**: new shared theme extension, `ServiaPageTransitionsBuilder` (fade + slide), shared UI kit (`servia_ui.dart`: `PortalScaffold`, `PageHeader`, `SectionHeader`, `StatCard`, `StatusBadge`, `SoftCard`, `InfoBanner`, `GradientHero`, `HeroButton`, `EmptyState`, `ResponsiveGrid`, `SkeletonBox`/`SkeletonCard`/`SkeletonGrid`/`SkeletonList`, `ServiaLoader`, styled snackbars), chat/support sheets, responsive desktop sidebar / tablet rail / mobile bottom nav with "More" sheet.
- **Dashboards**: rebuilt customer, provider and admin dashboards against live SQLite data, including animations, skeletons, offer/quick actions, availability/earnings charts, KYC overview, recent audit activity, analytics cards and revenue/status charts.
- **Workflows**: completed booking coupon + demo payment dialog, wallet + refunds, profile/password editing, provider job lifecycle (accept/decline/arrive/OTP/complete/earnings), admin KYC/users/coupons/refunds/support/audit/settings, confirmation dialogs for destructive admin actions (reject/suspend provider, block/deactivate user; existing booking cancel, provider decline/cancel, delete service/category/coupon and refund processing already confirmed), and PDF invoice/summary generation.
- **Tests**: added `sqflite_common_ffi` test support and 91 total passing tests covering validation, models, database, persistence, repositories/workflow, PDF and widget flows for auth, all three portals, booking/payment/wallet/refund/profile and provider job lifecycle.
- **Verification**: ran `flutter clean`, `flutter pub get`, `dart format lib test`, `flutter analyze` (0 errors/warnings; 17 info-level `deprecated_member_use` notices), `flutter test` (91 passed) and a Chrome debug smoke run of the login page.

## Still not production-ready

See the Limitations section of `README.md` and `docs/99_Final_Implementation_and_Verification_Report.md`. In short: payments/refunds/earnings/OTP are local simulations; KYC/photo "uploads" are local text/path references; chat/notifications/support are single-device SQLite; no GPS/maps/calls/push/real SMS/email; backup is clipboard JSON only with no restore; password hashing and local session storage need production hardening; preserved `backend/` scaffold and unused HTTP client are not part of the runtime.
