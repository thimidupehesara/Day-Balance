import { eq, and, isNotNull, asc, or, sql } from 'drizzle-orm';
import { db } from '../../db/connection';
import { planItems, dailyPlans, categories, timeEntries } from '../../db/schema';
import { PlanItemWithCategory } from '../plans/plans.service';
import { calculateTimerPauseRemaining, calculateResetWipedSeconds, resolveEffectiveActionTime } from '../../utils/time-calculations';

type Transaction = Parameters<Parameters<typeof db.transaction>[0]>[0];
const itemFields = {
  id: planItems.id, dailyPlanId: planItems.dailyPlanId, categoryId: planItems.categoryId,
  categoryName: categories.name, categoryDescription: categories.description,
  categoryColor: categories.color, categoryIcon: categories.icon,
  plannedSeconds: planItems.plannedSeconds, remainingSeconds: planItems.remainingSeconds,
  startedAt: planItems.startedAt,
};
export interface TimerStatus {
  serverTime: string; planId: string | null; planDate: string | null;
  wakingSeconds: number; activeItem: PlanItemWithCategory | null; items: PlanItemWithCategory[];
}
export interface StartTimerResult {
  activeItem: PlanItemWithCategory; autoPausedItem: PlanItemWithCategory | null;
  serverTime: string; isAlreadyRunning: boolean;
}
export interface PauseTimerResult {
  pausedItem: PlanItemWithCategory; elapsedSeconds: number; isOvertime: boolean;
  overtimeSeconds: number; serverTime: string;
}
export interface ResetTimerResult {
  planItem: PlanItemWithCategory;
  wipedSeconds: number;
  newWakingSeconds: number;
  serverTime: string;
  isNoOp: boolean;
}
const fail = (message: string, statusCode: number): never => { throw Object.assign(new Error(message), { statusCode }); };

export class TimerService {
  /**
   * Centralised item fetch with plan join. opts.planItemId and opts.includeRunning
   * can both be set — in that case an OR is used so both the target and any
   * concurrently-running item are returned in a single query (used by startTimer).
   * When only one option is set, a plain AND condition is applied.
   */
  private static async fetchItems(
    conn: typeof db | Transaction,
    userId: string,
    opts: { planItemId?: string; includeRunning?: boolean; requireRunning?: boolean } = {},
  ): Promise<(PlanItemWithCategory & { planDate: string })[]> {
    const baseCondition = eq(planItems.userId, userId);

    let filterCondition;
    if (opts.planItemId && opts.includeRunning) {
      // Fetch both the target item and any currently-running item in one round-trip.
      filterCondition = or(eq(planItems.id, opts.planItemId), isNotNull(planItems.startedAt));
    } else if (opts.planItemId) {
      filterCondition = eq(planItems.id, opts.planItemId);
    } else if (opts.requireRunning || opts.includeRunning) {
      filterCondition = isNotNull(planItems.startedAt);
    }

    const whereClause = filterCondition
      ? and(baseCondition, filterCondition)
      : baseCondition;

    return (conn as typeof db)
      .select({ ...itemFields, planDate: dailyPlans.planDate })
      .from(planItems)
      .innerJoin(categories, eq(planItems.categoryId, categories.id))
      .innerJoin(dailyPlans, eq(planItems.dailyPlanId, dailyPlans.id))
      .where(whereClause);
  }

  private static async pauseItem(tx: Transaction, userId: string, item: PlanItemWithCategory, actionNow: Date) {
    const calculation = calculateTimerPauseRemaining(item.remainingSeconds, item.startedAt!, actionNow);
    // Both writes share a timestamp and a transaction. No extra read-back query.
    await tx.execute(sql`
      WITH paused AS (
        UPDATE plan_items SET remaining_seconds = ${calculation.newRemainingSeconds}, started_at = NULL
        WHERE id = ${item.id}::uuid AND user_id = ${userId}::uuid RETURNING id
      )
      UPDATE time_entries SET ended_at = ${actionNow.toISOString()}::timestamptz
      WHERE plan_item_id IN (SELECT id FROM paused) AND user_id = ${userId}::uuid AND ended_at IS NULL
    `);
    return { item: { ...item, remainingSeconds: calculation.newRemainingSeconds, startedAt: null }, calculation };
  }

  static async startTimer(userId: string, planItemId: string, clientActionAt?: string): Promise<StartTimerResult> {
    return db.transaction(async tx => {
      // All starts, pauses and switches for one user take the same lock.
      await tx.execute(sql`SELECT id FROM users WHERE id = ${userId}::uuid FOR UPDATE`);
      const candidates = await this.fetchItems(tx, userId, { planItemId, includeRunning: true });
      const target = candidates.find(item => item.id === planItemId);
      if (!target) return fail('Plan item not found', 404);
      const { planDate, ...targetItem } = target;
      // Retrying an already-running session, including overnight, must be idempotent.
      if (targetItem.startedAt) return { activeItem: targetItem, autoPausedItem: null,
        serverTime: new Date().toISOString(), isAlreadyRunning: true };
      const serverNow = new Date();
      if (planDate < serverNow.toISOString().split('T')[0]) return fail("Cannot start timer for a past date's plan", 400);
      // Use client tap time (<=15 s ago) so the DB stores the tap moment, not the server-processing moment.
      const actionNow = resolveEffectiveActionTime(serverNow, clientActionAt);
      const running = candidates.find(item => item.startedAt != null);
      let autoPausedItem: PlanItemWithCategory | null = null;
      if (running) {
        const { planDate: _date, ...runningItem } = running;
        autoPausedItem = (await this.pauseItem(tx, userId, runningItem, actionNow)).item;
      }
      await tx.execute(sql`
        WITH started AS (
          UPDATE plan_items SET started_at = ${actionNow.toISOString()}::timestamptz
          WHERE id = ${planItemId}::uuid AND user_id = ${userId}::uuid RETURNING id
        )
        INSERT INTO time_entries (plan_item_id, user_id, started_at, ended_at)
        SELECT id, ${userId}::uuid, ${actionNow.toISOString()}::timestamptz, NULL FROM started
      `);
      return { activeItem: { ...targetItem, startedAt: actionNow }, autoPausedItem,
        serverTime: serverNow.toISOString(), isAlreadyRunning: false };
    });
  }

  static async pauseTimer(userId: string, planItemId?: string, clientActionAt?: string): Promise<PauseTimerResult> {
    return db.transaction(async tx => {
      await tx.execute(sql`SELECT id FROM users WHERE id = ${userId}::uuid FOR UPDATE`);
      const rows = await this.fetchItems(tx, userId,
        planItemId ? { planItemId } : { requireRunning: true },
      );
      const item = rows[0];
      if (!item) return fail(planItemId ? 'Plan item not found' : 'No active timer is currently running', planItemId ? 404 : 400);
      const { planDate: _date, ...itemWithoutDate } = item;
      if (!itemWithoutDate.startedAt) return fail('Plan item is not currently running', 400);
      const serverNow = new Date();
      const actionNow = resolveEffectiveActionTime(serverNow, clientActionAt);
      const result = await this.pauseItem(tx, userId, itemWithoutDate, actionNow);
      return { pausedItem: result.item, elapsedSeconds: result.calculation.elapsedSeconds,
        isOvertime: result.calculation.isOvertime, overtimeSeconds: result.calculation.overtimeSeconds,
        serverTime: serverNow.toISOString() };
    });
  }

  static async resumeTimer(userId: string, planItemId: string, clientActionAt?: string): Promise<StartTimerResult> {
    return this.startTimer(userId, planItemId, clientActionAt);
  }

  static async getStatus(userId: string, dateStr: string): Promise<TimerStatus> {
    const [plan] = await db.select().from(dailyPlans)
      .where(and(eq(dailyPlans.userId, userId), eq(dailyPlans.planDate, dateStr))).limit(1);
    // Include an overnight running session even when today's plan does not exist yet.
    const items = await db.select(itemFields).from(planItems)
      .innerJoin(categories, eq(planItems.categoryId, categories.id))
      .where(and(eq(planItems.userId, userId), plan
        ? or(eq(planItems.dailyPlanId, plan.id), isNotNull(planItems.startedAt))
        : isNotNull(planItems.startedAt))).orderBy(asc(categories.sortOrder));
    return { planId: plan?.id ?? null, planDate: dateStr, wakingSeconds: plan?.wakingSeconds ?? 0,
      items, activeItem: items.find(item => item.startedAt != null) ?? null,
      serverTime: new Date().toISOString() };
  }

  static async resetTimer(userId: string, planItemId: string): Promise<ResetTimerResult> {
    return db.transaction(async tx => {
      await tx.execute(sql`SELECT id FROM users WHERE id = ${userId}::uuid FOR UPDATE`);

      const rows = await this.fetchItems(tx, userId, { planItemId });
      if (!rows.length) return fail('Plan item not found', 404);
      const { planDate: _planDate, ...item } = rows[0];

      // Fetch all time_entries for this plan item
      const entries = await (tx as unknown as typeof db)
        .select({ startedAt: timeEntries.startedAt, endedAt: timeEntries.endedAt })
        .from(timeEntries)
        .where(and(eq(timeEntries.planItemId, planItemId), eq(timeEntries.userId, userId)));

      const now = new Date();
      const { wipedSeconds, isNoOp } = calculateResetWipedSeconds({
        startedAt: item.startedAt ?? null,
        remainingSeconds: item.remainingSeconds,
        plannedSeconds: item.plannedSeconds,
        timeEntries: entries,
        now,
      });

      if (isNoOp) {
        // Fetch current waking_seconds for the plan
        const [plan] = await (tx as unknown as typeof db)
          .select({ wakingSeconds: dailyPlans.wakingSeconds })
          .from(dailyPlans)
          .where(and(eq(dailyPlans.id, item.dailyPlanId), eq(dailyPlans.userId, userId)))
          .limit(1);
        return {
          planItem: item,
          wipedSeconds: 0,
          newWakingSeconds: plan?.wakingSeconds ?? 0,
          serverTime: new Date().toISOString(),
          isNoOp: true,
        };
      }

      // Delete all time entries for this plan item
      await tx.execute(sql`
        DELETE FROM time_entries WHERE plan_item_id = ${planItemId}::uuid AND user_id = ${userId}::uuid
      `);

      // Reset plan item: remaining = planned, started_at = NULL
      await tx.execute(sql`
        UPDATE plan_items SET remaining_seconds = planned_seconds, started_at = NULL
        WHERE id = ${planItemId}::uuid AND user_id = ${userId}::uuid
      `);

      // Deduct wipedSeconds from daily_plans.waking_seconds (floor at 0)
      const [updatedPlan] = await (tx as unknown as typeof db)
        .select({ wakingSeconds: dailyPlans.wakingSeconds })
        .from(dailyPlans)
        .where(and(eq(dailyPlans.id, item.dailyPlanId), eq(dailyPlans.userId, userId)))
        .limit(1);

      const newWakingSeconds = Math.max(0, (updatedPlan?.wakingSeconds ?? 0) - wipedSeconds);
      await tx.execute(sql`
        UPDATE daily_plans SET waking_seconds = GREATEST(0, waking_seconds - ${wipedSeconds})
        WHERE id = ${item.dailyPlanId}::uuid AND user_id = ${userId}::uuid
      `);

      const resetItem: PlanItemWithCategory = {
        ...item,
        remainingSeconds: item.plannedSeconds,
        startedAt: null,
      };

      return {
        planItem: resetItem,
        wipedSeconds,
        newWakingSeconds,
        serverTime: new Date().toISOString(),
        isNoOp: false,
      };
    });
  }
}