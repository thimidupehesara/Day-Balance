// Offline only: imports no application config, driver or environment file.
import { readFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve } from 'node:path';

const folder = resolve(__dirname, '../../drizzle');
const journal = JSON.parse(readFileSync(`${folder}/meta/_journal.json`, 'utf8'));
const entry = journal.entries[0];
if (entry?.tag !== '0000_baseline' || !Number.isSafeInteger(entry.when)) {
  throw new Error('Expected the unchanged 0000_baseline journal entry');
}
const hash = createHash('sha256')
  .update(readFileSync(`${folder}/${entry.tag}.sql`).toString()).digest('hex');
console.log(`-- Review against your existing schema before running this SQL.
BEGIN;
CREATE SCHEMA IF NOT EXISTS drizzle;
CREATE TABLE IF NOT EXISTS drizzle.__drizzle_migrations (
  id SERIAL PRIMARY KEY, hash text NOT NULL, created_at bigint
);
LOCK TABLE drizzle.__drizzle_migrations IN EXCLUSIVE MODE;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM drizzle.__drizzle_migrations
             WHERE created_at = ${entry.when} AND hash <> '${hash}') THEN
    RAISE EXCEPTION 'Baseline timestamp already exists with a different hash';
  END IF;
  IF NOT EXISTS (SELECT 1 FROM drizzle.__drizzle_migrations
                 WHERE created_at = ${entry.when} AND hash = '${hash}') THEN
    IF EXISTS (SELECT 1 FROM drizzle.__drizzle_migrations) THEN
      RAISE EXCEPTION 'Migration history is not empty; review before baselining';
    END IF;
    INSERT INTO drizzle.__drizzle_migrations (hash, created_at)
    VALUES ('${hash}', ${entry.when});
  END IF;
END $$;
COMMIT;`);
