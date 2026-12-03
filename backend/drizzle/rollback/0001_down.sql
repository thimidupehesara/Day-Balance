-- Manual recovery only: stop the backend first. Review before running.
-- Only for a broken app after 0001 or an investigated manually partial migration.
-- Normal db:migrate failures roll back atomically: no down migration is needed.
-- NOT applicable after 0002; restore a backup instead. Email casing/nulls cannot be recovered.
BEGIN;
SET LOCAL lock_timeout = '10s';
LOCK TABLE users, categories, refresh_tokens, plan_items, time_entries, user_categories IN ACCESS EXCLUSIVE MODE;
DO $$ BEGIN
  IF (SELECT count(*) FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'users' AND column_name IN ('wake_time', 'bedtime', 'routine_minutes')) <> 3 THEN
    RAISE EXCEPTION 'Rollback requires legacy users schedule columns; do not use after 0002';
  END IF;
  IF EXISTS (SELECT 1 FROM drizzle.__drizzle_migrations WHERE created_at > 1794318462923) THEN
    RAISE EXCEPTION 'Later migrations exist; review their rollback first';
  END IF;
  IF to_regclass('public.user_schedules') IS NOT NULL THEN
    UPDATE users u SET wake_time = s.wake_time, bedtime = s.bedtime,
      routine_minutes = s.morning_routine_minutes + s.wind_down_minutes
    FROM user_schedules s WHERE s.user_id = u.id;
  END IF;
END $$;
-- Restore legacy IDs for categories created after expansion, including their references.
ALTER TABLE plan_items ALTER CONSTRAINT plan_items_category_id_categories_id_fk DEFERRABLE INITIALLY DEFERRED;
ALTER TABLE user_categories ALTER CONSTRAINT user_categories_category_id_categories_id_fk DEFERRABLE INITIALLY DEFERRED;
DO $$ BEGIN
  IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema = 'public' AND table_name = 'categories' AND column_name = 'owner_user_id') THEN
    UPDATE plan_items p SET category_id = 'custom:' || c.owner_user_id::text || ':' || c.id
      FROM categories c WHERE p.category_id = c.id AND c.owner_user_id IS NOT NULL AND c.id NOT LIKE 'custom:%';
    UPDATE user_categories uc SET category_id = 'custom:' || c.owner_user_id::text || ':' || c.id
      FROM categories c WHERE uc.category_id = c.id AND c.owner_user_id IS NOT NULL AND c.id NOT LIKE 'custom:%';
    UPDATE categories SET id = 'custom:' || owner_user_id::text || ':' || id
      WHERE owner_user_id IS NOT NULL AND id NOT LIKE 'custom:%';
  END IF;
END $$;
SET CONSTRAINTS ALL IMMEDIATE;
ALTER TABLE user_categories ALTER CONSTRAINT user_categories_category_id_categories_id_fk NOT DEFERRABLE;
ALTER TABLE plan_items DROP CONSTRAINT plan_items_category_id_categories_id_fk;
ALTER TABLE plan_items ADD CONSTRAINT plan_items_category_id_categories_id_fk FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE NO ACTION;
DROP INDEX IF EXISTS categories_builtin_name_unique;
DROP INDEX IF EXISTS categories_owner_name_unique;
DROP INDEX IF EXISTS refresh_tokens_token_hash_unique;
DROP INDEX IF EXISTS refresh_tokens_user_id_idx;
DROP INDEX IF EXISTS time_entries_plan_item_id_idx;
DROP INDEX IF EXISTS time_entries_user_ended_idx;
ALTER TABLE categories DROP CONSTRAINT IF EXISTS categories_custom_name_length;
ALTER TABLE categories DROP CONSTRAINT IF EXISTS categories_owner_user_id_users_id_fk;
ALTER TABLE plan_items DROP CONSTRAINT IF EXISTS plan_items_planned_nonnegative;
ALTER TABLE time_entries DROP CONSTRAINT IF EXISTS time_entries_valid_interval;
ALTER TABLE users DROP CONSTRAINT IF EXISTS users_email_lowercase;
DROP TABLE IF EXISTS user_schedules;
ALTER TABLE categories DROP COLUMN IF EXISTS owner_user_id, DROP COLUMN IF EXISTS created_at;
ALTER TABLE plan_items DROP COLUMN IF EXISTS updated_at;
ALTER TABLE users DROP COLUMN IF EXISTS updated_at;
ALTER TABLE users ALTER COLUMN display_name DROP NOT NULL, ALTER COLUMN display_name DROP DEFAULT,
  ALTER COLUMN onboarding_done DROP NOT NULL, ALTER COLUMN created_at DROP NOT NULL;
ALTER TABLE refresh_tokens ALTER COLUMN expires_at DROP NOT NULL, ALTER COLUMN created_at DROP NOT NULL;
DELETE FROM drizzle.__drizzle_migrations WHERE created_at = 1794318462923;
COMMIT;
