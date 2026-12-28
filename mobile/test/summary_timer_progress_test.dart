import 'dart:async';

import 'package:day_balance/features/summary/data/summary_repository.dart';
import 'package:day_balance/features/summary/domain/summary_model.dart';
import 'package:day_balance/features/summary/presentation/summary_controller.dart';
import 'package:day_balance/features/summary/presentation/summary_screen.dart';
import 'package:day_balance/features/timer/presentation/today_controller.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'timer_recovery_test.dart' show a, b;

class ProgressTimer extends TodayController {
  final DateTime time;
  ProgressTimer(this.time);

  @override
  TodayTimerState build() => TodayTimerState(
    now: time.add(const Duration(seconds: 45)),
    planId: 'plan',
    items: [
      a.copyWith(startedAt: time),
      b,
    ],
    activeItemId: 'a',
    activeStartedAt: time,
    activeRemainingSeconds: 600,
  );

  void synced() => state = state.copyWith(syncVersion: state.syncVersion + 1);
}

class SummaryApi extends SummaryRepository {
  final requests = <Completer<PlanSummaryModel>>[];
  SummaryApi() : super(Dio());

  @override
  Future<PlanSummaryModel> getSummary(String dateStr) {
    final request = Completer<PlanSummaryModel>();
    requests.add(request);
    return request.future;
  }
}

PlanSummaryModel fixture(DateTime time) => PlanSummaryModel(
  planId: 'plan',
  planDate: '2026-12-03',
  wakingSeconds: 1200,
  totalPlannedSeconds: 1200,
  totalActualSeconds: 0,
  serverTime: time,
  categories: const [
    CategorySummaryModel(
      categoryId: 'academic',
      categoryName: 'Academic',
      categoryColorHex: '#ffffff',
      plannedSeconds: 600,
      actualSeconds: 0,
      remainingSeconds: 600,
      overtimeSeconds: 0,
      isRunning: false,
    ),
    CategorySummaryModel(
      categoryId: 'career',
      categoryName: 'Career',
      categoryColorHex: '#ffffff',
      plannedSeconds: 600,
      actualSeconds: 0,
      remainingSeconds: 600,
      overtimeSeconds: 0,
      isRunning: false,
    ),
  ],
);

void main() {
  final time = DateTime(2026, 12, 3, 10);

  test('live progress updates category and total without double counting', () {
    final timer = TodayTimerState(
      now: time.add(const Duration(seconds: 45)),
      planId: 'plan',
      items: [
        a.copyWith(startedAt: time),
        b.copyWith(remainingSeconds: 570),
      ],
      activeItemId: 'a',
      activeStartedAt: time,
      activeRemainingSeconds: 600,
    );
    final summary = withLocalTimerProgress(fixture(time), timer);
    expect(summary.categories.map((c) => c.actualSeconds), [45, 30]);
    expect(summary.totalActualSeconds, 75);
    expect(withLocalTimerProgress(summary, timer).totalActualSeconds, 75);
    expect(SummaryState.formatDuration(45), '45s');
    expect(SummaryState.formatDuration(0), '0h 00m');
    expect(SummaryState.formatDuration(75), '0h 01m');
  });

  test(
    'sync refreshes summary and older responses cannot overwrite it',
    () async {
      final api = SummaryApi();
      final container = ProviderContainer(
        overrides: [
          todayControllerProvider.overrideWith(() => ProgressTimer(time)),
          summaryRepositoryProvider.overrideWithValue(api),
        ],
      );
      addTearDown(container.dispose);
      final controller = container.read(summaryControllerProvider.notifier);
      final first = controller.fetchSummary(time);
      (container.read(todayControllerProvider.notifier) as ProgressTimer)
          .synced();
      expect(api.requests, hasLength(2));
      final newer = fixture(time);
      api.requests[1].complete(newer);
      await Future<void>.delayed(Duration.zero);
      api.requests[0].complete(fixture(time));
      await first;
      expect(container.read(summaryControllerProvider).summary, same(newer));
      expect(container.read(summaryControllerProvider).isLoading, isFalse);
    },
  );

  testWidgets('opening History refreshes and shows short live time', (
    tester,
  ) async {
    final api = SummaryApi();
    final container = ProviderContainer(
      overrides: [
        todayControllerProvider.overrideWith(() => ProgressTimer(time)),
        summaryRepositoryProvider.overrideWithValue(api),
      ],
    );
    addTearDown(container.dispose);
    Widget screen() => UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: SummaryScreen()),
    );
    await tester.pumpWidget(screen());
    await tester.pump();
    expect(api.requests, hasLength(1));
    api.requests.first.complete(fixture(time));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(screen());
    await tester.pump();
    expect(api.requests, hasLength(2));
    api.requests.last.complete(fixture(time));
    await tester.pumpAndSettle();
    expect(find.text('Academic'), findsOneWidget);
    expect(find.text('45s'), findsOneWidget);
    expect(find.text('45s / 0h 10m'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
