import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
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
  @override
  SummaryState build() {
    return SummaryState(date: DateTime.now());
  }

  Future<void> fetchSummary([DateTime? date]) async {
    final targetDate = date ?? state.date;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      date: targetDate,
    );

    try {
      final summaryRepo = ref.read(summaryRepositoryProvider);
      final dateStr = DateFormat('yyyy-MM-dd').format(targetDate);
      final summary = await summaryRepo.getSummary(dateStr);

      state = state.copyWith(
        summary: summary,
        isLoading: false,
      );
    } catch (e) {
      final msg = e.toString().replaceFirst('Exception: ', '');
      state = state.copyWith(
        isLoading: false,
        errorMessage: msg,
      );
    }
  }
}

final summaryControllerProvider =
    NotifierProvider<SummaryController, SummaryState>(
  SummaryController.new,
);
