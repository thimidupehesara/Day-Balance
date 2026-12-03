-- DO NOT RUN until the app has worked with user_schedules for several days.
-- Optional manual step: deliberately absent from meta/_journal.json.
ALTER TABLE users DROP COLUMN wake_time, DROP COLUMN bedtime, DROP COLUMN routine_minutes;
