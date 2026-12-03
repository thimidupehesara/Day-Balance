# Starting migrations on the existing database
The tables in `0000_baseline.sql` already exist on Neon because they were created with `db:push`.
Marking the baseline as applied tells Drizzle to skip recreating them.
Without that marker, the first migration tries to create existing tables and fails.

1. Compare `0000_baseline.sql` with your existing schema before marking anything.
2. In `backend/`, run `npm run db:baseline` and review the printed SQL.
3. Run only the printed SQL in the Neon SQL editor, then follow `CHECKLIST.md`.
4. For a completely empty database, skip baseline marking and let `db:migrate` create it.

The print script never connects or loads `.env`. It computes the exact installed Drizzle format.
Verified versions are drizzle-kit 0.31.11 and drizzle-orm 0.45.4.
ORM `migrator.js` hashes the UTF-8 SQL file using SHA-256 and hex encoding.
Its `folderMillis` comes from `meta/_journal.json` entry `when`, not the filename or current time.
PostgreSQL `pg-core/dialect.js` uses `drizzle.__drizzle_migrations` with `id SERIAL PRIMARY KEY`, `hash text NOT NULL`, `created_at bigint`.
The ORM runs pending migration statements and their history inserts in one transaction.
Keep the baseline SQL and its journal timestamp unchanged after marking it.
`0001_expand.sql` keeps the old schedule columns for rollback and review.
`0002_contract.sql` is optional manual SQL, deliberately absent from the journal and all scripts.
Do not run it until the new schedule storage has worked for several days.
