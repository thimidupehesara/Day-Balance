# Day-Balance: Full Chat History and Implementation Log

Source: this one chat only, from the first message (Mon 12 Oct 2026) to the last one I can see (Mon 30 Nov 2026). Nothing from other chats is used. Outputs from Antigravity, Codex and your terminal are reported as you pasted them to me. I never saw your repo's files directly, except GitHub's public front page. Where I am inferring something, I say so.

How to read this file: sections 1-3 are the big picture, 4-10 describe what was built and how, 11-14 are the process (Git, CI, prompts, problems), 15 is the day-by-day timeline, Appendices A-F hold reusable text, and Sections 16-30 (added 1 Dec after a completeness check) hold the detail that the first version only summarized or missed: the database design, design pipeline, onboarding and loading-screen specs, backend rules, testing guides, the full unrun prompts, tool setup, repo review, roadmap and open questions.

---

## 1. Who and what

- You (Thimidu) are a university student in Sri Lanka building a mobile app called **Day-Balance**, for students and heavy workers.
- The problem you wanted to solve: you plan by individual tasks (assignments, group project, tutorials, lab sheets), and your time estimates are wrong. Instead you plan by a few broad categories, and run a countdown timer for the one you are doing.
- You found no existing mobile app that does this.
- Your working preferences in this chat: simple English, step by step, detailed outputs, honest feedback, and (from 8 Nov) **"discuss first, write prompts only when I ask"**. You were frustrated several times by long prompts, by documents piling up, by Git confusion and by agents doing more than asked.

---

## 2. The app idea (as you described it)

- Wake up, plan the day, and put hours into categories (example: 7h Academic, 2h Entertainment).
- Starting a category starts a countdown from the budgeted time. You can pause it. Resuming continues from where it stopped.
- Example you gave: pause Academic after 1 hour to run an errand (Life/Family), come back, pause Family, resume Academic with 6h left.
- First-run questions: wake time, bedtime, how long you need to wind up, shower etc., to compute waking hours.
- Daily: "How would you like to plan today?", with up/down hour controls, a total of hours left that shrinks as you allocate, and a gentle warning if Entertainment is high.
- Fixed categories only (no sub-categories), each with a short explanation.
- Your category list: Academic, Life/Family, Entertainment, Personal/Reading, Career, Unplanned/Extra capacity, Rest/Recovery.
- Later wishes in this chat: an account system (register/login), a loading screen after choosing categories (sun rises and sets, moon, sun again, rotating friendly lines, inspired by the "Balanced" iOS app), and a first-time flow that leads into planning.

### Rules we settled on
- Only ONE timer runs at a time; starting one auto-pauses the other.
- Overtime is allowed: remaining time goes negative.
- Server time is the source of truth. Remaining = `remaining_seconds - (now - started_at)`. Never decrement a number every second (the app may be suspended).
- Planned time is in 30-minute steps, cannot exceed the user's waking time (computed by the server), and cannot go below the time already used (rounded up to 30 min).
- One plan per user per date; the date comes from the phone as `YYYY-MM-DD`. Creating or changing a plan for a past date is rejected.
- Starting a timer auto-pauses the previous one in a single database transaction. A partial unique index guarantees one running timer per user.
- A timer running past midnight keeps counting toward the plan it started on.
- The "people with a similar routine" line may only show real data: similar = wake time and bedtime each within 60 minutes, and it shows only when 25 or more other users match. Never a made-up number.

---

## 3. Decision history (what we chose and why)

| # | Date | Decision | Why |
|---|---|---|---|
| 1 | 12 Oct | React Native + Expo (TypeScript), iOS first | You have an iPhone, know some React and HTML/CSS. A Windows laptop cannot run Xcode, so Expo Go and EAS cloud builds were the way to reach iOS. |
| 2 | 12 Oct | No backend for the MVP, local SQLite | The timer and plan work on the phone. A server adds work. |
| 3 | 13 Oct | Name "DayFlow" (after "Plan Ahead" was critiqued as generic) | Claude's alternatives: DayBudget, HourBank, Allot, Burndown, Runway, Dayrun, Tally, Ledgr, Evenday. You chose DayFlow. |
| 4 | 13 Oct | Supabase as backend | Your request: "set it up for now". |
| 5 | 13 Oct | Rename to **Day-Balance** | Your choice. Claude's advice: no hyphen in the Android/iOS bundle ID (`com.<name>.daybalance`), because Android forbids hyphens. |
| 6 | 14 Oct | Switch to **Flutter**, **Android first**, **Neon PostgreSQL**, separate **Node backend** | A developer friend used Flutter; Apple costs about $100/year. Claude corrected: Google Play is a one-time $25 fee. |
| 7 | 14 Oct | Per-page/component handoff docs (Plan then Done) | So Cursor, Kiro or Codex could continue if Antigravity quota ran out. Later removed (see 12). |
| 8 | 14 Oct | Testing on Chrome and your own Android phone, no emulator | Your choice. |
| 9 | 14 Oct | Figma is the design source; Stitch rejected | Stitch looked obviously AI-generated. |
| 10 | 14 Oct | Use the CodeTea Figma plugin to export Flutter `.dart` files | Antigravity struggled with PNGs. Claude had advised against such plugins and admitted that was wrong for your case, with the caveat: use the exports as a reference for exact values, do not paste them into the app. |
| 11 | 14 Oct | Figma MCP (Framelink) + `FIGMA_LINKS.md` | Later hit Figma's free-plan rate limit (HTTP 429), so we stopped using it. |
| 12 | 14 Oct | Develop directly on the Neon `production` branch, no dev branch | Your decision, after the agent kept stopping to ask. Claude had recommended a `dev` branch and then dropped the point. |
| 13 | 22 Oct | Docs diet | Antigravity was producing documents instead of improvements. |
| 14 | 8 Nov | Move to **Codex (ChatGPT Plus)** as main tool, used locally; Antigravity as backup | Your choice; you found Codex better. |
| 15 | 8 Nov | ChatGPT redesigns the pages | Antigravity did not match what you wanted, especially onboarding. You said the ChatGPT redesign was "great". |

---

## 4. Tools, IDEs and agents

**Machines and environment:** Windows laptop (Acer, referred to in this chat), PowerShell, an iPhone and an Android device. Project path `T:\SLIIT\Project\Day-Balance`.

**IDEs and editors**
- **Antigravity IDE** (an agentic IDE; its config lives under `.gemini`, with an MCP config and Rules/Workflows tabs in "agent customization"). Main builder from 12 Oct to about 22 Oct.
- **VS Code**: recommended host for the **Codex extension** (VS Code and forks, or the CLI in a terminal). Your skills note lists IntelliJ/VS Code as strong.
- Chrome for `flutter run -d chrome`; your Android phone for `flutter run --profile`.

**Agents and AI tools**
| Tool | What it did in this chat |
|---|---|
| **Claude (this chat)** | Planning, stack advice, naming, reviewing agent output, writing prompts, CI explanations, Git rescue, honest corrections |
| **Antigravity (agent)** | Created and rewrote the repo, all early screens, the backend modules, tests, Neon setup, CI files, docs. It repeatedly did more than asked (see 14). |
| **Codex (ChatGPT Plus)** | From 8 Nov: orientation checkup, rewrote `AGENTS.md` (36 lines), stopped safely on Git ancestry problems |
| **ChatGPT (chat, connected to GitHub, Figma, Notion)** | Context-prompt target; later produced the redesign of all pages and theme |
| **Figma + CodeTea plugin** | Source designs; PNG and `.dart` exports |
| **Stitch** | Tried and rejected |
| **Other tools mentioned** | Cursor, Kiro (fallback agents), Postman (option for API tests), Neon console |

**Codex facts I looked up (8 Nov):** Plus includes Codex on web, CLI, IDE extension and iOS. Limits are two stacked windows (rolling 5-hour and weekly) shared across CLI, IDE and cloud tasks. "ChatGPT Work" draws from the same pool. Codex reads `AGENTS.md` automatically. Cloud tasks cannot reach your `.env`, phone or Flutter setup, so run it locally. Model names change often; use a smaller model for easy edits and the strongest for hard logic.

---

## 5. Final tech stack

**Mobile (`/mobile`)**
- Flutter 3.29.0 / Dart 3.7.0 (local machine), Material 3
- flutter_riverpod, go_router, dio (token interceptor with its own refresh client), flutter_secure_storage
- flutter_local_notifications + timezone (installed; the "time is up" notification was NOT wired yet at the end of what I saw)
- material_symbols_icons (Rounded), animations, google_fonts (added during the login screen work; the design uses Roboto)
- Android: core library desugaring is required by flutter_local_notifications and had to be enabled
- Package name `day_balance`; planned Android ID `com.<name>.daybalance`

**Backend (`/backend`)**
- Node, Express 5, TypeScript strict, Drizzle ORM + drizzle-kit, zod, argon2, JWT (15-minute access token, rotating refresh token stored hashed), helmet, cors, express-rate-limit
- Test runners: `tsx --test` for unit tests; `tsx` scripts for live tests
- Object-storage packages (`@aws-sdk/client-s3`, presigner) were added by Neon's setup and are unused

**Database:** Neon PostgreSQL. Tables: `users`, `refresh_tokens`, `categories` (7 seeded), `user_categories`, `daily_plans`, `plan_items`, `time_entries`.

**Repo (monorepo, public):** `mobile/`, `backend/`, `docs/`, `design/`, `.github/workflows/`, `AGENTS.md`, `.agents/`.

---

## 6. Features built and how (from the agent reports you pasted)

### Design system (from the Figma style guide and login frame)
- Colors: Canvas `#F8F5EF`, Surface `#FFFCF7`, Text `#292E28`, Secondary text `#62675D`, Primary sage `#49664D`, Outline `#85897D`, Error `#A43B32`, Paper `#EEE8DC`, Sage container `#E0E8DB`, Divider `#DDDCD2`, Error container `#F6E2DE`, White `#FFFFFF`.
- Category pastels: `#D4DEE5`, `#EBD3BC`, `#DDD3E4`, `#D9E2CF`, `#C9DEDA`, `#DEDED8`, `#E9CFCE`.
- Roboto: heading 32/38 medium, body 16/22, 14/20, caption 12/17, buttons semibold 14/20. Page inset 24dp, input radius 4, pill radius 100, button height 48dp, 48dp touch targets.
- Files: `app_colors.dart`, `app_text_styles.dart`, `app_theme.dart`, `app_icons.dart` (one place for all icons), `app_transitions.dart` (shared-axis forward/back, fade-through between auth and onboarding).
- The theme was later replaced by the ChatGPT redesign (not shown to me in detail).

### Shared widgets
AppPrimaryButton, AppSecondaryButton, AppTextField, AppPasswordField, DayBalanceLogo, AppBackButton, StepProgressBar, TapField (dropdown-looking field), InfoCard, PillStepper (`< 45 min >`), CategoryTile, AppTimePicker (three scrolling wheels: hour, minutes in 5-minute steps, AM/PM; replaced the Material clock dial you disliked), HoursLeftCard, ErrorStateView (offline/error states).

### Screens (old design, built from Figma PNG + `.dart`)
| Screen | Notes |
|---|---|
| 01 Welcome | Built from `_01_welcome.dart` |
| 02 Register | Name field made **required**; email, password, confirm; backend now requires and stores `displayName` |
| 03 Login | Validation, exact Figma error copy on wrong password, token storage, onboarding-or-home redirect, "Forgot password?" shows "coming soon" |
| 04 Schedule | Wake/bed time via the wheel sheet; hours awake handles bedtime after midnight (7 AM to 1 AM = 18h) |
| 05 Routine | Morning and wind-up `PillStepper`s (15-minute steps); routine can never exceed awake time; the sum is saved in `routine_minutes` |
| 06 Result | Built from the `.dart` only (no PNG existed): net hours to plan |
| 07 Categories | Tiles at full color when selected (a faded-tile bug was fixed), caption about changing categories later, at least one must stay selected |
| Setting Up | Real save plus a minimum display time (about 4.5s); failure shows an error state with "Try again" and "Back" (selections kept); reduce-motion fallback; texts in one constants file |
| 08 Daily Planning | Includes the zero-hours-left and over-allocated states |
| 09 Today | Category cards with remaining time, Start/Pause, total hours left |
| 10 Active Timer | 280dp circular dial, overtime in red, "Running since" detail, other categories row |
| 11 Switch sheet | "Pause X and start Y?" confirmation, only one timer at a time |
| 12 Edit plan | Slide-up modal; minimum-planned rule; unsaved-changes dialog; a running timer is not restarted when the plan changes (remaining changes by the difference) |
| 13 End-of-day summary | Planned vs actual paired bars, factual insight line, pull to refresh |
| 16 Error states | Loading, no connection, session expired |

Not built when I last saw: History Week (14), Settings (15), forgot password, the system notification at zero.

### Backend modules
- **Auth:** register (name required, email lowercased), login, refresh, logout, delete account; argon2; rate limit (15 requests per 15 minutes per IP in production).
- **Users:** profile and onboarding fields (wake time, bedtime, routine minutes, `onboardingDone`).
- **Categories:** list the 7, save the user's selection.
- **Plans:** create (idempotent per date), patch (minimum-planned rule), today, summary (planned vs actual, includes a running timer up to server now), `serverTime` in responses.
- **Timer:** start (auto-pause in one transaction), pause, resume; overtime as negative remaining; one running timer enforced by a partial unique index.
- **Stats:** `GET /api/stats/similar-routines` with the 25-user privacy threshold; returns `{ similarCount, totalUsers, showable }` and hides the exact count below the threshold.
- **Health:** simplified to `{ status: ok }` (Claude advised against exposing infrastructure details).

### Tests
- Mobile: 6 tests (login) -> 21 -> 60 -> 76 passing across the work I saw.
- Backend: 13 unit tests, then 17 (after the minimum-planned rule). Live scripts: `test-login-flow`, `test-stats-endpoint`, `test-first-time-flow`, `test-core-flow`, `test-onboarding-flow`, `test-live-user-experience`.
- On 8 Nov, `test:live` passed login, stats and first-time-flow against the real database, then failed `test-core-flow` at step 11. The cause is a **test bug**: the overtime simulation moves the timer back 3 hours, so the new minimum-planned rule correctly rejects the small edit. Fix not done.

---

## 7. Design pipeline

1. Designs in Figma (22 frames, plus a style guide and several states per screen).
2. Exports: PNGs, and CodeTea `.dart` files (23). Later organized into `design/exports/png` and `design/exports/dart`; `FIGMA_LINKS.md` maps each screen to its PNG, `.dart` file and Figma link.
3. Agent rule: look at the PNG, read the `.dart` export, then rebuild cleanly with theme tokens and shared widgets, responsive; never paste exported code, never edit `/design`.
4. Figma MCP was added to the rule, then removed after the 429 rate limit ("do not stop to ask; continue without it").
5. 06_onboarding_result had no PNG. Screen 17 (Setting Up) had no Figma design and was built from a written spec.
6. Claude's honest findings about onboarding: the time picker was never in Figma (only dropdown fields), so any tool had to invent it.
7. From 8 Nov, ChatGPT redesigned all the pages; you wanted to swap in its theme and screens.

---

## 8. CI/CD

Explained step by step on 14 Oct. Files proposed:
- `.github/workflows/backend-ci.yml`: Node 22, `npm ci`, `tsc --noEmit`, lint, `npm test`, `npm run build`, only when `backend/**` changes.
- `.github/workflows/mobile-ci.yml`: Java 17, Flutter stable, `flutter pub get`, `analyze`, `test`, `build apk --debug`, upload the APK, only when `mobile/**` changes.
- A backend deploy workflow was sketched for later (deploy hook after CI passes). Database migrations stay manual.
- Branch protection on `main` (require a PR) recommended.

**CI failures and fixes**
1. `TS18046 'regData' is of type 'unknown'` in `test-login-flow.ts`: type the JSON responses.
2. Mobile APK build: `flutter_local_notifications requires core library desugaring`: enable desugaring in the Android build (a real bug that Chrome runs never reveal).
3. Backend CI: `Invalid environment variables` because `npm test` ran the live scripts: split into `test` (unit only, runs in CI) and `test:live` (local, needs the backend running).
4. The backend check does not run on branches with no `backend/` changes (path filters), which is why the welcome-screen branch looked fine.
- GitHub emails you on failed runs; you can turn this off in Settings, Notifications, Actions.

---

## 9. Neon, database and secrets

- Neon's own dashboard prompt told Antigravity to run `neon init` and `neon deploy`, provision **object storage**, and install **8 Neon agent skills**. Claude first blamed scope creep, then corrected: Neon's prompt asked for it.
- The environment file has a pooled `DATABASE_URL` and a direct `DATABASE_URL_UNPOOLED` for migrations. `db:push` was used (no migration history yet).
- The first test inserted and deleted a user on the `production` branch.
- The category check confirmed the 7 seeded categories match your list (an earlier Antigravity summary had recited wrong names).
- Claude's advice (partly declined by you): use a `dev` branch, simplify `/health`, remove unused object storage.
- Secrets: the repo is **public**. Claude asked you to check history with `git log --all --oneline -S"npg_"` and to keep `.env` and `.env.local` out of Git. I never saw the result in this chat.

---

## 10. The timer lag (reported 8 Nov)

- Start and pause took about 5 seconds.
- Claude's analysis: the Neon database is likely in a US region (`us-east-2` was reported for storage) while the backend runs on your laptop in Sri Lanka; each query crosses the world, and starting a timer needs several queries in sequence. A sleeping Neon compute can add more.
- Checks: Neon console region; the browser Network tab timing for the `start` request; compare with `/health`.
- Fixes: optimistic UI (show the change instantly), fewer queries per action, a nearer database and backend host, use the pooled connection.
- The loading animation also stopped showing (static spinner with a Continue button); a likely cause is the reduce-motion fallback (Windows animation effects off). Not confirmed.

---

## 11. Git history and workflow

**Flow we aimed for:** one task, one branch, one pull request, wait for green checks, merge on GitHub, delete the branch.

**Things that went wrong**
- 14 Oct: Antigravity's migration listed files to delete; Claude advised a snapshot branch, keeping `.claude/settings.json` and checking `flutter doctor` first.
- The agent built far beyond "setup only" and later "page by page"; Claude advised stopping it, committing a snapshot, requiring a report first, and a new status vocabulary (PLANNED, DRAFT, DONE, PAUSED).
- Antigravity's GitHub login expired, so you pushed branches yourself.
- Repo cleanup on 14 Oct: merge `figma/` into `design/` with `git mv`, remove `neon.ts`, root `package.json`/`package-lock.json`, `skills-lock.json` and the Neon skills, untrack `.vscode`. Claude caught that the plan would delete your Figma rule and `/new-screen` workflow inside `.agents/`.
- 8 Nov: local `main` had split from `origin/main` (docs-diet commit ahead, PR #7 behind). Fixed with `git branch -f main origin/main` (no file changes), then one combined PR. A merge conflict (`docs/screens/summary.md` deleted by us) was resolved with `git rm`.
- Codex stopped on purpose because its branch would have carried three commits not on `origin/main`; that safeguard worked.
- 8 Nov evening: `git push` failed with "no upstream branch" on `feature/redesign-pages`; fixed with `git push --set-upstream origin feature/redesign-pages` (or `push.autoSetupRemote true`).
- Known PRs from this chat: PR #6 (timer + switch sheet), PR #7 (Edit plan + Summary). Many other branches existed: login-screen, welcome-screen, onboarding-redesign, plan-and-today, core-api-verify, figma-workflow, repo-cleanup, docs-diet, fix-backend-ci, agent-orientation, ignore-local-artifacts, redesign-pages, setup-flutter-migration.

**Green box (GitHub contributions):** commits count only on the default branch, so merging the PR is what counts; the commit email must match your GitHub account; private-repo contributions need a profile setting.

**Habits recommended:** `git config --global pull.ff only`, `git config --global push.autoSetupRemote true`, require PRs for `main`, `git branch --merged main` then `git branch -d` for cleanup, a safe tag (`before-redesign`) before big swaps.

---

## 12. Documentation system (created, then cut)

- Original system: a markdown file for every screen, component and backend module, with Status, Plan (written before coding), Done (replacing the Plan), and notes; `docs/PROGRESS.md` as the index; `AGENTS.md` for the protocol.
- Statuses redefined on 14 Oct: PLANNED, DRAFT (compiles, not tested), DONE (verified by running it), PAUSED.
- By 22 Oct the docs folder was huge; you said the agent wrote documents without improving the app. The **docs diet** reduced it to: `AGENTS.md`, `docs/PROGRESS.md` (status table, next step, known issues), `docs/setup.md`, `docs/DECISIONS.md`, `docs/backend/timer.md` and `plans.md`. The Plan/Done ritual and the Figma MCP step were removed.
- Quiet-run rules added: run each check once, no long success banners, no scheduled tasks, short reports.
- Claude's retrospective: the process was too heavy; code and Git history already tell most of the story.

---

## 13. Prompts and instructions written in this chat

Claude wrote these; most were sent to Antigravity or Codex by you. Prompts that were already run are described here and in Sections 16-27 by their requirements and outcome. Prompts that were NOT run yet (notifications, the core-flow test fix) and the Codex checkup prompt are pasted in full in Sections 22-24.

| # | Date | Prompt | Result |
|---|---|---|---|
| 1 | 13 Oct | Antigravity: Expo + Supabase setup (stack, schema, RLS, setup only) | Superseded by the Flutter switch |
| 2 | 13 Oct | Stitch: 14 screens for the first design | Stitch rejected |
| 3 | 14 Oct | Antigravity: migrate to Flutter + Node + Neon, handoff docs, Figma plan | Ran; overran scope |
| 4 | 14 Oct | Figma/Stitch design brief for Android (360x800, Material 3, anti-AI-look) | Figma used |
| 5 | 14 Oct | CI creation prompt | Workflows created |
| 6 | 14 Oct | ChatGPT context prompt (project, stack, tasks) | Used for the Figma bridge |
| 7 | 14 Oct | Scope-correction prompt after the overrun (report first, then wait) | Antigravity gave an honest report |
| 8 | 14 Oct | Docs-only status correction | Statuses redefined |
| 9 | 14 Oct | Login screen prompt (PNG, tokens, tests, live backend check) | Login built, tests passed |
| 10 | 14 Oct | API address + CORS + test user | Done |
| 11 | 14 Oct | Rebuild login from `.dart`; Figma table + rule + MCP test | Done |
| 12 | 14 Oct | Cleanup prompts (design folder, Neon leftovers, `.agents`) | Step 1 report; step 2 corrected |
| 13 | 14 Oct | Onboarding rebuild (icons, transitions, picker, widgets, 06 screen, category tint bug) | Built and tested |
| 14 | 14 Oct | Flow fix + Setting Up loading screen + similar-routines endpoint | Built (animation later stopped showing) |
| 15 | 14 Oct | Core API verify; Daily Planning + Today | Inferred done (scripts and screens exist later) |
| 16 | 22 Oct | Edit plan + Summary | Built and merged as PR #7 |
| 17 | 22 Oct | Docs diet + simpler rules | Done (docs 5 files by 8 Nov) |
| 18 | 8 Nov | Codex: read-only checkup + self-contained `AGENTS.md` | Done; found the Git split |
| 19 | 8 Nov | Codex: CI fix, notifications | CI fix done by you in `package.json`; notifications NOT started |
| 20 | 8 Nov | Core-flow test fix (step 11) | Not run |

Reusable pieces are in the appendix.

---

## 14. Problems, mistakes and corrections

**Agent behavior**
- Antigravity built more than asked (14 Oct setup, 22 Oct login), repeated its success banner four times, created too many docs, and stopped to ask about the production database branch even after you decided.
- Claude's fixes: report-first prompts, "STOP and report", status vocabulary, the docs diet.

**Claude's own errors in this chat (acknowledged)**
- Assumed your GitHub repo was private; it was public.
- Advised against Figma-to-Flutter export plugins; for you the `.dart` exports helped.
- Blamed Antigravity for scope creep with Neon, when Neon's own prompt asked for the extra services.
- Wrote "never ignore /docs or /design" into `.gitignore`, which made the docs growth worse.
- Wrote prompts you had not asked for after you said "discuss first" (you called this out).

**Open problems when I last saw them**
1. Timer start/pause lag of about 5 seconds.
2. Setting-up animation not showing.
3. Time picker design (now covered by the redesign).
4. `test-core-flow.ts` step 11 test bug.
5. Notifications at zero not wired.
6. Backend only on your laptop; CORS `*`; rate limit per IP may lock out phones on a shared carrier IP; `db:push` instead of migrations; README says Node 18; about 4 test users in the database.
7. Public vs private repo undecided; secret check result not shown.
8. A `trailer/` folder with video exports appeared in `PROGRESS.md` (not discussed here); keep videos out of the public repo.
9. You mentioned a "Keep track of what's going on" item that "is now gone"; I never found out what it was.

---

## 15. Timeline (dates are when the messages were sent)

**Mon 12 Oct**
- You describe the idea, categories, flows. Claude recommends React Native + Expo, timestamp-based timers, design questions, and a seven-step start plan.

**Tue 13 Oct**
- Naming: "Plan Ahead" critiqued; you pick DayFlow, then Day-Balance.
- Expo environment setup steps. Antigravity + Supabase prompt and Stitch prompt written. Three questions to ask a developer friend.

**Wed 14 Oct** (a very long day)
- Friend used Flutter; Apple costs about $100/year; you go Android-first. Claude corrects the Play fee ($25 one-time) and warns about emulator needs and Play closed-testing rules.
- Flutter + Neon + Node migration prompt; handoff-doc system; Figma/Stitch brief; ways to share designs.
- Antigravity migration plan; go with corrections.
- CI/CD explanation and workflow files.
- Context prompt for ChatGPT; idea to bridge Figma via ChatGPT.
- Antigravity overran scope; Claude advises stop, snapshot, report. Agent report; docs statuses corrected.
- Neon setup output; Neon's prompt explanation; Rules and Workflows for Antigravity.
- Login screen built; push fails (GitHub login expired).
- You drop the emulator; memory saved.
- CodeTea exports; Figma MCP set up; `FIGMA_LINKS.md`.
- CI errors (TypeScript, desugaring); email notifications; repo review (public); cleanup plan; step-1 report; corrected step-2 prompt.
- Roadmap; screenshots of the first onboarding screens compared with Figma; full onboarding fix prompt; dev-branch frustration; the onboarding build output; missing planning step and loading screen idea.

**Thu 22 Oct**
- Timer + switch sheet reported built; green-box advice; Edit plan + Summary prompt.
- Backend CI failure (`npm test` ran live scripts); the env-var explanation.
- Edit plan + Summary built; docs explosion; Claude writes the docs-diet prompt; "Keep track" item gone.

**Sun 8 Nov**
- You get ChatGPT Plus. Codex search and setup advice; Codex checkup prompt and notifications prompt.
- Codex report; Git state diagnosis; stacked drafts; merge conflict resolved; CI split in `package.json`; live test results; merge to main.
- You ask to talk before prompts; you report the ChatGPT redesign, the 5-second lag, the missing animation and the picker; Claude analyses latency and what is left.
- `git push --set-upstream` fix for `feature/redesign-pages`.

**Mon 9 Nov**
- Full handoff summary written inline.

**Mon 30 Nov**
- First handoff file `Day-Balance_handoff_2026-11-30.md` created (built from this chat and saved project notes); this history file created from this chat only.

---

## Appendix A: Figma rule (final version agreed in this chat)

Before building or changing a screen: find its row in `design/FIGMA_LINKS.md`, look at the PNG, read the `.dart` export, then build cleanly with our theme tokens and shared widgets, responsive. Never paste exported code, never import from `/design`, never edit `/design`. Do not call the Figma MCP unless I ask. If a screen has no design, build from my written spec and flag it.

## Appendix B: Quiet-run and docs rules

- Run each verification command once per task (`flutter analyze`, `flutter test`, `npx tsc --noEmit`, `npm test`, `npm run build`). Re-run only after a fix. Run `npm run test:live` once at the end of backend work.
- Do not print long success banners. Keep the final report under 20 lines.
- Update only `docs/PROGRESS.md`. Never create a document per screen, widget or feature. Do not repeat information in two files.
- Safety: no DROP, TRUNCATE or DELETE without WHERE; never commit `.env`; never print secrets.
- Git: one feature branch per task; never push to main (later rule: agents do not commit or push at all; you do).

## Appendix C: The 10 suggested Antigravity rules (condensed)

1. Read `AGENTS.md` and `docs/PROGRESS.md` first.
2. Build only what the current message asks; stop and report.
3. Ask before adding libraries, deleting files, installing tools or running database commands.
4. Never commit `.env`/`.env.local`; never print secrets.
5. Status words: PLANNED, DRAFT, DONE (only if run), PAUSED.
6. Say DONE only after running; run analyze and type-check before reporting.
7. UI follows the Figma exports and theme tokens.
8. One feature branch per task; never push to main.
9. No destructive database commands.
10. Explain in simple English.
(Workflows suggested: `/new-screen`, `/verify`, `/handoff`. I never saw whether you saved them.)

## Appendix D: Workflow files proposed

**backend-ci.yml:** on push to main and pull requests, paths `backend/**`; Node 22 with npm cache; `npm ci`; `npx tsc --noEmit`; `npm run lint --if-present`; `npm test --if-present`; `npm run build --if-present`.

**mobile-ci.yml:** same triggers for `mobile/**`; `setup-java` (temurin 17); `subosito/flutter-action` (stable, cache); `flutter pub get`; `flutter analyze`; `flutter test`; `flutter build apk --debug`; upload the debug APK as an artifact.

## Appendix E: Questions I suggested for a developer friend

1. How did the App Store review go, and what got rejected?
2. What was the hardest technical problem, and what would you do differently?
3. How did you test and find your first users (TestFlight, feedback)?
Bonus: what does the app cost to maintain after launch?

## Appendix F: Commands that came up often

```
git fetch --all --prune
git checkout main
git pull
git branch --merged main
git branch -d <name>
git push --set-upstream origin <branch>
git config --global pull.ff only
git config --global push.autoSetupRemote true
adb reverse tcp:3000 tcp:3000
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000
flutter run --profile --dart-define=API_BASE_URL=http://localhost:3000
npm test          (backend: unit tests only)
npm run test:live (backend running: live database tests)
```

---

# ADDENDUM (added 1 Dec after a completeness check)

---

## 16. Database design (original brief, 14 Oct)

Integers are seconds or minutes. The agent's real schema may have drifted a little; this is what the prompt asked for.

- **users:** id uuid PK (default `gen_random_uuid()`), email text unique not null (stored lowercase), password_hash text not null, display_name text, wake_time time, bedtime time, routine_minutes int default 0, onboarding_done boolean default false, created_at timestamptz default now(). (Register later required a name.)
- **refresh_tokens:** id uuid PK, user_id FK users on delete cascade, token_hash text not null, expires_at timestamptz, revoked_at timestamptz null, created_at. Tokens are stored hashed, rotated on use.
- **categories:** id text PK (slug), name, description, color, icon, sort_order. Seeded with the 7; read-only for clients. Category ids: `academic`, `life_family`, `entertainment`, `personal_reading`, `career`, `unplanned`, `rest`.
- **user_categories:** (user_id, category_id) composite PK.
- **daily_plans:** id uuid PK, user_id FK, plan_date date, waking_seconds int, created_at; unique (user_id, plan_date).
- **plan_items:** id uuid PK, daily_plan_id FK on delete cascade, user_id FK, category_id FK, planned_seconds int >= 0, remaining_seconds int (may go negative for overtime), started_at timestamptz null; unique (daily_plan_id, category_id); **partial unique index on (user_id) where started_at is not null** so only one timer runs per user.
- **time_entries:** id uuid PK, plan_item_id FK on delete cascade, user_id FK, started_at not null, ended_at null. Used for actual time (reporting).
- Authorization is enforced in the backend (always filter by the authenticated user's id). Supabase RLS was dropped with the Supabase plan.
- `db:push` was used instead of migrations (no migration history yet).

The earlier, abandoned Supabase design used the same tables with Row Level Security and a trigger that created a profile row for each new auth user.

---

## 17. Repository layout asked of the agent (14 Oct)

```
day-balance/
  mobile/    Flutter app
    lib/core/       theme, constants, network, router
    lib/features/   auth, onboarding, planning, timer, summary, settings
                    (each with data/, domain/, presentation/)
    lib/shared/widgets
  backend/   Node API
    src/config, db, middleware, modules (auth, users, categories, plans, timer),
        utils, app.ts, server.ts
  docs/      handoff docs
  design/    Figma exports and tokens
  AGENTS.md
  .github/workflows/
```
Package name `day_balance`, display name "Day-Balance", Android ID `com.<name>.daybalance`.

The very first Antigravity migration listing (14 Oct) planned to delete the Expo leftovers: `src/`, `assets/`, `scripts/reset-project.js`, `app.json`, `package.json`, `package-lock.json`, `tsconfig.json`, `node_modules/`, `.claude/settings.json`, and replace `AGENTS.md`, `README.md`, `.gitignore`. Keeping `.vscode/` and `LICENSE`. Claude asked to keep `.claude/settings.json`, snapshot the old state on a branch, and check `flutter --version` and `flutter doctor` first. The doctor result: Flutter 3.29.0 / Dart 3.7.0, Android toolchain OK, Chrome OK, Visual Studio OK, Android Studio OK, VS Code OK, only the Windows desktop device connected (no Android device).

---

## 18. Design pipeline in detail

**Frames and exports (as listed by Antigravity, 14 Oct)**
- 22 PNGs: 01_welcome, 03_login, 04_onboarding_schedule, 05_onboarding_routine, 07_choose_categories, 08_daily_planning, 08_daily_planning_over_allocated, 08_daily_planning_zero_hours_left, 09_today_home, 09_today_home_before_planning, 09_today_home_overtime, 10_active_timer, 11_switch_sheet, 12_edit_plan, 13_end_of_day_summary, 14_history_week, 15_settings_profile, 16_empty_error_states_loading, 16_empty_error_states_no_connection, 16_empty_error_states_session_expired, Day-Balance_style_guide, and "Registration content" (the cleanup renamed it `02_register.png`).
- 23 `.dart` exports (CodeTea): `_01_welcome` to `_16_...` including `_02_register` and `_06_onboarding_result`, plus `DayBalance_style_guide`. 06 had no PNG.
- `design/DESIGN_TOKENS.md` was only 17 lines and early; it may not match the real theme.
- `FIGMA_LINKS.md`: a table with Screen, PNG file, Dart file, Figma link (one row per frame or state; the link is "Copy link to selection" for the single frame so it contains a node id).

**The Android design brief (given to Figma/Stitch on 14 Oct)**
- 360 x 800 dp frame, Material 3 conventions (status bar, bottom navigation, back gesture, FAB, snackbars, bottom sheets).
- It had to feel hand-crafted, not AI-made. Avoid: purple-blue gradients, glassmorphism, glow shadows, identical card grids, stock illustrations, emoji as icons, centered-everything layouts, lorem ipsum. Prefer: a restrained palette (a warm neutral background, one accent, a muted color per category), flat solid colors, strong type hierarchy, whitespace, slightly asymmetric layouts, real copy, 8dp spacing, Material Symbols Rounded, tabular digits for timers, warm and non-judgmental copy.
- Screens: 01_welcome, 02_register, 03_login, 04_onboarding_schedule, 05_onboarding_routine, 06_onboarding_result, 07_choose_categories, 08_daily_planning (plus hours-at-zero and over-allocated states), 09_today_home (plus overtime, empty and running states), 10_active_timer, 11_switch_sheet, 12_edit_plan, 13_end_of_day_summary, 14_history_week, 15_settings_profile, 16_empty_error_states (no connection, session expired, loading skeleton), and a style guide frame (palette with hex values, type scale, spacing, radius, button, card, stepper, progress bar, input field, bottom nav). Priority screens: 08, 09, 10, 13.

**Why Stitch was rejected (Claude's three reasons, 14 Oct):** it reinterprets your Figma design (a copy of a copy, looks AI-made); its code is web code, not Flutter; its MCP gives Stitch's designs, not your Figma ones. Use it only for quick ideas for undesigned screens, then rebuild in Figma.

**Ways to get designs out of Figma (Claude's table)**
| Method | Result | Notes |
|---|---|---|
| PNG export (2x) | A picture | The agent estimates values |
| CodeTea `.dart` | Exact sizes, colors, text, structure | Use as a reference, not final code |
| SVG export | Logos, icons, illustrations | Put in `design/assets` |
| Dev Mode | Exact measurements | May need a paid seat |
| Figma MCP (official or Framelink) | Agent reads frames directly | Plan limits; free plan rate limit hit (429) |
| Figma API personal access token | Structured design data | Read-only token, never commit it |
| Variables/token plugins | Colors, fonts, spacing as JSON | Design system only |

**Why exported code is risky:** fixed positions and sizes break on other phones or with the keyboard open, messy nested code with hardcoded colors, and no behavior (no validation or navigation).

**Figma MCP setup:** a community server (Framelink, `figma-developer-mcp`) with a read-only personal access token in Antigravity's MCP config (never in the repo). The agent's check order became: find the row in `FIGMA_LINKS.md`, PNG, `.dart`, live Figma frame. On conflicts: do not guess; prefer live Figma values, use the PNG to check the look, list every disagreement. After the 429 rate limit, the MCP step was dropped.

**Tidy-your-Figma tip:** use Auto Layout, clear frame and layer names, and components so every export tool gives cleaner output.

---

## 19. Onboarding rebuild and loading screen in detail (14 Oct)

**What Claude saw in your screenshots (old Antigravity UI vs Figma)**
- Welcome: good.
- Register: centered title, shadowed buttons, extra field icons, "Full Name (optional)". Not rebuilt from Figma.
- Schedule: plain "Step 1 of 3" text and calendar icons; Figma has a progress bar, a thin back arrow and dropdown-style fields.
- Routine: default **285 minutes** (Figma: two 45-minute steppers, morning and wind-up).
- Categories: **selected tiles were faded** (selection drawn at low opacity); Figma uses full-color tiles with a green checkbox.
- Antigravity's summary had recited wrong category names (Deep Work, Routine, Exercise); the database and constants were actually correct.
- Figma has an extra screen, **06 Result** ("You have X hours per day. Let's plan it."), that the app skipped.
- After "Plan my day" the app went to a placeholder home. The correct first-time flow is Categories -> Setting Up -> Daily Planning -> Today.

**Flow order found in Figma:** 02 Register ("Create account") -> 04 Schedule (`YOUR DAY · 1 OF 3`, "Continue") -> 05 Routine (`2 OF 3`, "See my daily hours") -> 06 Result (`3 OF 3`, "Choose my categories") -> 07 Categories ("Plan my day").

**Design values read from the Figma screens**
- Schedule: title "When does your day begin?", subtitle "Start with your usual rhythm. You can change this whenever life shifts.", fields "Wake-up time" (7:00 AM) and "Bedtime" (11:00 PM), a paper card "Hours awake" (sun icon, big "16h 00m", progress bar, "7 AM — 11 PM awake · 8 hours of sleep"), the line "Next, we'll make room for your routines.", button "Continue".
- Routine: title "Leave room for the everyday.", rows "Morning routine" and "Wind-up routine" with pill steppers (default 45 min, 15-minute steps), helper lines ("Get ready, eat, ease into the day." and "Unplug and get ready for bed."), card "16h awake – 1h 30m of routines" with "14h 30m to plan", "Routines stay protected, outside your plan.", "Adjust in 15-minute steps.", button "See my daily hours".
- Categories: title "Your categories", heading "What fills your day?", subtitle "Keep what fits. You can change these later.", seven tinted tiles with square sage checkboxes, "7 categories selected", button "Plan my day". Claude added a caption: "You can add or remove categories anytime in Settings once you finish setup." (You had asked for "You can add more categories once you finish register." Claude pointed out that the app has fixed categories, so this wording is a product decision. Your later wish for custom categories came after this chat's visible range.)
- Welcome (from the screenshot): headline "Make room for your day.", subtitle "Plan your hours. Do one thing at a time. Leave room for life.", a small card of three category bars (Academic 3 h, Life/Family 2 h, Rest/Recovery 1 h), buttons "Get started" and "Log in".

**The time picker:** you disliked the Material clock dial and calendar icon. Replacement: a bottom sheet with three scrolling wheels (hour 1-12, minutes in 5-minute steps, AM/PM), a drag handle, Cancel/Done and a title ("Wake-up time" or "Bedtime"), at least 48dp targets, working with touch and mouse on web. Claude later pointed out Figma never designed a picker, so any tool had to invent it.

**Page transitions:** go_router `CustomTransitionPage` for all routes: forward = small horizontal shared-axis (about 300 ms, ease-out), back = reverse, auth to onboarding = fade-through. Chrome debug mode is not a fair smoothness test; use `flutter run --profile` on the phone.

**Icons:** `material_symbols_icons` (free, from pub.dev), Rounded, weight 400, outlined, mapped in one file (`app_icons.dart`). No emoji, never a calendar icon for time. If Figma used an icon not in the package, export an SVG into `design/assets/icons`.

**Setting Up loading screen (new, no Figma design, built from a written spec; `/onboarding/setting-up`)**
- It does the real save (wake time, bedtime, routine minutes, categories, `onboarding_done`), and finishes when the save succeeded AND about 4.5 seconds have passed. On failure: stop the animation, show the error style from Figma 16 with "Try again" and "Back" (selections kept). The system back button is blocked while saving.
- Animation drawn with CustomPainter (no new package): dawn (sun rises left, arcs, sets right) -> dusk to night (sky shifts, moon rises and sets, stars twinkle) -> sun rises again as the "ready" frame. New color tokens allowed (sun warm, night sky, star). RepaintBoundary, 60 fps, dispose controllers.
- Text under the animation, cross-fading every 1.8 s: "Reading your rhythm..." -> a personal line ("You're awake about 16 hours a day.") -> the social-proof line -> friendly lines ("Folding your hours into tidy piles...", "Teaching the clock to relax...", "Making room for the good stuff...") -> "Setting up your day..." -> "All set." All texts live in one constants file.
- Social proof must be **real data only**: `GET /api/stats/similar-routines` returns `{similarCount, totalUsers, showable}`; `showable` is true only when 25 or more other users have wake time and bedtime each within 60 minutes. If not showable, the request fails, or it takes over 1.5 s, show "Every plan leaves room for life." instead. Never a made-up number; app stores can reject deceptive claims. Aggregate numbers only, never personal data.
- Accessibility: if reduce motion is on (`MediaQuery.disableAnimations`), show a static sun with a simple progress indicator and the same lines; a Semantics label "Setting up your day".
- Reported problem on 8 Nov: the animation did not show (spinner, "All set.", Continue button).

**Planning vs onboarding (Claude's explanation):** onboarding is about you and happens once; planning is about today and happens every morning. On day one planning follows setup directly. The categories screen's button said "Plan my day".

---

## 20. Backend rules, plan and timer requirements (14 Oct and 22 Oct prompts)

**Core API verification rules (the ten rules)**
1. Server time is the source of truth. Start, pause and resume use the server's `now()`; every timer and plan response includes `serverTime` so the phone can correct for clock differences.
2. `waking_seconds` is computed by the server from the profile (wake time, bedtime, routine minutes). Total planned seconds may not exceed it (400 with a clear message). Planned values are multiples of 1800 s and not negative.
3. One plan per user per date; the date comes from the phone as `YYYY-MM-DD`. Creating the same date again returns the existing plan (idempotent).
4. Start: set `started_at`, open a `time_entries` row, and auto-pause any other running item (compute its remaining, close its entry) in ONE transaction. The one-running-timer rule must hold even with two simultaneous requests.
5. Pause: `remaining = remaining - (now - started_at)`, clear `started_at`, close the entry; remaining may go negative (overtime), and the API and types allow it.
6. Editing planned seconds while a timer runs: remaining changes by the difference (new minus old); the timer is not restarted.
7. A timer running past midnight keeps counting toward the plan it started on.
8. Actual time per category = sum of its `time_entries` (an open entry counts until now); a summary endpoint returns planned vs actual for a date.
9. Security: user A cannot read, edit or start user B's plans or items (404 or 403, tested with two users); every endpoint requires a valid token (401 otherwise).
10. Edge cases: starting an already running item is idempotent, pausing a non-running item gives a clear error, changing or creating a plan for a past date is rejected (400).
The live test `test-core-flow.ts` printed all of these as verified on 8 Nov up to step 10 (it failed at step 11, see Section 23).

**Daily Planning and Today requirements (14 Oct prompt)**
- After the Setting Up screen a new user lands on Daily Planning; a returning user lands on Today, which shows the "before planning" state if there is no plan for today (phone's local date).
- Planning: only the user's chosen categories, a `< 2h 30m >` stepper in 30-minute steps, "Hours left to plan" that starts at net hours (awake minus routines) and shrinks, never below zero in the UI, with the zero-hours-left and over-allocated states exactly as designed; a gentle nudge when Entertainment is above 30% of the planned time (use the Figma wording); "Start my day" saves through the API.
- Today: greeting "Hello, <name>" (fallback "Hello!"), total hours left, one card per category (planned, remaining, a progress bar in the category color, Start/Pause), Edit plan button, only one card running at a time, pull to refresh, loading/error/no-connection states from Figma 16.
- Live countdown: do NOT decrement every second. Compute remaining from `remaining_seconds` and `started_at`, corrected by the `serverTime` offset, refreshing the display every second; correct after closing the app or backgrounding (recompute on resume); overtime shown as "+0:12:30 over".

**Edit plan and Summary requirements (22 Oct prompt)**
- Edit plan reuses the planning widgets (PillStepper, hours-left card, category rows); same 30-minute steps and states; a running timer is not restarted; cannot plan below time already used (rounded up to 30 min), with a line such as "You've already used 3h here, so 3h is the minimum." enforced by the backend too (400); cannot remove a category that already has used time; unsaved-changes confirmation on cancel; modal slide-up transition; Today refreshes after saving.
- Summary: per-category planned vs actual (paired bars in category colors), totals, one factual insight line from the user's own numbers ("You used 5h 20m of your 7h Academic time."), never scolding or invented statistics; empty states (no plan today, nothing tracked) and a running timer counted up to now; pull to refresh. The Figma bottom bar shows "Today" and "History"; History currently opens the Summary until screen 14 exists.

**Agent report differences (22 Oct):** Figma MCP hit the rate limit; the screens were built from PNG and `.dart`. Test counts: 76 Flutter tests and 17 backend unit tests passed.

**Other backend facts from the logs:** `GET /health` returns `{status, timestamp, environment}`; the auth rate limit is 15 requests per 15 minutes in production and relaxed in development and test; the live "user experience" script walks register, onboarding, plan, today, timers with a test user "Maya".

---

## 21. Testing guide

**Where to run the app**
- Chrome (`flutter run -d chrome`): fast for layout; does not test secure storage, notifications or background timers realistically; needs CORS for localhost (added). Use a window about 360 px wide.
- Android phone: enable Developer options and USB debugging, check `adb devices`, then `adb reverse tcp:3000 tcp:3000` and `flutter run --profile --dart-define=API_BASE_URL=http://localhost:3000`.
- Emulator: not needed (your decision). If used, the host is `10.0.2.2`.
- `api_constants.dart` resolves the base URL in one place: web localhost, emulator 10.0.2.2, a real phone via the `--dart-define`.

**Test users:** `npm run create-test-user` (email `test@daybalance.dev`, password from `TEST_USER_PASSWORD` in the environment, safe to run twice). Live scripts use `@example.com` users and delete them afterwards. A fresh registered user lands on onboarding after login; an onboarded user goes to Today.

**Why you saw only the login page in Chrome:** logged-out users are sent to login first; onboarding screens appear only after login for a user with `onboardingDone` false.

**Phone test for the timer (given 22 Oct and 8 Nov)**
1. Register or log in, finish onboarding, plan a day -> Today shows your categories.
2. Start Academic, wait 2 minutes -> the time counts down.
3. Lock the phone 2 minutes, unlock -> about 2 minutes lower, not frozen.
4. Swipe the app away and reopen -> still correct.
5. Switch category -> Academic pauses and keeps its remaining time.
6. Resume Academic -> continues from where it stopped.
7. Edit plan while a timer runs (add 30 min) -> the timer keeps running; remaining goes up 30 minutes.
8. Open the End-of-day summary -> planned vs actual looks right.
9. Do transitions feel smooth in profile mode?
(Results were not reported in this chat except the lag in Section 10.)

**Live backend sequence:** `npm run dev` in one terminal, `npm run test:live` in another. On 8 Nov: login/stats/first-time flow passed; core flow passed steps 1-10 and failed step 11. The `ECONNREFUSED` error when the server was off is expected.

---

## 22. Notifications prompt (not run, full text from 8 Nov)

Note: your later Git rule says agents must not commit or push, so adapt the Git lines.

```
Task: add local notifications that ring when a category's time runs out, even if the app is closed. Branch: feature/timer-notifications from updated main (git pull first; if main is not up to date or has uncommitted changes, stop and tell me). Follow AGENTS.md. Use the package already in the project (flutter_local_notifications with timezone); add nothing else without asking. Android only. Do not touch other screens. Do not push.

Behavior:
1. When a timer starts or resumes, schedule ONE notification for the moment its remaining time reaches zero. Use remaining_seconds and the server-time correction the timer screen already uses (not the phone clock alone). Title: the category name. Text: "Your <category> time is up." Tapping opens the active timer screen for that category.
2. Cancel or reschedule when the timer is paused, switched (cancel the old one, schedule the new one), the plan is edited (remaining changes), the user logs out, or the timer is already in overtime. Use a stable notification id per plan item so a reschedule replaces the old one.
3. Permissions: ask for the notification permission (Android 13 and above) at a sensible moment, the first time a timer starts, with a friendly one-line explanation, not at app launch. Use exact alarms for accuracy (zonedSchedule with the exact, allow-while-idle mode). If the exact-alarm permission is not granted, fall back to an inexact schedule instead of failing. Create a notification channel named "Time's up" with default importance and sound. Add what the Android manifest needs (including the boot receiver so scheduled notifications survive a restart) and confirm that core library desugaring is still enabled.
4. On app start and when the app returns to the foreground, reconcile: read the server state (running timer and remaining time) and make the scheduled notification match it.
5. If notifications are turned off in system settings, the app must not crash; show a small friendly hint on the timer screen ("Notifications are off, so you won't hear when time is up").

Checks (run each once): unit tests for the scheduling logic (what is scheduled and cancelled for start, pause, switch, edit and logout) using a fake notification service; flutter analyze; flutter test; flutter build apk --debug. Do not run anything against my database. Update only docs/PROGRESS.md.
Report in under 20 lines, including: how to test on my phone (start a 1-minute category, lock the phone, wait) and general battery-optimization steps for common Android brands (my phone is used in Sri Lanka).
```

---

## 23. Core-flow test fix prompt (not run, full text from 8 Nov)

```
Fix backend/src/scripts/test-core-flow.ts. Test script only; do not change app rules. Follow AGENTS.md. Do not push.

Problem: step 11 (editing planned time while a timer runs) fails with 400 "You've already used 3h here, so 3h 30m is the minimum." Step 10 simulates overtime by moving started_at about 3 hours back, so the "minimum planned" rule (used time rounded up to 30 minutes) correctly rejects the small edit. The rule is right; the test is wrong.

Do this:
1. Move the Rule 6 check (edit planned_seconds while the timer runs, remaining changes by the difference and started_at is unchanged) to BEFORE the overtime simulation, while only a few seconds have been used.
2. After the overtime simulation, add a separate check: try to set planned below the minimum and expect 400 with the friendly message; then set planned to the minimum (used time rounded up to 30 minutes) and confirm the category leaves overtime (remaining is zero or positive).
3. Keep all other steps and the cleanup of test users (it must still run if a step fails).
4. Make the script clearly print which step passed or failed. Remove the duplicate "injected env" noise if it comes from loading dotenv twice.
5. Run npx tsc --noEmit once, and run npm run test:live once with the backend running (npm run dev in another terminal). Commit "test: fix core-flow test for minimum planned rule". Report in under 10 lines.
```

---

## 24. Codex orientation prompt (run 8 Nov) and its report

Prompt (pasted into Codex with the repo open):
```
Read AGENTS.md and docs/PROGRESS.md. This is a Flutter (mobile/) plus Node/Express/TypeScript/Drizzle (backend/) app on Neon PostgreSQL, called Day-Balance. I am switching to you from another tool, so first get oriented. Do not change any app code in this task.

1. Report in under 20 lines: current branch, whether main is up to date with origin/main, which screens exist in mobile/lib/features and which are done or placeholders, whether docs/ is small (count the files), and whether `npm test` in /backend runs only unit tests. Do not run anything that needs my database.
2. Make AGENTS.md self-contained for you. It must be under 40 lines and contain: project summary; how to run backend and mobile (Chrome and Android phone with adb reverse); the Figma rule (look at design/FIGMA_LINKS.md, the PNG and the .dart export in design/exports, then build cleanly with our theme tokens and shared widgets, responsive, never paste exported code, never edit /design; do not use the Figma MCP); the safety rule (no DROP, TRUNCATE or DELETE without WHERE, never commit .env, never print secrets); the git rule (one feature branch per task, small commits, never push to main, I push and merge); the quiet-run rule (run each check once per task: flutter analyze, flutter test, npx tsc --noEmit, npm test, npm run build; do not print long banners; keep the final report under 20 lines); the docs rule (only update docs/PROGRESS.md; never create a doc per screen or widget). Copy these from .agents/rules and .agents/skills if they exist there, then keep those files as they are.
3. Create a branch chore/codex-setup, commit only AGENTS.md, and stop. Tell me what you changed and anything in the repo that looks wrong or unfinished.
```
Codex's report: it started on `main`; local `main` had diverged (1 ahead, 2 behind); screens built were Welcome, Register, Login, Onboarding (Schedule, Routine, Result, Categories, Setting Up), Daily Planning, Today, Active Timer, Switch Sheet; Summary and Settings were placeholders and Edit Plan absent in that checkout (it was merged on GitHub as PR #7 but not yet pulled); History inactive; `docs/` had 5 files; `npm test` still ran live scripts and `test:live` was absent; it rewrote `AGENTS.md` to 36 lines and corrected three lines in `docs/PROGRESS.md` (commit `d3bae13`); no app code changed, no database commands, no pushes. `PROGRESS.md` on that checkout also listed a "Product launch trailer" (`trailer/`) and a known issue that trailer branch creation was denied; trailer files stayed local and uncommitted.

What Codex's second run did: its branch-ancestry safeguard stopped it because the current branch held three commits not on `origin/main` (docs diet `645dca8`, `AGENTS.md` `d3bae13`, ignore trailer and build artifacts `f8a2ea5`). That was the rule working as designed.

**Git state you pasted (8 Nov):** `origin/main` was `1d8cd30` (merge of PR #7). Local `main` held the docs-diet commit `645dca8`, which also existed on `origin/chore/docs-diet`. The working branch was `feature/ignore-local-artifacts` with modified `docs/PROGRESS.md` and untracked `mobile/android/build/` and `trailer/`. Claude's steps: `git branch -f main origin/main` (moves the label, touches no files), read-only checks, then one combined PR for the three drafts; the one merge conflict (`docs/screens/summary.md` deleted by us) was resolved with `git rm docs/screens/summary.md`, `git rm -f docs/screens/edit_plan.md`, then `git commit`; `git merge --abort` was the undo. Afterwards your `package.json` change for `test` and `test:live` was pushed and merged.

---

## 25. Antigravity Rules and Workflows (what they are and what was suggested)

- **Rules** are instructions the agent follows every time (the ten rules in Appendix C). **Workflows** are saved prompts you trigger by typing `/name`.
- `/new-screen <name>`: list the Figma files for the screen, write the plan in the screen doc, build with tokens and shared widgets including loading/error/empty states, test against the real backend, run analyze and test, replace the plan with a Done section, update `PROGRESS.md`, create the branch `feature/<name>`, commit and push, report, STOP. (Later changed to PNG + `.dart` first, and the plan/Done steps were removed by the docs diet.)
- `/verify`: run `flutter analyze` and `flutter test` in `/mobile`; `npx tsc --noEmit` and `npm test` in `/backend`; report PASS/FAIL; list doc statuses that look wrong; do not change code; STOP.
- `/handoff`: update docs honestly, add a "Next step" line, commit and push, give a 10-line summary of what is finished, half done, next and known bugs.
- Rules stored in the repo by Antigravity: `.agents/rules/figma_rules.md`, `.agents/rules/git_rules.md`, `.agents/skills/new-screen/SKILL.md`. Codex does not read `.agents/rules`; it reads `AGENTS.md`.
- I never saw whether you saved the suggested rules in Antigravity's Rules tab.

---

## 26. CI/CD detail

**What CI is:** every push is checked on a clean machine (install, analyze, test, build). A red X on the PR shows which step failed. CD (deploy) comes later.

**Flow:** branch -> push -> PR -> checks run -> green: merge -> (later) backend deploy. Path filters mean the backend check does not run for Flutter-only branches.

**Setup advice:** put keys only in GitHub *Settings -> Secrets and variables -> Actions* (never in yml or committed `.env`); in *Settings -> Branches* require a PR for `main`; GitHub gives limited free Actions minutes for private repos (generous for public). Backend deploy: Render or Railway deploy-hook workflow (`workflow_run` after Backend CI succeeds); migrations stay manual at first. Mobile release CD (signed AAB on a version tag) is much later and needs keystore secrets; the first Play upload is manual.

**Mismatch to remember:** CI uses `channel: stable` Flutter while your laptop has 3.29.0; pin CI with `flutter-version: 3.29.0` if the two disagree. If the build complains about Java, change 17 to 21.

**Run checks yourself before pushing:** `flutter analyze` and `flutter test` in `mobile/`, `npx tsc --noEmit` in `backend/`, and `flutter build apk --debug` whenever you change Android settings or add native packages.

**Failure emails:** turn off in GitHub Settings -> Notifications -> Actions.

**Green box:** commits count only on the default branch, so merging the PR counts. The commit email must match a GitHub-verified email; private-repo contributions need the profile setting.

---

## 27. Repo review (public front page, 14 Oct)

- The repo was **public** with an **MIT** license, 12 commits at the time, 0 stars. Root: `.agents/`, `.github/workflows`, `.vscode/`, `backend/`, `design/`, `docs/`, `figma/`, `mobile/`, `.gitignore`, `AGENTS.md`, `LICENSE`, `README.md`, `neon.ts`, `package-lock.json`, `package.json`, `skills-lock.json`.
- `.gitignore` covered Flutter, Node, `.env`, `.env.local`, `backend/.env`, `.neon`, `.vscode/*` (except settings.json and launch.json). Claude advised ignoring all of `.vscode`.
- README issues: `CORS_ORIGIN` default `*`, "Node.js 18+" (CI uses 22), setup mentions `db:migrate` while `db:push` was used.
- Cleanup plan: merge `figma/` into `design/` (`design/exports/png`, `design/exports/dart`, `design/FIGMA_LINKS.md`, `design/assets`); remove the Neon skills in `.agents/skills` and `skills-lock.json`, `neon.ts`, root `package.json` and `package-lock.json` (nothing depended on them) but **keep** `.agents/rules` and the `/new-screen` skill; untrack `.vscode`; update all `/figma` references; update the README. Antigravity's audit showed 46 files in `/figma` (22 PNG, 23 dart, 1 table), 0 duplicates with `/design`, and 11+ references to `/figma`.
- The audit also found `main` on the laptop was an old skeleton commit while GitHub's `main` had 12 commits; Claude told Antigravity not to branch the cleanup from the stale copy.
- Public vs private: decide on purpose. MIT plus public lets anyone reuse and sell your code. Making it private is *Settings -> General -> Danger Zone -> Change visibility*.
- Secret check to run: `git log --all --oneline -S"npg_"` and `git log --all --oneline -S"postgresql://"`; reset the Neon password if anything real appears.

---

## 28. Roadmap and launch checklist (as of 9 Nov, from this chat)

**Next steps in order**
1. Push `feature/redesign-pages`, open a PR; tag a safe point first (`git tag before-redesign main`, push the tag).
2. Measure and fix the timer lag (Section 10).
3. Replace the theme with the ChatGPT theme, then swap screens one by one keeping the logic (controllers, repositories, API) and replacing only the looks; one PR per screen.
4. Test the timer on the Android phone (Section 21).
5. Notifications at zero (Section 22).
6. History Week (14) and Settings (15) in the new design.
7. Decide on forgot password (needs an email service; the button shows "coming soon").
8. Launch preparation.

**Launch checklist**
- Host the backend somewhere always on, near the database.
- Restrict CORS; fix the sign-in rate limit (per-IP limits can lock out many phones that share a carrier IP, and token refresh also counts; limit by account or IP plus email).
- Move from `db:push` to real migrations; clean the test users from the database.
- Choose the Android application ID (`com.<name>.daybalance`, no hyphen); changing it after publishing means a new listing.
- Google Play developer account: one-time $25. New personal accounts have had to run a closed test with a minimum number of testers (12 for 14 days when I last looked); check current rules.
- Privacy policy; app icon; signing key; store listing; keep videos out of the public repo.
- Apple (later): about $99 per year.
- Battery optimization on Android phones in Sri Lanka (Xiaomi, OPPO, Vivo, Samsung and others kill alarms): ask the notification task for per-brand steps.

**Codex usage habits (8 Nov):** one small task per prompt, a new thread per task, small/fast model for simple edits and the strongest for hard logic, avoid fast mode and image generation (they use limits faster), paste only the last 20 lines of logs, check `/status`.

---

## 29. Open questions and unresolved items at the end of this chat

- Did the secret check run and was the repo made private or left public?
- Is the `feature/redesign-pages` PR open, and was `before-redesign` tagged?
- What exactly was disliked about the time picker, and is there a reference picture?
- Does the loading animation show on the Android phone, or only fail in Chrome?
- What did the Network tab show for the `start` request, and what region is the Neon project in?
- What did ChatGPT deliver for the redesign (Flutter code, images, or Figma)?
- Was the "Keep track of what's going on" item (mentioned on 22 Oct) restored? I never found out what it was.
- The Antigravity Rules/Workflows suggestions: saved or not?
- Is forgot password wanted before launch?

---

## 30. What this file still does not contain

- Anything from other chats or from after 9 Nov in this chat's visible range, except the two file requests on 30 Nov and 1 Dec.
- Your repo's actual files: I only saw GitHub's public front page, `.gitignore` and the README, plus the outputs you pasted.
- The full text of prompts that were already run (Expo + Supabase, the Stitch prompt, the Flutter migration prompt, the login prompt, the cleanup prompts, the onboarding rebuild prompt, the loading-screen prompt, the core API and Plan/Today prompts, Edit plan + Summary, the docs diet). Their requirements and outcomes are in Sections 2, 6, 12 and 16-27; the wording itself is in the chat history.
- Exact screenshots (the first-screen screenshots you sent are described in Section 19).
- Anything the agents did that they did not report.
