import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../timer/presentation/today_controller.dart';
import '../data/summary_repository.dart';
import '../domain/summary_model.dart';

class SummaryState {
  final PlanSummaryModel? summary;
  final bool isLoading;
  final String? errorMessage;
  final DateTime date;

  const SummaryState({
    this.summary,
    this.isLoading = false,
    this.errorMessage,
    required this.date,
  });

  bool get hasPlan => summary != null && summary!.hasPlan;

  bool get hasAnyTrackedTime =>
      summary != null && summary!.totalActualSeconds > 0;

  static String formatDuration(int totalSec) {
    final sTotal = totalSec < 0 ? 0 : totalSec;
    if (sTotal > 0 && sTotal < 60) return '${sTotal}s';
    final h = sTotal ~/ 3600;
    final m = (sTotal % 3600) ~/ 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  static String formatShort(int totalSec) {
    final sTotal = totalSec < 0 ? 0 : totalSec;
    final h = sTotal ~/ 3600;
    final m = (sTotal % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  SummaryState copyWith({
    PlanSummaryModel? summary,
    bool? isLoading,
    String? errorMessage,
    DateTime? date,
    bool clearError = false,
  }) {
    return SummaryState(
      summary: summary ?? this.summary,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      date: date ?? this.date,
    );
  }
}

class SummaryController extends Notifier<SummaryState> {
  int _request = 0;

  @override
  SummaryState build() {
    ref.listen(todayControllerProvider.select((s) => s.syncVersion), (_, _) {
      fetchSummary(DateTime.now());
    });
    return SummaryState(date: DateTime.now());
  }

  Future<void> fetchSummary([DateTime? date]) async {
    final request = ++_request;
    final targetDate = date ?? state.date;
    state = state.copyWith(isLoading: true, clearError: true, date: targetDate);

    try {
      final summaryRepo = ref.read(summaryRepositoryProvider);
      final dateStr = DateFormat('yyyy-MM-dd').format(targetDate);
      final summary = await summaryRepo.getSummary(dateStr);
      if (!ref.mounted || request != _request) return;

      state = state.copyWith(summary: summary, isLoading: false);
    } catch (e) {
      if (!ref.mounted || request != _request) return;
      final msg = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(isLoading: false, errorMessage: msg);
    }
  }
}

/// Use the same remaining balances as Today, including unsynced actions.
PlanSummaryModel withLocalTimerProgress(
  PlanSummaryModel summary,
  TodayTimerState timer,
) {
  if (summary.planId == null || summary.planId != timer.planId) return summary;
  final items = {
    for (final item in timer.currentPlanItems) item.categoryId: item,
  };
  var difference = 0;
  final categories = summary.categories.map((category) {
    final item = items[category.categoryId];
    if (item == null) return category;
    final remaining = timer.getRemainingSecondsForItem(item);
    final actual = (item.plannedSeconds - remaining).clamp(0, 1 << 62).toInt();
    difference += actual - category.actualSeconds;
    return CategorySummaryModel(
      categoryId: category.categoryId,
      categoryName: category.categoryName,
      categoryDescription: category.categoryDescription,
      categoryColorHex: category.categoryColorHex,
      categoryIcon: category.categoryIcon,
      plannedSeconds: category.plannedSeconds,
      actualSeconds: actual,
      remainingSeconds: remaining,
      overtimeSeconds: remaining < 0 ? -remaining : 0,
      isRunning: timer.activeItemId == item.id,
      startedAt: timer.activeItemId == item.id ? timer.activeStartedAt : null,
    );
  }).toList();
  return PlanSummaryModel(
    planId: summary.planId,
    planDate: summary.planDate,
    wakingSeconds: summary.wakingSeconds,
    totalPlannedSeconds: summary.totalPlannedSeconds,
    totalActualSeconds: summary.totalActualSeconds + difference,
    categories: categories,
    serverTime: summary.serverTime,
  );
}

final summaryControllerProvider =
    NotifierProvider<SummaryController, SummaryState>(SummaryController.new);
