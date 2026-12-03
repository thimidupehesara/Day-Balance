# START HERE (for the new chat in the same Claude Project "App idea")

Copy this message into the new chat, and attach this file with it:

```text
Continue the Day-Balance project from the attached handoff file (Day-Balance_handoff_2026-11-30.md). Please read it fully and the project memory first, then:
1. Tell me in 5 lines or fewer where we stand and what the very next step is.
2. Follow my rules: simple English, step by step with examples, detailed outputs, honest feedback, discuss first and write prompts only when I say so, and tell me where we are in the plan because I lose track.
3. Keep the rolling project memory updated (current state, not a transcript).
My next action is the safe local Git clean-up (handoff section 10, Step 2). I will paste my `git status --short` and the contents of backend\drizzle for you to review before anything is run on Neon.
```

Notes for the new chat: the project memory file (areas/time-planner-app.md) already holds a detailed running log, but it has grown long and is partly outdated (it still says "Prompts not executed" in some lines). TRUST THIS HANDOFF FILE over older memory lines where they differ (section 0 and section 7-8 are the current truth). A good first task for the new chat: compress the project memory into a short current-state summary (about 300 words) using this file.

---

# Day-Balance: full handoff summary (written 28 Nov 2026, re-checked Mon 30 Nov 2026)

Covers everything from the Claude chat of 9–17 Nov 2026, plus GitHub checks on 28 and 30 Nov. Attach this whole file in the new chat first.

---

## 0. TL;DR: where we stand

- The app is built (old design), then ALL screens were redesigned (by ChatGPT) and the redesign is MERGED to `main` (PR #11), plus a layout fix (#12), README, redesigned PNG exports (#14), and a Profile screen with session-timer alerts (#15).
- The next big job is a DATABASE CLEAN-UP (Prompt B below): real migrations, a `user_schedules` table, an `owner_user_id` column for custom categories, time zones. A first attempt by ChatGPT was partial and left new files UNTRACKED in the local folder. Nothing of it is on GitHub.
- After that: a TIMER SPEED-UP (Prompt C below). The timer takes about 5 seconds to start or pause.
- GitHub check on 28 Nov AND again on 30 Nov (identical result): the newest commit on `main` is still c6de052 (10 Nov, 19:12 +0530 on the rules branch). The branch `docs/agent-git-rules` (new agent Git rules) is pushed but NOT merged. There is no `backend/drizzle` folder, no database branch, and no timer branch on GitHub. What happened locally since 17 Nov is unknown.
- The user's LOCAL repo was messy on 17 Nov (see section 8). A safe clean-up plan with exact commands is in section 10.

---

## 1. The user and how to work with them

- Thimidu, a university student in Sri Lanka (undergraduate, AI specialization), building Day-Balance alone, mostly with AI coding tools. Develops on Windows (PowerShell, path `T:\SLIIT\Project\Day-Balance`). Time zone Asia/Colombo.
- Wants: simple English, step-by-step explanations with concrete examples, detailed and complete outputs (not short answers), direct honest feedback and correction (do not just agree).
- DISCUSS FIRST. Do NOT write prompts unless he says "move on to prompts" (prompts are for ChatGPT/Codex). He has now said "you can create the prompts", so A, B, C were written (Appendix).
- He loses track easily: always say where we stand in the plan and what comes next.
- He gets frustrated when ChatGPT answers in unclear technical language. An offer is still open: "write the ChatGPT rules" (a short custom-instruction text so ChatGPT explains in simple English, no jargon, step by step, explains every new word). Not done yet.
- Does not like jargon, does not want agents to commit or push (see section 4).
- His Claude Project ("App idea") uses a "rolling project memory" protocol: after each meaningful step the project memory is updated with the CURRENT state (not a transcript), distinguishing proposed / prompt delivered / in progress / confirmed / blocked. A new agent should ask for or keep a similar short status note.

---

## 2. The app

**Day-Balance** (earlier names: "Plan Ahead", then "DayFlow"; Day-Balance is the final name for now). Android-first mobile app (iOS later) for students and heavy workers.

- The user plans the day by giving hours to a few broad categories (NOT sub-tasks), then runs a countdown timer for the category they are doing.
- Pause keeps the remaining time. Switching to another category pauses the running one (example: pause Academic for a family errand, resume later). Only ONE timer runs at a time.
- When time reaches zero, the category goes into "overtime" (counts up; remaining becomes negative).
- Server time is the source of truth. Formula: remaining = remaining_seconds − (now − started_at).
- 7 fixed built-in categories: Academic, Life/Family, Entertainment, Personal/Reading, Career, Unplanned/Extra capacity, Rest/Recovery. (Ids in DB: academic, life_family, entertainment, personal_reading, career, unplanned, rest.) Each has a short explanation.
- NEW wish: users can add their own custom categories, private to each user (no suggestions shown to other users, because a name like "Meeting Sarah" is a task, not a category). Add a small "?" help icon on the category page explaining "pick categories, not tasks". Custom names should be formatted consistently ("camel case" was the user's word; the agreed meaning is consistent capitalization, e.g. "gym TIME" becomes "Gym time"). Idea for later: free users get 1 custom category, more via payment (Google Play Billing is required for in-app purchases and Google takes a fee). NOT building payment now.
- Flow: Welcome → Register (name required) → Login → Onboarding (wake/bed time, morning + wind-up/wind-down routine, result screen, choose categories) → "Setting up" loading screen (sun/moon animation, rotating friendly texts; an honest "people with a similar routine" line shows only when 25 or more real users match) → Daily Planning (30-minute steps, "hours left to plan" shrinks as time is added, gentle warning if entertainment is above 30%; asked every day) → Today → Active Timer + Switch sheet → Edit plan → End-of-day summary → offline/error states. Profile screen exists (PR #15).
- WISH: onboarding becomes 4 steps; the 4th step is "Choose categories" (currently 3 steps plus categories as a separate page).
- Not built yet: History Week (weekly totals per category, e.g. hours of Academic vs Entertainment) with a weekly-summary notification (a local scheduled notification is enough, no server push needed now); Settings; forgot password (needs an email service, undecided); notification when a timer hits zero.
- The app is WORLDWIDE (not only Sri Lanka). So "today" must follow the user's own time zone, and moving the database to a nearer region is not a real fix.

---

## 3. Tech stack

- Mobile: Flutter 3.29.0 / Dart 3.7.0 (his laptop), Material 3, Riverpod, go_router, dio (JWT refresh interceptor), flutter_secure_storage, flutter_local_notifications + timezone, material_symbols_icons, animations. Core library desugaring is enabled for Android (needed by flutter_local_notifications). CI uses the latest stable Flutter (3.47.9 on 9 Nov, not pinned), which differs from his laptop version.
- Backend (`backend/`): Node 22, Express 5, TypeScript strict, Drizzle ORM (drizzle-orm 0.45, drizzle-kit 0.31), zod 4, argon2, JWT (15-minute access token + 30-day rotating refresh token, hashed in DB), helmet, cors, express-rate-limit, `pg`/Neon serverless driver. It runs only on his laptop for now. One module-level Neon `Pool` is reused (uses `DATABASE_URL`; not checked whether that URL is the pooled one). JWT verification needs no database call.
- Database: Neon PostgreSQL 18, project "Day-Balance" (id bitter-sea-01365386), region aws-us-east-2 (US), branch "production" only (primary, 1 GB logical size limit; about 32 MB used on 10 Nov). History retention setting is 21600 seconds (6 hours). The user decided: develop directly on the Neon production branch, no Neon dev branch, and do not ask about it again. Neon object storage / S3 packages are installed but unused.
- Neon MCP in Claude's sessions was READ-ONLY (Claude could read schema and counts, not change anything).
- Local API addresses: web `localhost`, Android emulator `10.0.2.2`, real phone: `adb reverse tcp:3000 tcp:3000` then `flutter run -d <deviceId> --dart-define=API_BASE_URL=http://localhost:3000`. He tests in Chrome and on a real Android phone (no emulator needed). He also owns an iPhone.
- Android app id for launch: `com.<name>.daybalance` (no hyphen; cannot change after publishing). Google Play one-time fee about $25 (check the current closed-testing rule for new personal accounts). Apple about $99/year (later).

---

## 4. Repo, Git, CI and tools

**Repo:** GitHub `thimidupehesara/Day-Balance` (PUBLIC, MIT license; whether to make it private is undecided). Monorepo: `mobile/` (Flutter), `backend/`, `docs/` (PROGRESS.md, setup, decisions, backend timer + plans), `design/` (`exports/png`, `FIGMA_LINKS.md`, `DESIGN_TOKENS.md`), `.github/workflows` (backend-ci.yml, mobile-ci.yml), `AGENTS.md` (~36 lines), `.agents/`.

**CI:**
- Backend CI: `npm test` = unit tests only (17 passed at the time). Live database scripts are in `npm run test:live` (need the backend running; run locally only).
- Mobile CI: `flutter analyze`, `flutter test`, debug APK build.
- The CI failure Thimidu asked about (9 Nov, run on main commit fec3bd4): NOT the "core library desugaring" error ChatGPT claimed. The log showed `flutter analyze` OK, then 80 of 81 tests passed; the failing test was `redesign_layout_test.dart` ("all redesigned pages fit phone widths and enlarged text"): schedule screen overflowed 44 px on the right at 320×700. The APK build never ran in that log. This was fixed and merged in PR #12 ("fit enlarged text on narrow screens"). ChatGPT also wrongly said the log did not show the commit SHA (it does).
- `.agents/auto-progress-table.yml` (added by commit c6de052, "Create auto-progress-table.yml") sits outside `.github/workflows`, so GitHub will not run it as an Action. Its content was not read.

**Merged PRs so far:** login, welcome, timer + switch sheet (#6), Edit plan + Summary (#7), docs diet + AGENTS.md + CI fix, ignore-local-artifacts (#9, #10), redesign (#11), layout fix (#12), README (#13), redesign PNG exports (#14), profile page (#15).

**Git settings to set:** `git config --global pull.ff only`, `git config --global push.autoSetupRemote true`, `git config --global fetch.prune true`; GitHub: require pull requests for main and turn on "Automatically delete head branches". `trailer/` (videos) and `mobile/android/build/` are git-ignored on current `main`.

**Branch model (agreed; Claude's recommendation "Option A"):**
- `main` always works; changes only through pull requests.
- One `feature/<name>` branch per feature or task. Fixes made BEFORE the feature is merged are extra commits on the same branch (`fix(<area>): ...`). A separate `fix/<name>` branch is used only for a fix to a feature that is ALREADY merged. Delete branches after merge. A `dev` branch can be added at launch when real users exist (merge features into `dev` only, then `dev` into `main`; do not merge one feature into both).
- Agents (ChatGPT/Codex/Antigravity) must NEVER run git add / commit / push / merge / rebase / stash / reset. They may create a branch with `git switch -c <name>` from an up-to-date main, only after `git status` shows no unrelated uncommitted work (otherwise STOP and tell the user). The user commits and pushes himself.
- At the end of every task the agent prints only: Branch, Files changed (max 12 lines), Commit message(s), "Push after this commit: YES or NO" (YES only when a set of related commits is complete and checks pass; the user batches several commits and pushes once), Checks (1–3 lines). Final reports stay under 20 lines.
- Commit format (Conventional Commits): `type(area): short summary`. Types: feat, fix, refactor, test, docs, ci, chore (perf also used in Prompt C). Areas: db, auth, timer, plans, categories, onboarding, mobile, ci, docs.
- Other agent rules (already in AGENTS.md): never run DROP/TRUNCATE/DELETE without WHERE; never commit `.env` or print secrets; test users must use `@example.com` and be cleaned up with scoped deletion; run each check once (mobile: `flutter analyze`, `flutter test`; backend: `npx tsc --noEmit`, `npm test`, `npm run build`); update only `docs/PROGRESS.md` (max 3 lines per task); no document per screen/feature; do not use the Figma MCP; build UI from theme tokens in `mobile/lib/core/theme` and shared widgets in `mobile/lib/shared/widgets`; make layouts responsive.
- The new rules were written by the user into branch `docs/agent-git-rules` (commit 811a849 "Changed the rules") and pushed, but are NOT merged into `main` yet. So `AGENTS.md` on `main` still has the old Git section ("one feature/<name> branch per task; make small commits").

**Tools:**
- Codex (ChatGPT Plus) is the main coding tool, used LOCALLY (VS Code extension/CLI), not cloud tasks. Its quota has a 5-hour window and a weekly window (ChatGPT Work shares the same quota; ignore it). It ran out on 8 Nov. Use small prompts, one task per new thread, run each check once, small/fast model for simple edits, strongest model for hard logic.
- Antigravity is the backup when Codex quota runs out. The user finds it much worse than ChatGPT (it invented screens without the designs, built things outside scope, and created the DB schema without planning). Do not send risky work (migrations on real tables) to it without careful review.
- Design: Figma (preferred, feels human; PNG exports in `design/exports/png`). The Figma MCP hits rate limits on the free plan: do not use it. Stitch was rejected (looks AI-generated). The CodeTea Dart exports were later replaced by redesigned PNGs (PR #14). The redesign was made by ChatGPT.

---

## 5. Database (read on 10 Nov, 1 test user, about 32 MB)

**Tables (public schema), all FKs `on delete cascade` unless noted:**
- `users`: id uuid pk (gen_random_uuid), email text unique not null, password_hash not null, display_name (nullable), wake_time time, bedtime time, routine_minutes int default 0 (single total, not split), onboarding_done bool default false (nullable), created_at timestamptz default now() (nullable). No time zone anywhere.
- `refresh_tokens`: id, user_id → users, token_hash, expires_at (nullable), revoked_at, created_at. Only the primary key is indexed (no index on token_hash). It is the login-session table: a 15-minute access token plus a 30-day refresh token that is rotated on each use; a hash of the refresh token is stored so logout can revoke it.
- `categories`: id text pk, name, description, color, icon, sort_order (all not null). 7 built-in rows. Custom categories are ALREADY stored here by the backend with id `custom:<userId>:<uuid>`, max 20 per user, case-insensitive duplicate check, endpoint `POST /categories/custom`; this "owner hidden inside the text id" approach is fragile (LIKE queries), so it is to be replaced by a real owner column.
- `user_categories`: (user_id, category_id) unique, both FKs cascade (which categories a user selected).
- `daily_plans`: id, user_id, plan_date date, waking_seconds int, created_at; unique (user_id, plan_date).
- `plan_items`: id, daily_plan_id, user_id, category_id (FK to categories, NO cascade), planned_seconds, remaining_seconds, started_at; unique (daily_plan_id, category_id); partial unique index `plan_items_one_running_timer` on (user_id) WHERE started_at IS NOT NULL (the database itself enforces one running timer per user). This is the "category times with time left" table (per category per day).
- `time_entries`: id, plan_item_id, user_id, started_at, ended_at. ACTIVELY USED by the code (every Start inserts a row, every Pause/Switch closes it; the End-of-day summary "actual time" = sum of entries; Edit plan uses it). Keep it (a decision to ask Antigravity about it was cancelled because the code answered it). It has no indexes besides the primary key.
- Row counts on 10 Nov: users 1, user_categories 7, daily_plans 1, plan_items 1, time_entries 0, refresh_tokens 1.
- Good things found: one-running-timer rule and one-plan-per-day rule enforced by the DB; durations in whole seconds; timestamps with time zone; password hashed (argon2).

**Problems found (ranked):**
1. No time zone → real bug: "today" is computed as the UTC date in `timer.service.ts` (~line 97, `now.toISOString().split('T')[0]`) and `plans.service.ts` (~line 251). Example: a user in California at 5 pm on 10 Nov is already on 11 Nov in UTC, so the plan dated 10 Nov counts as "a past date's plan" and start is refused.
2. No migration history (no `backend/drizzle` folder; schema created with `db:push`).
3. `refresh_tokens`: no index on token_hash, expires_at nullable, no cleanup of old rows.
4. `time_entries`: no helpful indexes.
5. Email: the app already lowercases emails (zod transform in `auth.validation.ts`; Claude first wrongly said it did not), but the database does not enforce it.
6. Small: display_name and onboarding_done and created_at nullable; no check planned_seconds ≥ 0.
7. `stats.service.ts` reads `users.wake_time`/`bedtime` with RAW SQL for "similar routines" (must be changed when those columns move).

**Corrections Claude made about itself:** said the DB had nowhere to store custom categories (wrong, it already stores them with the id prefix); said emails could duplicate by case (the app prevents it; only the DB rule is missing).

**Target design (user approved on 10 Nov: "if something is not good, skip it"):**
- `users`: identity only (id, email lowercase, password hash, display name, created_at, updated_at, onboarding_done stays).
- NEW `user_schedules` (one row per user): user_id pk → users (cascade), wake_time, bedtime, morning_routine_minutes (0–720), wind_down_minutes (0–720), time_zone text (IANA name, e.g. Asia/Colombo; default 'UTC'), updated_at. Reason for splitting the routine: today only the total is stored, so a Settings page could not show the two parts (tests default to 45 + 45 = 90).
- `categories`: add `owner_user_id uuid null` → users (cascade), `created_at`; null = built-in. Two partial unique indexes: unique lower(name) where owner is null; unique (owner_user_id, lower(name)) where owner not null. Custom names max 30 characters. New custom ids = plain uuid. Keep `user_categories`, `daily_plans`, `plan_items` (add updated_at; check planned_seconds ≥ 0). Custom-category limit becomes ONE named constant, kept at 20 for now (may become 1 for free users later).
- REJECTED idea: one master "clock types" table (T01, T02…) with a master times table. Reason: wake time (clock), routine (minutes) and category times (seconds + remaining + started_at) have different shapes, so it would be full of empty columns and weak checks. Rule: one table per kind of thing, not per screen (wake/bed and routine are one row per user, so they share `user_schedules`). Also use UUIDs, not ids like U01/T01.
- History Week needs no new table (sum `plan_items` over 7 days). Weekly notification can be a local scheduled notification.
- Neon free tier: not a concern for now (about 255,000 rows per year for 100 users, likely tens of MB against 1 GB; check the Neon console for current free limits).
- Rejected: deleting a timer row after the time is used (History and the summary need it). Better: write to the DB only on start/pause/switch/stop (never every second), keep daily totals, and if space is ever an issue delete old detail rows after about 90 days.

**Migration safety plan (used in Prompt B):** baseline migration first and mark it as applied on Neon (otherwise `db:migrate` tries to create existing tables); the user reads the SQL before running; "add first, remove later" (migration 0001 adds and copies data, a separate 0002 drops old `users` columns only after the app has worked for days); each migration is one transaction; before/after check queries; a rollback SQL file; Neon history window of about 6 hours (not tested; check the console); backend-only branch (the mobile redesign rewrote register/onboarding screens, so mobile changes wait to avoid conflicts). Agents never connect to Neon; the user runs migrations.

---

## 6. The timer: lag and how it should work

- Symptom: Start and Pause each take about 5 seconds.
- Cause (from code, not yet measured): one Start runs about 10 sequential queries in a transaction (lock user row, find item, find plan, find running item, update it, close its time entry, read back, start target, insert entry, read back). Each trip from his laptop in Sri Lanka to Neon in the US costs about 0.25–0.3 s, so about 10 trips ≈ 2.5 s, plus database wake-up. Still to measure: browser Network tab (F12) timing of the `start` request.
- Android may suspend or kill the app in the background (especially Xiaomi, Oppo, Vivo, Samsung). A timer does not need to keep ticking: remember started_at and remaining, and compute from timestamps. Never trust a ticking Dart `Timer`; the screen can tick every second only to redraw. The "timer hits zero" notification must use an Android system alarm (a later task).
- Agreed direction: "phone first, server confirms". (1) The screen changes instantly on tap. (2) The phone also stores the timer state locally so it survives a killed app. (3) The server is told in the background and retries if offline. Caveat: if the phone clock drives the timer a user could change the clock; the server still checks/corrects, and this matters more with two devices.
- Backend fix: fewer round trips (target at most 4 for Start, Pause, Switch), one shared query for "plan item with category" (it is copy-pasted about five times), `UPDATE … RETURNING`, no repeated reads. Real fix for "worldwide": host the backend in the SAME region as the database before launch (backend to database should be milliseconds).
- Mobile part (optimistic UI) waits until after the database work.

---

## 7. Current status

Confirmed on GitHub `main`: redesigned app, layout fix, README, redesign PNG exports, profile screen with session alerts, CI passing as of the merges. Built features (old design, then redesigned, backend verified live on 9 Nov): Welcome, Register, Login, Onboarding (schedule, routine, result, categories), Setting Up, Daily Planning, Today, Active Timer, Switch sheet, Edit plan, Summary, offline/error states; backend auth, onboarding, plans, timer, summary, stats.

Not confirmed: the redesign tested on the real phone; the onboarding time picker (the wheel sheet he did not want; he never said what exactly he disliked or gave a reference picture) and the "setting up" animation (it showed a static "All set." screen, possibly a reduce-motion fallback because Windows animation effects were off) after the redesign.

Prompt statuses: A = done by the user (rules branch pushed, NOT merged). B = partly run, incomplete, never committed (see section 8). C = blocked (needs B first).

Secret check on the public repo: DONE by Claude on 17 Nov: 69 commits scanned for the Neon prefix `npg_`, DB URLs with passwords, and committed `.env` files; only placeholders in `.env.example`; no `.env` ever committed. So no Neon password reset is needed because of the repo. Other secret types (e.g. JWT keys) were not scanned beyond that.

---

## 8. Local repo state on 17 Nov (from the user's `git` output; unchanged on GitHub since)

- Local `main` = 645dca8, 26 commits BEHIND `origin/main` (c6de052), 0 ahead (the earlier "1 ahead" was a stale remote reference; 645dca8 is already inside origin/main). It is just old and fast-forwardable.
- Local branch `feature/db-schema-and-timezone` exists only locally and points exactly at c6de052 (EMPTY, no work of its own).
- ~17 old local branches (chore/docs-diet, chore/repo-cleanup, docs/agent-git-rules, feature/core-api-verify, feature/edit-plan-and-summary, feature/figma-workflow, feature/fix-backend-ci, feature/github-readme, feature/login-screen, feature/onboarding-redesign, feature/plan-and-today, feature/profile-page, feature/redesign-png-exports, feature/timer-and-switch, feature/welcome-screen, setup-flutter-migration, …). Most are merged. Safe clean-up: `git branch --merged origin/main` then `git branch -d <name>` (`-d` refuses unmerged ones).
- `git status` on 17 Nov: modified `docs/PROGRESS.md`; 22 "untracked" files that are only stale copies of work already merged on GitHub (profile, edit plan, summary screens/tests, `app_page.dart`, `redesign_layout_test.dart`, `setting_up_sky.dart`, `custom_category_dialog.dart`, categories tests/access/script, 2 PNGs, the progress yml); `trailer/` and `mobile/android/build/` untracked (they are git-ignored on current main, so they disappear after updating).
- NEW untracked work from an earlier partial Prompt B run (not on GitHub; contents NOT reviewed): `backend/drizzle/`, `backend/src/modules/categories/categories.constants.ts`, `category-name.ts`, `backend/src/utils/email.ts`, `backend/src/utils/user-date.ts`, `backend/src/tests/user-date.test.ts`, `backend/src/scripts/print-baseline.ts`, `backend/src/scripts/assert-profile-schedule.ts`. `schema.ts`, `package.json` and the services were NOT modified, so Prompt B is incomplete (no schema change yet, `db:push` still enabled).
- The user made a full backup copy: `T:\SLIIT\Project\Day-Balance-backup`.
- Prompt B (second run) stopped on purpose: unrelated uncommitted work exists, the branch already exists, and main is behind. Prompt C stopped: B's schema work not on main, local main 26 commits behind. That the agents refused to continue is the new rule working.

---

## 9. Other decisions and notes

- Do NOT run `git reset --hard`, `git clean`, `git checkout .` or `git stash` before the new work is copied to a safe place.
- ChatGPT's earlier explanation of the CI failure was wrong (blamed desugaring); trust the log.
- Neon region/dev-branch: no Neon dev branch; do not ask again.
- Before launch: auth rate limit 15 requests per 15 minutes per IP may lock out many phones sharing a carrier IP; CORS is `*`; `db:push` must become migrations; README says Node 18 (should be 22); the backend must be hosted (near the DB); about 4 test users in the DB (1 when read on 10 Nov) to clean; privacy policy needed (the app is worldwide); Google Play account; iOS later.
- `test-core-flow.ts` fails at step 11 because of the "minimum planned time" rule (a test bug, not an app bug).
- Offer pending: ChatGPT rules text (section 1). Also pending: decide the value of the free custom-category limit and a payment model later.

---

## 10. Next steps, in order (with the exact commands for the local clean-up)

**Step 1: merge the rules.** On GitHub open a pull request for `docs/agent-git-rules`, wait for green checks, merge, delete the branch. (This should happen before the local reset so AGENTS.md on main has the new rules.)

**Step 2: save the new work (PowerShell), then fix local `main`.**
1. Copy the 8 new items to a safe folder (example `T:\SLIIT\Project\db-wip`) keeping their folder structure: `backend\drizzle`, the 3 categories/utils/scripts/tests files listed in section 8. Also save the PROGRESS.md diff: `git diff docs/PROGRESS.md > T:\SLIIT\Project\db-wip\PROGRESS.diff`.
2. `git switch main`, `git fetch origin`. Check `git log origin/main..main --oneline` prints NOTHING (no local-only commits). Then `git reset --hard origin/main`. Git docs: `reset --hard` overwrites untracked files that collide with files in the target (that replaces the 22 stale copies) and leaves other untracked files (the new work, `trailer/`, `android/build`) alone. It discards the local edit to `docs/PROGRESS.md` (saved above).
3. `git status --short` should now show only the new untracked backend files (and `backend/drizzle/`). Paste it.
4. Recreate the branch: `git branch -d feature/db-schema-and-timezone` then `git switch -c feature/db-schema-and-timezone`.
5. Print the migration files to review: `Get-ChildItem backend\drizzle -Recurse -File | ForEach-Object { "=== $($_.FullName)"; Get-Content $_.FullName }`.

**Step 3: Prompt B in TWO threads** (it is large; the quota may run out and too much to review at once):
- B1 = migrations only: Parts 1, 2, 4, 5 of Prompt B plus the `schema.ts` update. Skip the backend code (Part 3). The earlier partial work must be INSPECTED and reused, not redone.
- Review the SQL (baseline, 0001, rollback) BEFORE running anything on Neon. Mark the baseline as applied, then `npm run db:migrate`. Migration 0001 only adds things, so the current backend keeps working afterwards.
- B2 = Part 3: backend code (`user_schedules`, time-zone helper, owner column, scripts).
- The user's own Codex quota: unknown whether it has reset. If not, wait rather than use Antigravity for migrations.

**Step 4: Prompt C** (timer speed-up) after B2 is merged.

**Step 5 (later, separate tasks):** mobile sends the device time zone at register/onboarding (e.g. a package that returns the IANA name); the 4th onboarding step "Choose categories" with the "?" help icon; mobile optimistic timer UI and local timer state; test the timer on the real phone (2-minute countdown, lock the phone, kill the app, switch, edit the plan while running); notifications at zero (Android 13 permission, exact alarms with fallback, boot receiver, server reconcile, battery-optimization tips for Sri Lankan phones); History Week + weekly notification; Settings; decide forgot password; launch preparation.

**Also later:** clean old local branches; set Git settings in section 4; make the final decision about public vs private repo.

---

## 11. Open questions to ask the user

1. Did the local clean-up (Step 2) work? Paste `git status --short` and the contents of `backend\drizzle`.
2. Is the Codex quota back?
3. Did you test the redesigned app (and Profile screen) on your phone? Does the onboarding time picker still look wrong (what exactly, and do you have a reference picture)? Does the "setting up" animation show?
4. What does the browser Network tab (F12) show for the `start` request?
5. Value of the free custom-category limit (kept at 20 for now) and the category-name format (first letter upper, rest lower; the downside is "NASA prep" becomes "Nasa prep").
6. Public or private repo?
7. Forgot-password: wanted (needs an email service) or not?

---

# APPENDIX: the three prompts (written for ChatGPT/Codex; A done by the user; B partly run; C not run)

## Prompt A: Git rules (AGENTS.md)

```text
TASK: Update only AGENTS.md (and nothing else) so the repo rules match how I work. Do not touch code.

BRANCH: Create a branch named docs/agent-git-rules from an up-to-date main. First run `git status`; if there is uncommitted work, STOP and tell me.

CHANGES TO AGENTS.md, section "## Git" (replace the current section completely):
- You may create branches. Naming: `feature/<short-name>` for a new feature; `fix/<short-name>` only for a fix to a feature that is already merged. Fixes made before the feature is merged stay on the same feature branch as commits.
- NEVER run `git add`, `git commit`, `git push`, `git merge`, `git rebase`, `git stash`, `git reset` or `git checkout -- <file>`. I commit and push myself.
- Never work on main.
- Branch from an up-to-date main. Use `git switch -c <name>`. Before switching, check `git status`; if there is unrelated uncommitted work, stop and tell me.
- At the end of EVERY task, print this block, nothing longer:
  Branch: <name>
  Files changed: <list, max 12 lines>
  Commit message: <one line, format below>
  Push after this commit: YES or NO  (say YES only when a set of related commits is complete and checks pass; otherwise NO and I will batch commits)
  Checks: <what was run and the result, 1-3 lines>
- Commit message format (Conventional Commits): `<type>(<area>): <short summary in present tense>`.
  Types: feat, fix, refactor, test, docs, ci, chore. Areas: db, auth, timer, plans, categories, onboarding, mobile, ci, docs.
  Example: `fix(timer): update the screen before the server replies`
  If the work needs more than one commit, give each commit message in order and list which files belong to each.

Also keep these existing rules: no secrets or .env in commits, no DROP/TRUNCATE/DELETE without WHERE, test users use @example.com, keep the final report under 20 lines.

AT THE END: show me the final AGENTS.md diff only. Keep the file under 45 lines.
```

## Prompt B: Database, migrations and time zone (to be run in two threads: B1 = Parts 1, 2, 4, 5 + schema.ts; B2 = Part 3)

```text
READ FIRST: AGENTS.md. Follow it exactly. IMPORTANT OVERRIDE for this task: do NOT run git add, git commit or git push. You may create the branch. At the end print the block described in AGENTS.md (branch, files, commit messages, "Push after this commit").

DATABASE RULES FOR THIS TASK:
- Do NOT connect to my Neon database. Do NOT run db:push, db:migrate, db:seed, test:live or any script that needs DATABASE_URL. Only write files; I run migrations myself after reading the SQL.
- Allowed checks: `npx tsc --noEmit`, `npm test`, `npm run build` in backend/.

BRANCH: feature/db-schema-and-timezone, created from an up-to-date main. This branch is BACKEND ONLY. Do not edit anything in mobile/ or design/.

BACKGROUND: Neon PostgreSQL, Drizzle ORM (drizzle-orm 0.45, drizzle-kit 0.31), schema in backend/src/db/schema.ts. The database was created with `db:push`; there is NO backend/drizzle folder and no migration history. Current tables: users (identity + wake_time, bedtime, routine_minutes, onboarding_done), refresh_tokens, categories (text id, 7 built-in rows plus custom rows whose id is `custom:<userId>:<uuid>`), user_categories, daily_plans, plan_items, time_entries. The app is WORLDWIDE, so "today" must follow the user's time zone. Today it is computed as the UTC date in timer.service.ts (startTimer, ~line 97) and plans.service.ts (~line 251). That is a bug: a user in California at 5 pm on 10 Nov is already on 11 Nov in UTC and gets "Cannot start timer for a past date's plan".

GOAL: clean schema, real migrations, per-user time zone, no repeated code, no behavior change that breaks the existing mobile app API.

PART 1 — Baseline migrations (do this first, nothing else changes yet)
1. Make drizzle-kit generate a baseline migration of the CURRENT schema (before any change below) into backend/drizzle. Name it 0000_baseline.
2. Write backend/drizzle/README.md (max 25 lines) explaining, for a beginner: this baseline already exists on Neon; before the first `db:migrate` I must mark it as applied by inserting its row into drizzle.__drizzle_migrations. Check the installed drizzle-kit/drizzle-orm version to find the exact table, columns and how the hash and `created_at` (folderMillis) are computed, and give me an exact, reviewed SQL statement (or a small script `npm run db:baseline` that prints the SQL and does NOT connect to the database). Explain why this is needed in 2-3 plain sentences.
3. Change package.json scripts: remove `db:push` (replace with a script that prints "db:push is disabled, use migrations"), keep db:generate and db:migrate.

PART 2 — Schema changes (Migration 0001 — "expand": add things, copy data, drop NOTHING)
a) users: add `updated_at timestamptz not null default now()`. Make `display_name` NOT NULL with default 'Hello!' (backfill nulls first). Make `onboarding_done` and `created_at` NOT NULL (backfill first). Add CHECK `email = lower(email)` (add it as NOT VALID? No: our data is test data; validate it, but first lowercase any existing emails in the same migration and verify no duplicates would result; if duplicates would result, the migration must fail with a clear message).
b) NEW table `user_schedules` (one row per user): user_id uuid primary key references users(id) on delete cascade; wake_time time; bedtime time; morning_routine_minutes integer not null default 0 check (>= 0 and <= 720); wind_down_minutes integer not null default 0 check (>= 0 and <= 720); time_zone text not null default 'UTC' (IANA name such as Asia/Colombo); updated_at timestamptz not null default now().
   Backfill: insert one row for every existing user, copying wake_time and bedtime; split routine_minutes evenly (morning = floor(total/2), wind_down = total - morning); time_zone 'UTC'.
c) categories: add `owner_user_id uuid null references users(id) on delete cascade` (null = built-in). Backfill from ids that start with `custom:` by parsing the uuid in the middle (verify it exists in users, otherwise leave the migration failing with a clear message). Add `created_at timestamptz not null default now()`. Add TWO partial unique indexes: unique (lower(name)) WHERE owner_user_id IS NULL; and unique (owner_user_id, lower(name)) WHERE owner_user_id IS NOT NULL. Add CHECK char_length(name) between 1 and 30 for custom rows only (owner_user_id IS NOT NULL) and do not break the 7 built-in rows (one built-in is "Unplanned/Extra capacity", which is longer than 30).
d) plan_items: add `updated_at timestamptz not null default now()`; add CHECK planned_seconds >= 0.
e) time_entries: add index (plan_item_id) and index (user_id, ended_at); add CHECK ended_at IS NULL OR ended_at >= started_at.
f) refresh_tokens: add unique index on token_hash; make expires_at NOT NULL (backfill nulls with created_at + 30 days); add index (user_id); make created_at NOT NULL.
g) Wrap the migration in one transaction if drizzle does not already do so. Before writing, read the generated SQL and fix anything unsafe (data loss, lock-heavy operations, wrong order).

PART 3 — Backend code (use user_schedules and owner_user_id; keep the API response shape working)
1. Update schema.ts to match Part 2.
2. Anything that reads or writes wake_time, bedtime or routine_minutes on `users` must use `user_schedules` instead: auth.service.ts (register + login responses), users.service.ts (profile get/update), plans.service.ts (~lines 91-108), stats.service.ts (it uses RAW SQL on users.wake_time/bedtime for "similar routines"; rewrite it against user_schedules, keep its privacy rule of 25+ users and keep the result the same), and every script in backend/src/scripts that inserts or reads these columns (test-live-user-experience.ts, test-core-flow.ts, test-onboarding-flow.ts, test-first-time-flow.ts, test-login-flow.ts, test-stats-endpoint.ts). Only edit scripts; do NOT run them.
3. API compatibility: responses must still include wakeTime, bedtime, routineMinutes (= morning + wind-down), onboardingDone, displayName, email, id, createdAt, and ADD morningRoutineMinutes, windDownMinutes, timeZone. The update endpoint (users.validation.ts) must accept the old `routineMinutes` (split evenly like the backfill) OR the two new fields, plus optional `timeZone`. Validate timeZone as a real IANA name (use Intl.supportedValuesOf('timeZone') or try/catch around `new Intl.DateTimeFormat('en-US', { timeZone })`). If a user has no time zone, use 'UTC'.
4. ONE shared helper (new file backend/src/utils/user-date.ts) that returns the user's local date string (YYYY-MM-DD) from `now` and an IANA time zone, using Intl. Use it everywhere "today" is needed (timer.service.ts, plans.service.ts, any other place that uses toISOString().split('T')[0] in src/ except scripts that only need a simple date). The past-date check must compare the plan date with the USER's local date. Add unit tests in src/tests (run by `npm test`) for: Asia/Colombo at 01:00 local, America/Los_Angeles at 17:00 local, Pacific/Auckland, a day-boundary case, and an invalid zone falling back to UTC.
5. Categories: replace the id-prefix logic (`custom:%` LIKE checks, customCategoryPrefix, canUseCategory) with the real owner_user_id column. Keep a single file for the access rule. New custom category ids should be plain randomUUID() strings. Put the limit in ONE exported constant (e.g. MAX_CUSTOM_CATEGORIES in categories.constants.ts) with value 20 for now (I may later lower it to 1 for free users). Name normalization in ONE function: trim, collapse repeated spaces, first letter uppercase, the rest lowercase, max 30 characters, reject empty. Duplicate check: case-insensitive against built-in names and this user's own custom names (the new unique indexes are the final guard: map the unique-violation error to the existing 409 response). Update deleteAccount so it relies on `on delete cascade` (remove the LIKE-based delete) but make sure the deletion order cannot fail on plan_items.category_id (which has no cascade: check this and fix the foreign key if needed, in the migration).
6. Auth: keep the zod lowercasing and ALSO lowercase+trim the email in one place used by register and login. Add a scheduled-free cleanup helper `deleteExpiredRefreshTokens()` in auth.service.ts (older than 7 days past expiry or revoked) that I can call from a script; do not add a cron.
7. Update existing unit tests (categories.test.ts etc.) for the new access rule and add tests for name normalization and for the user-date helper.

PART 4 — Migration 0002 (the "contract" step, do NOT mark it as required)
Create it as a separate file named so it sorts after 0001, containing only: drop columns wake_time, bedtime, routine_minutes from users. Put a comment at the top: "DO NOT RUN until the app has worked with user_schedules for several days." Do not apply or reference it in any script.

PART 5 — Safety package for me (create backend/drizzle/CHECKLIST.md, max 50 lines, plain English)
- Before: SQL to count rows in each table, SQL to list the one test user's wake_time, bedtime, routine_minutes, and a reminder to note the time (Neon keeps about 6 hours of history so I can restore if needed).
- The exact commands in order: baseline marking, then `npm run db:migrate`.
- After: SQL to confirm user_schedules has one row per user and values match the old columns, that custom category owner_user_id is filled, indexes exist, and a sample row from each changed table.
- Rollback: a separate file backend/drizzle/rollback/0001_down.sql that undoes 0001 (drop new tables, columns, indexes and checks in the right order). Say clearly that it must be run only if migration 0001 fails halfway or the app breaks, and that it is not needed once 0002 has been run.
- One SQL line I can run to set MY test account's time zone: UPDATE user_schedules SET time_zone = 'Asia/Colombo' WHERE user_id = (SELECT id FROM users WHERE email = '<my email>');

FINAL CHECKS (run each once): npx tsc --noEmit, npm test, npm run build. Do not run anything that needs the database. In the final report list anything you could not verify because it needs the database, and any decision you had to make that I did not specify.

COMMITS: propose 4 commits in order: (1) chore(db): add migration baseline and disable db push, (2) feat(db): add user_schedules, owner column, constraints and indexes (migration 0001 + rollback + checklist), (3) refactor(timer): use the user's local date for today (helper + tests + plans/timer), (4) refactor(categories): use owner_user_id and normalize names (+ users/auth/stats/script updates). Say "Push after this commit: NO" for 1-3 and "YES" for 4 only if all checks pass.
```

Notes for the new agent when resuming Prompt B: the working folder may already contain partial output (see section 8). Inspect it first and reuse what is correct instead of regenerating. Prefer splitting B into B1 (Parts 1, 2, 4, 5 + schema.ts) and B2 (Part 3). In B1, tell it to skip Part 3.

## Prompt C: Timer speed-up (backend). Run only AFTER Prompt B is merged (it uses the time-zone helper)

```text
READ FIRST: AGENTS.md. Follow it, with this override: do NOT run git add, git commit or git push. You may create the branch. At the end print the block described in AGENTS.md.

DATABASE RULES: do NOT connect to my Neon database. Do NOT run db:migrate, db:push, test:live or any script needing DATABASE_URL. Only run `npx tsc --noEmit`, `npm test`, `npm run build` in backend/.

BRANCH: feature/timer-speed, created from an up-to-date main (after feature/db-schema-and-timezone was merged). BACKEND ONLY. Do not edit mobile/ or design/.

PROBLEM: Start and Pause on the timer take about 5 seconds. My backend runs on my laptop in Sri Lanka and the database is on Neon in the US, so every database round trip costs roughly 0.25-0.3 s. startTimer in backend/src/modules/timer/timer.service.ts does about 10 sequential queries inside one transaction (lock user row, select target item, select plan, select running item, update it, close its time entry, re-select it with category join, update target, insert time entry, re-select target with category join). pauseTimer is similar. The app is WORLDWIDE, so moving the database is not the fix; fewer round trips is.

GOAL: reduce each Start, Pause and Switch to at most 4 database round trips, WITHOUT changing the API response shapes (StartTimerResult, PauseTimerResult, TimerStatus) or the business rules.

RULES TO KEEP (must still hold and stay tested): only one timer running per user; starting an already running item is idempotent; switching auto-pauses the running item and closes its time entry in the same transaction; remaining_seconds can go negative (overtime); remaining = remaining - (now - started_at); cannot start a timer on a past local date; concurrent requests from the same user are serialized; one running timer per user is also protected by the existing partial unique index plan_items_one_running_timer.

WHAT TO DO:
1. First MEASURE without a database: add simple timing to the service layer behind an env flag (TIMER_DEBUG=1 logs the number of queries and the time of each step) so I can run it locally and send you the output. Do not log user data.
2. Remove the repeated "select item with category join" blocks (copy-pasted five times) into ONE shared helper that fetches PlanItemWithCategory by ids in a single query. Reuse it in getStatus, startTimer and pauseTimer.
3. Reduce round trips: use `UPDATE ... RETURNING` instead of update + re-select; do the auto-pause and the time_entries close with one statement each (e.g. a single CTE or a single UPDATE ... FROM); fetch the target item AND its plan date in ONE query with a join; take the per-user lock with `pg_advisory_xact_lock(hashtext(user_id))` or keep SELECT ... FOR UPDATE, whichever is fewer round trips while still serializing the user's requests (explain your choice in 2 lines). Run independent reads with Promise.all where the driver allows it inside one transaction (note: one connection can only run one query at a time, so if a transaction cannot parallelize, say so and use a single combined SQL statement instead).
4. Check connection setup in src/db/connection.ts: confirm whether it uses the pooled Neon URL or the unpooled one and whether a new connection is created per request. If a pool is not reused, fix it. Write down the finding in 2 lines.
5. Add a lightweight check that the user's access token is verified without a database call (if authenticate.ts hits the database on every request, remove that call if the JWT already contains what is needed; otherwise leave it and tell me).
6. Add unit tests for the pure parts (time math already exists in utils/time-calculations.ts and tests/timer-math.test.ts: keep them passing). Add tests for any new pure helper. For the SQL changes, add a live script `src/scripts/test-timer-concurrency.ts` (NOT run by npm test; wire it into test:live) that I will run: register an @example.com test user, create a plan, start A, switch to B, pause B, start B twice (idempotent), run 5 concurrent starts on different items and assert exactly one ends up running, and clean up with a scoped delete for that user only. Do not run it.

DELIVER: a short report (under 20 lines): number of queries before vs after for start, pause and switch (counted from the code), the files changed, anything I must run myself (`npm run test:live`), and what the mobile app should do next (optimistic UI, local timer state, background confirm) as a note only, no mobile code.

COMMITS: propose (1) refactor(timer): share one query for plan items with categories, (2) perf(timer): cut database round trips for start, pause and switch, (3) test(timer): add concurrency live script. "Push after this commit: YES" only on the last one and only if checks pass.
```

Findings the agent for Prompt C already reported on 17 Nov (it stopped at the branch step): one module-level Neon `Pool` is reused (uses `DATABASE_URL`); JWT verification already runs without a database query.
