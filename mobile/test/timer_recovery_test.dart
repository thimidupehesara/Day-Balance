import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:day_balance/core/notifications/notification_service.dart';
import 'package:day_balance/features/auth/domain/user_model.dart';
import 'package:day_balance/features/onboarding/data/onboarding_repository.dart';
import 'package:day_balance/features/planning/domain/plan_model.dart';
import 'package:day_balance/features/timer/data/timer_repository.dart';
import 'package:day_balance/features/timer/data/timer_store.dart';
import 'package:day_balance/features/timer/presentation/today_controller.dart';

const a = PlanItemModel(
  id: 'a',
  dailyPlanId: 'plan',
  categoryId: 'academic',
  categoryName: 'Academic',
  categoryDescription: '',
  categoryColor: '#ffffff',
  categoryIcon: 'school',
  plannedSeconds: 600,
  remainingSeconds: 600,
);
const b = PlanItemModel(
  id: 'b',
  dailyPlanId: 'plan',
  categoryId: 'career',
  categoryName: 'Career',
  categoryDescription: '',
  categoryColor: '#ffffff',
  categoryIcon: 'work',
  plannedSeconds: 600,
  remainingSeconds: 600,
);

class MemoryStore extends TimerStore {
  Map<String, dynamic>? snapshot;
  @override
  Future<Map<String, dynamic>?> read() async => snapshot;
  @override
  Future<void> write(Map<String, dynamic> snapshot) async {
    this.snapshot = snapshot;
  }
}

class FakeAlerts extends TimerAlerts {
  final scheduled = <String>[];
  int cancellations = 0;
  @override
  Future<void> requestPermission() async {}
  @override
  Future<void> cancel() async {
    cancellations++;
  }

  @override
  Future<String?> schedule(
    String categoryName,
    int remainingSeconds,
    String itemId,
  ) async {
    scheduled.add('$itemId:$remainingSeconds');
    return null;
  }
}

class Profile extends OnboardingRepository {
  Profile() : super(Dio());
  @override
  Future<UserModel> getProfile() async => const UserModel(
    id: 'user',
    email: 'timer@example.com',
    onboardingDone: true,
  );
}

class TimerApi extends TimerRepository {
  TimerApi() : super(Dio());
  DateTime now = DateTime(2026, 12, 3, 10);
  int gets = 0;
  int starts = 0;
  bool offline = false;
  PlanItemModel? active;
  List<PlanItemModel> items = [a, b];
  Completer<TimerActionResponse>? startResponse;
  Completer<TimerActionResponse>? pauseResponse;
  @override
  Future<TimerStatusResponse> getStatus([String? date]) async {
    gets++;
    if (offline) throw Exception('offline');
    return TimerStatusResponse(
      serverTime: now.toIso8601String(),
      planId: 'plan',
      planDate: '2026-12-03',
      items: items,
      activeItem: active,
      wakingSeconds: 1200,
    );
  }

  @override
  Future<TimerActionResponse> startTimer(String id, [String? clientActionAt]) {
    starts++;
    startResponse = Completer<TimerActionResponse>();
    return startResponse!.future;
  }

  @override
  Future<TimerActionResponse> pauseTimer(String id, {String? clientActionAt}) {
    pauseResponse = Completer<TimerActionResponse>();
    return pauseResponse!.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late TimerApi api;
  late MemoryStore store;
  late FakeAlerts alerts;
  late ProviderContainer container;
  late DateTime now;
  ProviderContainer createContainer() => ProviderContainer(
    overrides: [
      timerRepositoryProvider.overrideWithValue(api),
      timerStoreProvider.overrideWithValue(store),
      timerAlertsProvider.overrideWithValue(alerts),
      onboardingRepositoryProvider.overrideWithValue(Profile()),
      timerNowProvider.overrideWithValue(() => now),
    ],
  );
  setUp(() {
    api = TimerApi();
    store = MemoryStore();
    alerts = FakeAlerts();
    now = api.now;
    container = createContainer();
  });
  tearDown(() => container.dispose());
  test('start updates immediately (0ms), serialises API calls via queue, and responds to result', () async {
    final controller = container.read(todayControllerProvider.notifier);
    await controller.fetchStatus();
    final pending = controller.startTimer('a');
    expect(container.read(todayControllerProvider).activeItemId, 'a');
    // isSyncing stays false — normal syncing must not show a "Saving..." banner.
    expect(container.read(todayControllerProvider).isSyncing, isFalse);
    final queued = controller.startTimer('b');
    expect(container.read(todayControllerProvider).activeItemId, 'b');
    expect(api.starts, 1);
    expect(api.gets, 1);
    api.startResponse!.complete(
      TimerActionResponse(
        item: a.copyWith(startedAt: now),
        serverTime: now,
      ),
    );
    await pending;
    await Future<void>.delayed(Duration.zero);
    expect(api.starts, 2);
    api.startResponse!.complete(
      TimerActionResponse(
        item: b.copyWith(startedAt: now),
        serverTime: now,
        autoPausedItem: a.copyWith(remainingSeconds: 600, clearStartedAt: true),
      ),
    );
    await queued;
    expect(container.read(todayControllerProvider).isSyncing, isFalse);
    expect(container.read(todayControllerProvider).activeItemId, 'b');
    expect(store.snapshot!['activeItemId'], 'b');
    expect(alerts.scheduled, contains('b:600'));
  });
  test(
    'navigation cannot fetch over a pending tap or shift its clock on reply',
    () async {
      final controller = container.read(todayControllerProvider.notifier);
      await controller.fetchStatus();
      final pending = controller.startTimer('a');
      final startedAt = container.read(todayControllerProvider).activeStartedAt;
      now = now.add(const Duration(seconds: 2));
      await controller.fetchStatus();
      expect(api.gets, 1);
      expect(container.read(todayControllerProvider).activeItemId, 'a');
      api.startResponse!.complete(
        TimerActionResponse(
          item: a.copyWith(startedAt: startedAt),
          serverTime: now,
        ),
      );
      await pending;
      final state = container.read(todayControllerProvider).copyWith(now: now);
      expect(state.activeStartedAt, startedAt);
      expect(state.getRemainingSecondsForItem(state.items.first), 598);
      expect(state.syncVersion, 1);
    },
  );
  test(
    'pause freezes immediately and preserves the server remaining balance',
    () async {
      api.active = a.copyWith(
        startedAt: now.subtract(const Duration(seconds: 30)),
      );
      api.items = [api.active!, b];
      final controller = container.read(todayControllerProvider.notifier);
      await controller.fetchStatus();
      final pending = controller.pauseTimer();
      final optimistic = container.read(todayControllerProvider);
      expect(optimistic.activeItemId, isNull);
      expect(optimistic.items.first.remainingSeconds, 570);
      expect(optimistic.items.first.startedAt, isNull);
      api.pauseResponse!.complete(
        TimerActionResponse(
          item: a.copyWith(remainingSeconds: 569, clearStartedAt: true),
          serverTime: now,
        ),
      );
      await pending;
      now = now.add(const Duration(minutes: 5));
      final restored = container
          .read(todayControllerProvider)
          .copyWith(now: now);
      expect(restored.getRemainingSecondsForItem(restored.items.first), 569);
      expect(alerts.cancellations, greaterThan(0));
    },
  );
  test('failed start reconciles with server rather than leaving a phantom running timer', () async {
    final controller = container.read(todayControllerProvider.notifier);
    await controller.fetchStatus();
    final pending = controller.startTimer('a');
    api.startResponse!.completeError(Exception('connection lost'));
    await pending;
    final state = container.read(todayControllerProvider);
    expect(state.activeItemId, isNull);
    expect(state.isSyncing, isFalse);
    expect(state.errorMessage, isNotNull);
    expect(api.gets, 2);
  });
  test('killed-app recovery subtracts background elapsed time and blocks offline mutations', () async {
    api.active = a.copyWith(startedAt: now);
    api.items = [api.active!, b];
    await container.read(todayControllerProvider.notifier).fetchStatus();
    container.dispose();
    now = now.add(const Duration(minutes: 2));
    api.offline = true;
    container = createContainer();
    final controller = container.read(todayControllerProvider.notifier);
    await controller.fetchStatus();
    final state = container.read(todayControllerProvider);
    expect(state.getRemainingSecondsForItem(state.items.first), 480);
    expect(state.needsReconcile, isTrue);
    await controller.startTimer('b');
    expect(api.starts, 0);
  });
  test(
    'switch saves auto-paused item and one active item without a full reload',
    () async {
      api.active = a.copyWith(
        startedAt: now.subtract(const Duration(seconds: 45)),
      );
      api.items = [api.active!, b];
      final controller = container.read(todayControllerProvider.notifier);
      await controller.fetchStatus();
      final pending = controller.startTimer('b');
      expect(
        container.read(todayControllerProvider).items.first.remainingSeconds,
        555,
      );
      api.startResponse!.complete(
        TimerActionResponse(
          item: b.copyWith(startedAt: now),
          serverTime: now,
          autoPausedItem: a.copyWith(
            remainingSeconds: 554,
            clearStartedAt: true,
          ),
        ),
      );
      await pending;
      final state = container.read(todayControllerProvider);
      expect(state.activeItemId, 'b');
      expect(state.items.first.remainingSeconds, 554);
      expect(state.items.where((i) => i.startedAt != null).length, 1);
      expect(api.gets, 1);
    },
  );
}
