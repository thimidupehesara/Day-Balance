-- Drizzle executes pending migrations in one transaction; do not run fragments.
SET LOCAL lock_timeout = '10s';
--> statement-breakpoint
LOCK TABLE users, categories, refresh_tokens, plan_items, time_entries IN SHARE ROW EXCLUSIVE MODE;
--> statement-breakpoint
DO $$
BEGIN
  IF EXISTS (SELECT lower(email) FROM users GROUP BY lower(email) HAVING count(*) > 1) THEN
    RAISE EXCEPTION '0001: lowercasing emails would create duplicates; resolve them before migrating';
  END IF;
  IF EXISTS (SELECT 1 FROM users WHERE routine_minutes < 0 OR routine_minutes > 1440) THEN
    RAISE EXCEPTION '0001: routine_minutes must be between 0 and 1440 before migration';
  END IF;
  IF EXISTS (SELECT 1 FROM categories WHERE id LIKE 'custom:%' AND id !~ '^custom:[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}:[^:]+$') THEN
    RAISE EXCEPTION '0001: malformed legacy custom category owner ID';
  END IF;
  IF EXISTS (SELECT 1 FROM categories c WHERE c.id LIKE 'custom:%' AND NOT EXISTS (SELECT 1 FROM users u WHERE u.id = CASE WHEN c.id LIKE 'custom:%' THEN split_part(c.id, ':', 2)::uuid END)) THEN
    RAISE EXCEPTION '0001: custom category owner does not exist in users';
  END IF;
  IF EXISTS (SELECT token_hash FROM refresh_tokens GROUP BY token_hash HAVING count(*) > 1) THEN
    RAISE EXCEPTION '0001: duplicate refresh token hashes; resolve them before migrating';
  END IF;
END $$;
--> statement-breakpoint
UPDATE users SET email = lower(email), display_name = coalesce(display_name, 'Hello!'), onboarding_done = coalesce(onboarding_done, false), created_at = coalesce(created_at, now())
WHERE email <> lower(email) OR display_name IS NULL OR onboarding_done IS NULL OR created_at IS NULL;
--> statement-breakpoint
UPDATE refresh_tokens SET created_at = coalesce(created_at, now()), expires_at = coalesce(expires_at, coalesce(created_at, now()) + interval '30 days')
WHERE created_at IS NULL OR expires_at IS NULL;
--> statement-breakpoint
CREATE TABLE "user_schedules" (
	"user_id" uuid PRIMARY KEY NOT NULL,
	"wake_time" time,
	"bedtime" time,
	"morning_routine_minutes" integer DEFAULT 0 NOT NULL,
	"wind_down_minutes" integer DEFAULT 0 NOT NULL,
	"time_zone" text DEFAULT 'UTC' NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL,
	CONSTRAINT "user_schedules_morning_range" CHECK ("user_schedules"."morning_routine_minutes" BETWEEN 0 AND 720),
	CONSTRAINT "user_schedules_wind_down_range" CHECK ("user_schedules"."wind_down_minutes" BETWEEN 0 AND 720)
);
--> statement-breakpoint
ALTER TABLE "plan_items" DROP CONSTRAINT "plan_items_category_id_categories_id_fk";
--> statement-breakpoint
ALTER TABLE "refresh_tokens" ALTER COLUMN "expires_at" SET NOT NULL;--> statement-breakpoint
ALTER TABLE "refresh_tokens" ALTER COLUMN "created_at" SET NOT NULL;--> statement-breakpoint
ALTER TABLE "users" ALTER COLUMN "display_name" SET DEFAULT 'Hello!';--> statement-breakpoint
ALTER TABLE "users" ALTER COLUMN "display_name" SET NOT NULL;--> statement-breakpoint
ALTER TABLE "users" ALTER COLUMN "onboarding_done" SET NOT NULL;--> statement-breakpoint
ALTER TABLE "users" ALTER COLUMN "created_at" SET NOT NULL;--> statement-breakpoint
ALTER TABLE "categories" ADD COLUMN "owner_user_id" uuid;--> statement-breakpoint
ALTER TABLE "categories" ADD COLUMN "created_at" timestamp with time zone DEFAULT now() NOT NULL;--> statement-breakpoint
ALTER TABLE "plan_items" ADD COLUMN "updated_at" timestamp with time zone DEFAULT now() NOT NULL;--> statement-breakpoint
ALTER TABLE "users" ADD COLUMN "updated_at" timestamp with time zone DEFAULT now() NOT NULL;--> statement-breakpoint
ALTER TABLE "user_schedules" ADD CONSTRAINT "user_schedules_user_id_users_id_fk" FOREIGN KEY ("user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "categories" ADD CONSTRAINT "categories_owner_user_id_users_id_fk" FOREIGN KEY ("owner_user_id") REFERENCES "public"."users"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
ALTER TABLE "plan_items" ADD CONSTRAINT "plan_items_category_id_categories_id_fk" FOREIGN KEY ("category_id") REFERENCES "public"."categories"("id") ON DELETE cascade ON UPDATE no action;--> statement-breakpoint
INSERT INTO user_schedules (user_id, wake_time, bedtime, morning_routine_minutes, wind_down_minutes, time_zone)
SELECT id, wake_time, bedtime, coalesce(routine_minutes, 0) / 2, coalesce(routine_minutes, 0) - coalesce(routine_minutes, 0) / 2, 'UTC' FROM users;
--> statement-breakpoint
UPDATE categories SET owner_user_id = split_part(id, ':', 2)::uuid WHERE id LIKE 'custom:%';
--> statement-breakpoint
DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM categories WHERE owner_user_id IS NOT NULL AND char_length(name) NOT BETWEEN 1 AND 30) THEN
    RAISE EXCEPTION '0001: custom category names must contain 1 to 30 characters';
  END IF;
  IF EXISTS (SELECT owner_user_id, lower(name) FROM categories GROUP BY owner_user_id, lower(name) HAVING count(*) > 1) THEN
    RAISE EXCEPTION '0001: duplicate case-insensitive category names within an owner or built-ins';
  END IF;
END $$;
--> statement-breakpoint
CREATE UNIQUE INDEX "categories_builtin_name_unique" ON "categories" USING btree (lower("name")) WHERE "categories"."owner_user_id" IS NULL;--> statement-breakpoint
CREATE UNIQUE INDEX "categories_owner_name_unique" ON "categories" USING btree ("owner_user_id",lower("name")) WHERE "categories"."owner_user_id" IS NOT NULL;--> statement-breakpoint
CREATE UNIQUE INDEX "refresh_tokens_token_hash_unique" ON "refresh_tokens" USING btree ("token_hash");--> statement-breakpoint
CREATE INDEX "refresh_tokens_user_id_idx" ON "refresh_tokens" USING btree ("user_id");--> statement-breakpoint
CREATE INDEX "time_entries_plan_item_id_idx" ON "time_entries" USING btree ("plan_item_id");--> statement-breakpoint
CREATE INDEX "time_entries_user_ended_idx" ON "time_entries" USING btree ("user_id","ended_at");--> statement-breakpoint
ALTER TABLE "categories" ADD CONSTRAINT "categories_custom_name_length" CHECK ("categories"."owner_user_id" IS NULL OR char_length("categories"."name") BETWEEN 1 AND 30);--> statement-breakpoint
ALTER TABLE "plan_items" ADD CONSTRAINT "plan_items_planned_nonnegative" CHECK ("plan_items"."planned_seconds" >= 0);--> statement-breakpoint
ALTER TABLE "time_entries" ADD CONSTRAINT "time_entries_valid_interval" CHECK ("time_entries"."ended_at" IS NULL OR "time_entries"."ended_at" >= "time_entries"."started_at");--> statement-breakpoint
ALTER TABLE "users" ADD CONSTRAINT "users_email_lowercase" CHECK ("users"."email" = lower("users"."email"));