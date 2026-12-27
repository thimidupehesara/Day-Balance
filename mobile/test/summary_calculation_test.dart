import 'package:flutter_test/flutter_test.dart';
import 'package:day_balance/features/summary/domain/summary_model.dart';

void main() {
  group('Summary Calculation & Insight Unit Tests', () {
    test('Calculates totals and breathing room correctly', () {
      final summary = PlanSummaryModel(
        planId: 'plan-1',
        planDate: '2026-10-22',
        wakingSeconds: 16 * 3600, // 57600s = 16h
        totalPlannedSeconds: 14 * 3600 + 1800, // 52200s = 14h 30m
        totalActualSeconds: 14 * 3600, // 50400s = 14h 00m
        serverTime: DateTime.now(),
        categories: const [
          CategorySummaryModel(
            categoryId: 'academic',
            categoryName: 'Academic',
            categoryColorHex: '#4A6B82',
            plannedSeconds: 4 * 3600,
            actualSeconds: 4 * 3600 + 900,
            remainingSeconds: -900,
            overtimeSeconds: 900,
            isRunning: false,
          ),
        ],
      );

      // Breathing room = 16h - 14h 30m = 1h 30m (5400s)
      expect(summary.breathingRoomSeconds, 5400);
      expect(summary.isOverBudget, isFalse);
      expect(summary.overBudgetSeconds, 0);
    });

    test('Detects over-budget days correctly', () {
      final summary = PlanSummaryModel(
        planId: 'plan-1',
        planDate: '2026-10-22',
        wakingSeconds: 16 * 3600,
        totalPlannedSeconds: 10 * 3600,
        totalActualSeconds: 11 * 3600, // 1h over planned
        serverTime: DateTime.now(),
        categories: const [],
      );

      expect(summary.isOverBudget, isTrue);
      expect(summary.overBudgetSeconds, 3600);
    });

    // insightLine tests removed — insight card was removed from Summary screen
    // in fix/core-bugs-and-timer; the getter no longer exists on SummaryState.
  });
}
