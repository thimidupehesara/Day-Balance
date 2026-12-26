import { eq, and, isNotNull, asc, or, sql } from 'drizzle-orm';
import { db } from '../../db/connection';
import { planItems, dailyPlans, categories } from '../../db/schema';
import { PlanItemWithCategory } from '../plans/plans.service';
import { calculateTimerPauseRemaining } from '../../utils/time-calculations';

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
const fail = (message: string, statusCode: number): never => { throw Object.assign(new Error(message), { statusCode }); };

export class TimerService {
  private static async pauseItem(tx: Transaction, userId: string, item: PlanItemWithCategory, now: Date) {
    const calculation = calculateTimerPauseRemaining(item.remainingSeconds, item.startedAt!, now);
    // Both writes share a timestamp and a transaction. No extra read-back query.
    await tx.execute(sql`
      WITH paused AS (
        UPDATE plan_items SET remaining_seconds = ${calculation.newRemainingSeconds}, started_at = NULL
        WHERE id = ${item.id}::uuid AND user_id = ${userId}::uuid RETURNING id
      )
      UPDATE time_entries SET ended_at = ${now.toISOString()}::timestamptz
      WHERE plan_item_id IN (SELECT id FROM paused) AND user_id = ${userId}::uuid AND ended_at IS NULL
    `);
    return { item: { ...item, remainingSeconds: calculation.newRemainingSeconds, startedAt: null }, calculation };
  }

  static async startTimer(userId: string, planItemId: string): Promise<StartTimerResult> {
    return db.transaction(async tx => {
      // All starts, pauses and switches for one user take the same lock.
      await tx.execute(sql`SELECT id FROM users WHERE id = ${userId}::uuid FOR UPDATE`);
      const candidates = await tx.select({ ...itemFields, planDate: dailyPlans.planDate })
        .from(planItems).innerJoin(categories, eq(planItems.categoryId, categories.id))
        .innerJoin(dailyPlans, eq(planItems.dailyPlanId, dailyPlans.id))
        .where(and(eq(planItems.userId, userId), or(eq(planItems.id, planItemId), isNotNull(planItems.startedAt))));
      const target = candidates.find(item => item.id === planItemId);
      if (!target) return fail('Plan item not found', 404);
      const { planDate, ...targetItem } = target;
      // Retrying an already-running session, including overnight, must be idempotent.
      if (targetItem.startedAt) return { activeItem: targetItem, autoPausedItem: null,
        serverTime: new Date().toISOString(), isAlreadyRunning: true };
      const now = new Date();
      if (planDate < now.toISOString().split('T')[0]) return fail("Cannot start timer for a past date's plan", 400);
      const running = candidates.find(item => item.startedAt != null);
      let autoPausedItem: PlanItemWithCategory | null = null;
      if (running) {
        const { planDate: _date, ...runningItem } = running;
        autoPausedItem = (await this.pauseItem(tx, userId, runningItem, now)).item;
      }
      await tx.execute(sql`
        WITH started AS (
          UPDATE plan_items SET started_at = ${now.toISOString()}::timestamptz
          WHERE id = ${planItemId}::uuid AND user_id = ${userId}::uuid RETURNING id
        )
        INSERT INTO time_entries (plan_item_id, user_id, started_at, ended_at)
        SELECT id, ${userId}::uuid, ${now.toISOString()}::timestamptz, NULL FROM started
      `);
      return { activeItem: { ...targetItem, startedAt: now }, autoPausedItem,
        serverTime: new Date().toISOString(), isAlreadyRunning: false };
    });
  }

  static async pauseTimer(userId: string, planItemId?: string): Promise<PauseTimerResult> {
    return db.transaction(async tx => {
      await tx.execute(sql`SELECT id FROM users WHERE id = ${userId}::uuid FOR UPDATE`);
      const [item] = await tx.select(itemFields).from(planItems)
        .innerJoin(categories, eq(planItems.categoryId, categories.id))
        .where(and(eq(planItems.userId, userId), planItemId ? eq(planItems.id, planItemId) : isNotNull(planItems.startedAt))).limit(1);
      if (!item) return fail(planItemId ? 'Plan item not found' : 'No active timer is currently running', planItemId ? 404 : 400);
      if (!item.startedAt) return fail('Plan item is not currently running', 400);
      const result = await this.pauseItem(tx, userId, item, new Date());
      return { pausedItem: result.item, elapsedSeconds: result.calculation.elapsedSeconds,
        isOvertime: result.calculation.isOvertime, overtimeSeconds: result.calculation.overtimeSeconds,
        serverTime: new Date().toISOString() };
    });
  }

  static async resumeTimer(userId: string, planItemId: string): Promise<StartTimerResult> {
    return this.startTimer(userId, planItemId);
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
}