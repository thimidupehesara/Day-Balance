# Core Bugs & Timer Fix Tasks

## Task 1: Create branch fix/core-bugs-and-timer
- [x] 1.1 Verify git status is clean
- [x] 1.2 Switch to main and pull latest
- [x] 1.3 Create branch fix/core-bugs-and-timer from main

## Task 2: Fix 1 — Plan today shows only user's selected categories
- [x] 2.1 Backend: add GET /api/categories/mine route already exists; verify getAvailableCategories used in plan flow only returns user-selected categories
- [x] 2.2 Backend: in plan_screen / plan_controller, fix initPlanForToday to filter availableCategories to only selectedCategoryIds (never fall back to all categories)
- [x] 2.3 Mobile: fix plan_controller.dart — when userCategories is empty, do NOT fall back to all available; keep empty list (plan screen should show 0 categories until user selects some)
- [x] 2.4 Mobile: fix edit_plan_screen/controller to also filter to user categories
- [x] 2.5 Add/update test: plan_screen_test.dart — verify 3-category selection shows only 3 items

## Task 3: Fix 2 — Summary screen layout and date clarity
- [x] 3.1 Mobile: remove _buildInsightCard call and the insightLine getter from SummaryState/SummaryController
- [x] 3.2 Mobile: update header subtitle to show "Today's Summary" with date clearly (e.g. "Today's Summary · Wednesday, 14 Oct")
- [x] 3.3 Mobile: fix layout spacing — reduce excess vertical padding, ensure content fits standard phone viewport without dead whitespace
- [x] 3.4 Update summary_screen_test.dart to no longer expect the insight card text

## Task 4: Fix 3 — Backend timer.service.ts query reduction
- [x] 4.1 Extract shared selectPlanItemWithCategory(tx, userId, planItemId?) helper used by getStatus, startTimer, pauseTimer
- [x] 4.2 In startTimer: combine the candidates select+start into at most 4 total queries inside the transaction (lock + join-select + CTE start + optional pause CTE)
- [x] 4.3 In pauseTimer: at most 3 queries (lock + join-select + CTE pause)
- [x] 4.4 Keep all existing timer-math.test.ts passing; add unit tests for any new pure helper functions

## Task 5: Fix 3 — Mobile optimistic UI (no blocking "Saving" banner)
- [x] 5.1 Remove any "Saving your timer" blocking UI from today_screen and active_timer_screen
- [x] 5.2 Confirm startTimer/pauseTimer already use optimistic updates (they do — verify no blocking await before state update)
- [x] 5.3 Add debounce guard: if isSyncing==true, ignore duplicate taps (already guarded — verify and document)
- [x] 5.4 On background sync failure: show brief non-blocking SnackBar with retry; confirm _recoverFailedAction already does this

## Task 6: Fix 4 — Backend reset endpoint
- [x] 6.1 Add calculateResetWipedSeconds pure helper in time-calculations.ts (running timer: now-startedAt + all closed entries; paused: sum closed entries only)
- [x] 6.2 Add TimerService.resetTimer(userId, planItemId) — single transaction: lock user, fetch item+entries, compute wiped, DELETE time_entries WHERE plan_item_id=?, UPDATE plan_items SET remaining=planned, started_at=NULL, UPDATE daily_plans SET waking_seconds=GREATEST(0, waking_seconds-wiped)
- [x] 6.3 Add POST /api/timer/:planItemId/reset route in timer.router.ts with auth + ownership check
- [x] 6.4 Add unit tests for calculateResetWipedSeconds (running, paused, zero-time no-op, clamp at 0)

## Task 7: Fix 4 — Mobile reset button
- [x] 7.1 Add resetTimer(planItemId) to TodayController with optimistic UI (set remainingSeconds=plannedSeconds, startedAt=null, clear activeItemId, deduct wiped from wakingSeconds instantly)
- [x] 7.2 Add resetTimer(planItemId) method to TimerRepository calling POST /api/timer/:planItemId/reset
- [x] 7.3 Add Reset button to active_timer_screen — disabled when no time used and not running; on tap show confirmation dialog with wiped time and category name
- [x] 7.4 On confirm: optimistic update then background sync; on failure: snackbar with retry

## Task 8: Verification and docs
- [x] 8.1 Run npx tsc --noEmit in backend/
- [x] 8.2 Run npm test in backend/
- [x] 8.3 Run npm run build in backend/
- [x] 8.4 Run flutter analyze in mobile/
- [x] 8.5 Run flutter test in mobile/
- [x] 8.6 Update docs/PROGRESS.md (at most 3 lines)
