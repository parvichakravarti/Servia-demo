# Servia - On-demand home services platform

Servia is a Flutter home-services marketplace demo with three role-separated portals (Customer, Provider, Admin) backed by one local SQLite database. Everything needed to run the app offline is inside `frontend/`.

The original repository layout is preserved. `backend/` and `deployment/` remain in the archive as supplied scaffold, but the Flutter runtime does not start or call the Spring Boot API or any external service.

## Runtime architecture

- **Flutter 3.50.x / Dart 3.14.x**, Material 3, `flutter_riverpod`, `go_router`.
- **Local SQLite only**: `servia_local.db`, schema version 4 (base tables + `assets/database/V2__servia_workflows.sql` + `V3__servia_complete.sql` + seed catalogue). Foreign keys are enabled; web uses `sqflite_common_ffi_web` with `web/sqlite3.wasm` and `web/sqflite_sw.js`.
- **Layered domain/data core** under `lib/core/`:
  - typed models: `lib/core/models/`
  - validation: `lib/core/validation/validators.dart`
  - data source: `lib/core/database/local/servia_database.dart`
  - repository interfaces + SQLite implementations: `lib/core/repositories/`
  - DI/provider wiring: `lib/core/providers/` (`repository_providers.dart`, `database_provider.dart`, `session_provider.dart`, `data_providers.dart`)
- **Presentation by role** under `lib/features/<role>/presentation/pages/`:
  - `auth`: login/registration + `PortalShell` routing
  - `customer`: home/services/bookings/wallet/profile + sheets (`customer_sheets_part.dart`)
  - `provider`: dashboard/jobs/earnings/profile (`provider_widgets_part.dart`)
  - `admin`: dashboard/bookings/services/providers/users/coupons/refunds/support/safety/settings (`admin_widgets_part.dart`)
  - shared UI/theme/sheets/chat/support: `lib/core/theme/servia_theme.dart`, `lib/core/widgets/servia_ui.dart`, `lib/core/widgets/shared_sheets.dart` (+ `chat_panel_part.dart`, `support_panel_part.dart`)
- **PDF generation**: `lib/core/utils/pdf_service.dart` (invoices and admin summary reports, locally generated and clearly marked as demo).

Architecture caveat: the code is layered (shared domain/data in `lib/core`, role presentation in `lib/features`) rather than strict vertical feature slices with a separate data source class per feature. Repository interfaces and DI providers exist and are used by session/listing providers and tests, but many portal actions call the shared `ServiaDatabase` local data source directly. All of those calls execute real SQLite logic.

## Implemented feature checklist

### UI, motion and responsive behaviour
- Shared light/dark Material 3 theme with fade + slide page transitions (`ServiaPageTransitionsBuilder`), standard Material dialog transitions, `AnimatedSwitcher` tab/page changes, animated side-nav selection, hover lift/scale on cards (`SoftCard`) and hero buttons (`HeroButton`).
- Responsive shell (`PortalScaffold`): desktop sidebar at >= 1024 px, compact icon rail with tooltips at 640-1023 px, bottom `NavigationBar` below 640 px; destination lists longer than five collapse extra sections into a "More" sheet ("All sections").
- Responsive cards, grids (`ResponsiveGrid`), forms in scrollable dialogs/sheets, and list/table-like booking/provider/user cards with ellipsis/`Wrap` handling. Mobile widget tests assert no layout exceptions for all three portals.
- Loading indicators and shimmer skeleton placeholders (`SkeletonBox`, `SkeletonCard`, `SkeletonGrid`, `SkeletonList`, `ServiaLoader`), success/error snackbars, inline field validation and `InfoBanner` states.

### Dashboards
- **Customer dashboard**: personalised welcome, service search (jumps to Services with live filter), categories, popular services, welcome offer, upcoming/active bookings, quick actions, demo wallet summary, loyalty/referrals entry, notifications.
- **Provider dashboard**: live job stats, KYC banner, online/offline availability switch persisted to SQLite, "Availability this week", weekly net-earnings bars, active jobs, recent customer reviews.
- **Admin dashboard**: SQLite-derived analytics cards (`Customers`, `Providers`, `Pending KYC`, bookings, demo revenue, refunds, open tickets), revenue-by-day bars, bookings-by-status donut/list, KYC overview with pending providers, recent audit activity, top services.

### Workflows and business modules
- Account creation and login for all three roles; first administrator self-registers on the Admin tab only while no admin exists; further users are created by an admin (Admin -> Users -> Add user).
- Role tabs reject accounts belonging to another role; blocked/deactivated accounts are denied; sessions are stored locally and revoked on logout/password reset.
- Customer: catalogue search/filter, favourites, addresses, booking sheet with slot/schedule, coupon validation/application, demo payment dialog with simulated success/failure (clearly labelled), bookings list, reschedule/cancel, PDF invoice, book again, reviews, demo wallet top-up, payment history, refund requests, loyalty/referrals, membership/AMC, SOS, support tickets.
- Provider: profile/KYC document references, skills/service areas, weekly availability editor, job inbox, accept/decline, mark arrived, customer OTP verification, completion notes, photo note (local reference), cancel, chat, invoice PDF, earnings (15% demo commission).
- Admin: booking filters/search and manual assignment, service/category CRUD, provider KYC approve/reject/suspend (destructive actions ask for confirmation), block/unblock/deactivate users (confirmation-gated), coupons CRUD, refund approve/reject with confirmation, support reply/status handling, SOS/audit logs, announcements, JSON backup export to clipboard, summary PDF.
- Reviews update provider averages and reject duplicates; loyalty points are credited on completion (1 point per Rs.10); coupons enforce limits/expiry; auto-assignment prefers skill match, approved+online+active providers and lower workload.
- Chat, notifications and support tickets are persisted locally in SQLite for the single device.

### Security and data integrity
- Passwords use salted, iterated SHA-256 (`hashPassword`/`verifyPassword`); plain-text passwords are never stored. This is stronger than plain SHA-256 but still not a production-hardened KDF.
- Admin-only business rules are enforced inside SQLite/repository methods (`setProviderVerification`, `setUserFlags`, `updateRefundStatus`, `manualAssignProvider`, `adminCreateUser`, etc.) - not only by hiding UI.
- Foreign keys, uniqueness constraints and transactional booking/status/payment/refund operations; failed transactions roll back; data persists across database close/reopen.

## Run locally

Prerequisites: Flutter stable (built and verified with Flutter 3.50.3 / Dart 3.14.3) and Google Chrome.

```bash
cd frontend
flutter clean
flutter pub get
dart format lib test
flutter analyze
flutter test
flutter run -d chrome --web-port 8765 --web-hostname 127.0.0.1
```

The checked-in `web/sqlite3.wasm` and `web/sqflite_sw.js` assets make the local SQLite web runtime work without copying extra files.

## First run and accounts

There are **no seeded demo accounts and no demo-login shortcut**. A fresh database has zero users.

1. On the login screen choose the **Admin** tab. While no administrator exists, create the first admin account.
2. Log in as that admin, open **Users -> Add user** to create additional customer/provider/admin accounts, or self-register customers/providers from their own login tabs.
3. Newly registered providers start with `PENDING` verification and offline status. An admin must approve them in **Providers & KYC**; the provider then toggles availability online to receive auto-assigned jobs.
4. Customers can book immediately from **Services**.

Suggested values for your own walkthrough (these are examples only; nothing is pre-created and you may choose any valid values):

| Role | Full name | Username | Phone | Password |
| --- | --- | --- | --- | --- |
| First Admin (created on Admin tab) | Root Admin | `root` | `9000000001` | `secret123` |
| Provider (self-register or Admin -> Add user) | Pro Provider | `proprovider` | `9000000002` | `secret123` |
| Customer (self-register or Admin -> Add user) | Cara Customer | `cara` | `9000000003` | `secret123` |

Login accepts the username or phone number on the matching role tab. These same example identities are used by the automated test fixtures.

## Verification results (20 December 2026)

Executed in `C:\Users\admin\Servia-work\frontend` on Windows with Flutter 3.50.3 / Dart 3.14.3:

| Command | Result |
| --- | --- |
| `flutter clean` | Completed successfully. |
| `flutter pub get` | Completed successfully. 20 packages reported newer incompatible versions available; constraints unchanged. |
| `dart format lib test` | `Formatted 56 files (0 changed)`. |
| `flutter analyze` | `17 issues found` - **0 errors, 0 warnings**, 17 info-level `deprecated_member_use` notices for `package:flutter/material.dart` (this Flutter SDK now suggests `package:material_ui/material_ui.dart`). |
| `flutter test` | **`+91: All tests passed!`** |
| `flutter run -d chrome --web-port 8765 --web-hostname 127.0.0.1` | Debug build launched, debug service connected, Chrome loaded `/#/login` and rendered the login screen with role tabs; browser console showed no errors. Dev server was stopped after the smoke check. |

Test breakdown (91 total):

- **Unit / model / validation (27)**: `models_test.dart` (15: `BookingQuote` pricing/tax, coupon flat/percent/cap logic, loyalty rules, model helpers) and `validators_test.dart` (12: shared form, coupon, amount, date, rating and support validators).
- **Database / persistence (45)**: `auth_database_test.dart` (15: accounts, salts/hashes, sessions, role tabs, admin-only user creation/password reset/permissions), `booking_database_test.dart` (9: pricing persistence, state transitions, cancel/reschedule rules, transaction rollback, auto-assignment/skill preference/rejection/workload), `features_database_test.dart` (19: CRUD, favourites/addresses, coupons, demo wallet/payments/refunds, support/chat/notifications/SOS, reviews/earnings, KYC, benefits, settings/audit/export), `persistence_test.dart` (2: persistence across close/reopen and failed-transaction consistency).
- **Repository / Riverpod workflow (2)**: DI interfaces resolve to SQLite repositories; one end-to-end workflow test covers registration/login, provider KYC, admin approval, booking, assignment, acceptance, OTP, completion, demo payment success/failure, refund, invoice data, review, support ticket, coupon application and permission enforcement.
- **PDF (2)**: booking invoice and summary report produce valid `%PDF` bytes.
- **Widget tests (15)**: existing smoke/login tests (2), full-app registration/login/session persistence and role-mismatch/first-admin rules (2), customer dashboard/search/favourites/mobile nav, booking coupon + demo payment success, failed payment, wallet top-up/refund, profile/password changes (5), provider dashboard/availability and accept-to-complete job flow, mobile nav (3), admin dashboard analytics/KYC/activity, KYC approval + confirmation-gated suspend/block + user creation, mobile More-sheet navigation (3).

Not executed in this final pass: Android/iOS/Windows/macOS/Linux release builds, real-device/tablet hardware testing, real payment/SMS/email/push integrations. Chrome smoke verified app launch and login rendering; feature behaviour is covered by widget/workflow tests.

## Honest limitations and gaps

- **Demo payments only**: wallet top-ups, booking payments, refunds, commissions, earnings and loyalty are simulated records in SQLite. No real money moves and no payment gateway is connected. Labels in the UI say "Demo".
- **Local-only social features**: chat, notifications and support tickets do not sync across devices/users in real time; they persist locally and are visible to roles on the same database.
- **KYC is a local review workflow**: documents are stored as text notes/path references in SQLite, not uploaded to secure storage. "Photo note" is also a text/path reference. No real OCR/verification.
- **No real OTP/SMS/email**: the customer OTP is shown in the provider's demo OTP dialog and verified against the local booking record.
- **No maps/GPS/live tracking, masked calls, push notifications** or external provider dispatch.
- **Backup/restore**: admin backup copies pretty-printed JSON (all local tables, including password hashes and demo data) to the clipboard. There is no restore/import screen; handle the clipboard export as sensitive data.
- **Auth hardening**: salted iterative SHA-256 is used instead of plain hashing, but a production system should use Argon2id/bcrypt/scrypt, secure platform keystores, TLS/backend authorization, rate limiting and audit monitoring. Local session tokens live in `SharedPreferences`.
- **Architecture caveat**: see "Runtime architecture" above - layered core + role presentation, not strict feature-first vertical slices; portal screens call the shared local database directly for many actions.
- **Preserved scaffold**: `backend/`, `deployment/`, empty `.gitkeep` feature folders and unused `lib/core/network/servia_api.dart` (plus the `http` dependency) remain from the supplied project. They are not wired into the Flutter runtime and make no network calls at runtime.
- **PDF**: generated locally; share/print relies on platform `printing` plugin support. Default PDF fonts are Latin-only; non-Latin characters may not render without an embedded font.
- **Not production-ready** overall: no observability, rate limiting, secure KYC storage, real integrations or release-build verification across all target platforms.

## Documentation

- `DELIVERY_STATUS.md` - current delivery summary and validation status.
- `UPGRADE_NOTES.md` - change history from the supplied scaffold to this working copy.
- `docs/99_Final_Implementation_and_Verification_Report.md` - detailed requirement-by-requirement status, test inventory, commands and results.
- `docs/IMPLEMENTATION_STATUS.md` / `docs/IMPLEMENTATION_GAP_AFTER_INCREMENTAL_UPGRADE.md` - updated implementation status.
- `docs/01_...` to `docs/89_...` - original product/architecture/process documentation retained for reference (design intent; not all production integrations described there are implemented).
