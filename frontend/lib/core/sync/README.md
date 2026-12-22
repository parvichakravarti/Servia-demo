# Offline synchronization

Recommended pattern:
1. Save eligible local changes in SQLite and add an outbox operation.
2. Give each client-created record a UUID and each mutation an idempotency key.
3. Sync when connectivity returns; retry with exponential backoff.
4. Server validates permissions and business rules before committing to PostgreSQL.
5. Apply server acknowledgements and canonical records back into SQLite.
6. Define per-entity conflict policies; never resolve payment/commission conflicts by last-write-wins.

Do not treat device connectivity status alone as proof that the API is reachable.
