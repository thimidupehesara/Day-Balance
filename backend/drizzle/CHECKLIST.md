# Migration safety checklist
1. Stop the backend and note the current UTC time before changing anything. Save a backup/schema export.
2. Check your Neon restore window (you expect about six hours); do not assume history lasts longer than your plan allows.
3. Compare the live schema with 0000_baseline.sql. These commands below are for YOU; the agent has not connected.
4. In the Neon SQL editor, record row counts and your test account's schedule (use an @example.com account):
```sql
SELECT 'users' AS table_name, count(*) FROM users UNION ALL SELECT 'refresh_tokens', count(*) FROM refresh_tokens UNION ALL SELECT 'categories', count(*) FROM categories UNION ALL SELECT 'user_categories', count(*) FROM user_categories UNION ALL SELECT 'daily_plans', count(*) FROM daily_plans UNION ALL SELECT 'plan_items', count(*) FROM plan_items UNION ALL SELECT 'time_entries', count(*) FROM time_entries;
SELECT id, email, wake_time, bedtime, routine_minutes FROM users WHERE email = '<my email>';
```
5. In backend/, run these in this order; the middle step is manual:
```text
npm run db:baseline
Review and run the printed baseline-marking SQL in the Neon SQL editor.
npm run db:migrate
```
6. Review 0001_expand.sql first. It lowercases emails and stops on collisions, invalid owners/routines/names or duplicate hashes/names.
7. Drizzle runs 0001 and its history insert in a transaction. Normal failure rolls everything back; fix the reported data and retry.
8. Constraints/indexes lock tables; use a quiet maintenance window. The 10-second lock timeout fails rather than waiting indefinitely.
9. Before restarting the app or changing schedules, verify these queries: missing/mismatched/owner counts must be zero.
```sql
SELECT (SELECT count(*) FROM users) AS users, (SELECT count(*) FROM user_schedules) AS schedules;
SELECT count(*) AS missing_or_mismatched FROM users u LEFT JOIN user_schedules s ON s.user_id = u.id WHERE s.user_id IS NULL OR s.wake_time IS DISTINCT FROM u.wake_time OR s.bedtime IS DISTINCT FROM u.bedtime OR s.morning_routine_minutes <> coalesce(u.routine_minutes, 0) / 2 OR s.wind_down_minutes <> coalesce(u.routine_minutes, 0) - coalesce(u.routine_minutes, 0) / 2 OR s.time_zone <> 'UTC';
SELECT count(*) AS wrong_custom_owners FROM categories c LEFT JOIN users u ON u.id = c.owner_user_id WHERE c.id LIKE 'custom:%' AND (u.id IS NULL OR c.owner_user_id::text <> lower(split_part(c.id, ':', 2)));
SELECT tablename, indexname, indexdef FROM pg_indexes WHERE schemaname = 'public' AND tablename IN ('categories', 'refresh_tokens', 'time_entries', 'user_schedules') ORDER BY tablename, indexname;
SELECT id, display_name, onboarding_done, created_at, updated_at FROM users LIMIT 1;
SELECT * FROM user_schedules LIMIT 1;
SELECT id, name, owner_user_id, created_at FROM categories LIMIT 1;
SELECT id, planned_seconds, updated_at FROM plan_items LIMIT 1;
SELECT id, plan_item_id, user_id, started_at, ended_at FROM time_entries LIMIT 1;
SELECT id, user_id, expires_at, revoked_at, created_at FROM refresh_tokens LIMIT 1;
UPDATE user_schedules SET time_zone = 'Asia/Colombo' WHERE user_id = (SELECT id FROM users WHERE email = '<my email>');
```
10. Restart the backend and manually verify login, profile edits, categories, account deletion, stats and local-date timers.
11. If the app breaks, stop it and review rollback/0001_down.sql before running it in the SQL editor; then restore the previous backend version.
12. Run that rollback only for a broken app or an investigated partial manual migration. Normal atomic failure needs no rollback.
13. Rollback copies current schedules back and restores legacy custom IDs; it cannot restore original email casing or old nulls.
14. After 0002, this rollback is not applicable or needed for 0001; use a backup/Neon restore for recovery instead.
15. 0002_contract.sql is OPTIONAL: do not run until the new storage has worked for several days; db:migrate will not run it.
16. Before a later generated migration, reconcile schema.ts and its snapshot with a manually applied contract; legacy columns are intentionally retained now.
17. Existing mobile code recognizes custom IDs by prefix; the requested new UUID IDs need a separate mobile change before rollout.
