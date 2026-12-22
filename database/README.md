# Database layout

- `postgresql/`: Server-side schema migrations and seed data.
- `sqlite/`: Client-side SQLite migrations and local seed/reference data.
- `erd/`: Entity relationship diagrams.

Keep server and client schemas intentionally different where appropriate. Never expose sensitive KYC documents, secrets or payment credentials in the local database.
