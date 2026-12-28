import 'dart:async';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/notifications/notification_service.dart';
import '../../auth/domain/user_model.dart';
import '../../onboarding/data/onboarding_repository.dart';
import '../../planning/domain/plan_model.dart';
import '../data/timer_repository.dart';
import '../data/timer_store.dart';

class TodayTimerState {
  final UserModel? user;
  final String? planId;
  final List<PlanItemModel> items;
  final int wakingSeconds;
  final String? activeItemId;
  final DateTime? activeStartedAt;
  final int activeRemainingSeconds;
  final Duration serverOffset;
  final DateTime now;
  final bool isLoading;
  final bool isOffline;
  final String? errorMessage;
  final Set<String> notifiedOvertimeCategories;
  final bool isSyncing;
  final bool needsReconcile;
  final String? notificationMessage;
  final String? planDate;
  final int syncVersion;

  const TodayTimerState({
    this.user,
    this.planId,
    this.items = const [],
    this.wakingSeconds = 16 * 3600,
    this.activeItemId,
    this.activeStartedAt,
    this.activeRemainingSeconds = 0,
    this.serverOffset = Duration.zero,
    required this.now,
    this.isLoading = false,
    this.isOffline = false,
    this.errorMessage,
    this.notifiedOvertimeCategories = const {},
    this.isSyncing = false,
    this.needsReconcile = false,
    this.notificationMessage,
    this.planDate,
    this.syncVersion = 0,
  });

  bool get hasPlanForToday => planId != null && items.isNotEmpty;

  Iterable<PlanItemModel> get currentPlanItems =>
      items.where((item) => item.dailyPlanId == planId);

  DateTime get effectiveNow => now.add(serverOffset);

  /// Computes the exact real-time remaining seconds for any item,
  /// corrected for server clock offset.
  int getRemainingSecondsForItem(PlanItemModel item) {
    if (item.id == activeItemId && activeStartedAt != null) {
      final elapsed = max(
        0,
        effectiveNow.difference(activeStartedAt!).inSeconds,
      );
      return activeRemainingSeconds - elapsed;
    }
    return item.remainingSeconds;
  }

  bool isItemRunning(PlanItemModel item) => item.id == activeItemId;

  bool isItemOvertime(PlanItemModel item) {
    return getRemainingSecondsForItem(item) < 0;
  }

  int getOvertimeSecondsForItem(PlanItemModel item) {
    final rem = getRemainingSecondsForItem(item);
    return rem < 0 ? -rem : 0;
  }

  /// Total remaining seconds across all categories plus unallocated breathing room
  int get totalHoursLeftSeconds {
    if (items.isEmpty) return wakingSeconds;
    final totalRemainingFromCategories = currentPlanItems.fold(0, (sum, item) {
      final rem = getRemainingSecondsForItem(item);
      return sum + (rem > 0 ? rem : 0);
    });
    final totalPlanned = totalPlannedSeconds;
    final unallocatedBreathingRoom = max(0, wakingSeconds - totalPlanned);
    return totalRemainingFromCategories + unallocatedBreathingRoom;
  }

  /// Total planned seconds across all categories for today
  int get totalPlannedSeconds {
    return currentPlanItems.fold(0, (sum, item) => sum + item.plannedSeconds);
  }

  /// Format running active timer (e.g. "2:45:00")
  static String formatCountdown(int seconds) {
    final sTotal = seconds < 0 ? -seconds : seconds;
    final h = sTotal ~/ 3600;
    final m = (sTotal % 3600) ~/ 60;
    final s = sTotal % 60;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  /// Format overtime string matching Figma: "+0:12:30 over"
  static String formatOvertime(int overtimeSeconds) {
    final h = overtimeSeconds ~/ 3600;
    final m = (overtimeSeconds % 3600) ~/ 60;
    final s = overtimeSeconds % 60;
    return '+$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')} over';
  }

  /// Standard duration format matching Figma: "14h 30m", "2h 00m", "0h 30m"
  static String formatDuration(int totalSec) {
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    return '${h}h ${m.toString().padLeft(2, '0')}m';
  }

  /// Short duration format: "4h", "2h", "1h 30m", "30m"
  static String formatShort(int totalSec) {
    final h = totalSec ~/ 3600;
    final m = (totalSec % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  /// Overtime used string: e.g. "4h 12m" for "Planned 4h · 4h 12m used"
  static String formatUsed(int plannedSec, int overtimeSec) {
    final totalUsed = plannedSec + overtimeSec;
    final h = totalUsed ~/ 3600;
    final m = (totalUsed % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  /// Greeting with user's name: "Hello, `<name>`"; fallback "Hello!"
  String get greeting {
    final name = user?.displayName?.trim();
    if (name != null && name.isNotEmpty) {
      return 'Hello, $name';
    }
    return 'Hello!';
  }

  TodayTimerState copyWith({
    UserModel? user,
    String? planId,
    bool clearPlanId = false,
    List<PlanItemModel>? items,
    int? wakingSeconds,
    String? activeItemId,
    bool clearActiveItem = false,
    DateTime? activeStartedAt,
    int? activeRemainingSeconds,
    Duration? serverOffset,
    DateTime? now,
    bool? isLoading,
    bool? isOffline,
    String? errorMessage,
    bool clearError = false,
    Set<String>? notifiedOvertimeCategories,
    bool? isSyncing,
    bool? needsReconcile,
    String? notificationMessage,
    bool clearNotificationMessage = false,
    String? planDate,
    int? syncVersion,
  }) {
    return TodayTimerState(
      user: user ?? this.user,
      planId: clearPlanId ? null : (planId ?? this.planId),
      items: items ?? this.items,
      wakingSeconds: wakingSeconds ?? this.wakingSeconds,
      activeItemId: clearActiveItem
          ? null
          : (activeItemId ?? this.activeItemId),
      activeStartedAt: clearActiveItem
          ? null
          : (activeStartedAt ?? this.activeStartedAt),
      activeRemainingSeconds: clearActiveItem
          ? 0
          : (activeRemainingSeconds ?? this.activeRemainingSeconds),
      serverOffset: serverOffset ?? this.serverOffset,
      now: now ?? this.now,
      isLoading: isLoading ?? this.isLoading,
      isOffline: isOffline ?? this.isOffline,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      notifiedOvertimeCategories:
          notifiedOvertimeCategories ?? this.notifiedOvertimeCategories,
      isSyncing: isSyncing ?? this.isSyncing,
      needsReconcile: needsReconcile ?? this.needsReconcile,
      notificationMessage: clearNotificationMessage
          ? null
          : notificationMessage ?? this.notificationMessage,
      planDate: planDate ?? this.planDate,
      syncVersion: syncVersion ?? this.syncVersion,
    );
  }
}

class TodayController extends Notifier<TodayTimerState> {
  Timer? _ticker;
  AppLifecycleListener? _lifecycle;
  int _revision = 0;
  int _fetchId = 0;
  bool _restored = false;
  Future<Map<String, dynamic>?>? _cacheRead;
  Future<void> _writes = Future.value();
  // Sequential queue: timer action API calls execute one at a time in tap order.
  // State updates are still immediate (0 ms); only the network calls are serialised.
  // An idle queue starts the next action before yielding so callers can await it.
  Future<void> _actionQueue = Future.value();
  bool _actionIdle = true;
  int _actionEpoch = 0;

  Future<void> _enqueue(Future<void> Function() action) {
    final epoch = ++_actionEpoch;
    final Future<void> run;
    if (_actionIdle) {
      _actionIdle = false;
      run = action();
    } else {
      run = _actionQueue.then((_) => action());
    }
    _actionQueue = run
        .then<void>((_) {}, onError: (Object _, StackTrace _) {})
        .whenComplete(() {
          if (epoch == _actionEpoch) _actionIdle = true;
        });
    return run;
  }

  @override
  TodayTimerState build() {
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      state = state.copyWith(now: ref.read(timerNowProvider)());
    });
    _lifecycle = AppLifecycleListener(
      onResume: () {
        state = state.copyWith(now: ref.read(timerNowProvider)());
        unawaited(fetchStatus());
      },
    );
    ref.listen(timerNotificationsProvider, (_, enabled) {
      unawaited(_syncNotification());
    });
    ref.onDispose(() {
      _ticker?.cancel();
      _lifecycle?.dispose();
    });
    return TodayTimerState(now: ref.read(timerNowProvider)());
  }

  Map<String, dynamic> _snapshot() => {
    'user': state.user?.toJson(),
    'planId': state.planId,
    'planDate': state.planDate,
    'wakingSeconds': state.wakingSeconds,
    'items': state.items.map((i) => i.toJson()).toList(),
    'activeItemId': state.activeItemId,
    'activeStartedAt': state.activeStartedAt?.toIso8601String(),
    'activeRemainingSeconds': state.activeRemainingSeconds,
    'offsetMs': state.serverOffset.inMilliseconds,
  };

  Future<void> _persist() {
    final snapshot = _snapshot();
    final store = ref.read(timerStoreProvider);
    _writes = _writes.then((_) => store.write(snapshot));
    return _writes;
  }

  Future<void> _restore(int request) async {
    if (_restored) return;
    final revision = _revision;
    final cached = await (_cacheRead ??= ref.read(timerStoreProvider).read());
    if (!ref.mounted ||
        cached == null ||
        revision != _revision ||
        request != _fetchId) {
      return;
    }
    _restored = true;
    try {
      final date = cached['planDate'] as String?;
      final active = cached['activeItemId'] as String?;
      // Keep an overnight running session, but never present yesterday's idle plan as today's.
      if (date !=
              DateFormat('yyyy-MM-dd').format(ref.read(timerNowProvider)()) &&
          active == null) {
        return;
      }
      state = state.copyWith(
        user: cached['user'] == null
            ? null
            : UserModel.fromJson(cached['user'] as Map<String, dynamic>),
        planId: cached['planId'] as String?,
        planDate: date,
        items: (cached['items'] as List)
            .map((i) => PlanItemModel.fromJson(i as Map<String, dynamic>))
            .toList(),
        wakingSeconds: cached['wakingSeconds'] as int,
        activeItemId: active,
        clearActiveItem: active == null,
        activeStartedAt: DateTime.tryParse(
          cached['activeStartedAt'] as String? ?? '',
        ),
        activeRemainingSeconds: cached['activeRemainingSeconds'] as int,
        serverOffset: Duration(milliseconds: cached['offsetMs'] as int),
        now: ref.read(timerNowProvider)(),
        needsReconcile: true,
      );
    } catch (_) {
      /* An incompatible/corrupt cache must not block the server read. */
    }
  }

  Future<void> fetchStatus() async {
    // A status read during a queued mutation can return the pre-tap state.
    if (!_actionIdle) return;
    await _fetchStatus();
  }

  Future<void> _fetchStatus() async {
    final request = ++_fetchId;
    final revision = _revision;
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      now: ref.read(timerNowProvider)(),
    );
    await _restore(request);
    if (!ref.mounted || revision != _revision || request != _fetchId) return;
    final repo = ref.read(timerRepositoryProvider);
    final sentAt = ref.read(timerNowProvider)();
    try {
      final status = await repo.getStatus(
        DateFormat('yyyy-MM-dd').format(sentAt),
      );
      if (!ref.mounted || revision != _revision || request != _fetchId) return;
      final receivedAt = ref.read(timerNowProvider)();
      final active = status.activeItem;
      state = state.copyWith(
        planId: status.planId,
        clearPlanId: status.planId == null,
        planDate: status.planDate,
        items: status.items,
        wakingSeconds: status.wakingSeconds,
        activeItemId: active?.id,
        clearActiveItem: active == null,
        activeStartedAt: active?.startedAt,
        activeRemainingSeconds: active?.remainingSeconds ?? 0,
        serverOffset: state.activeItemId == active?.id && active != null
            ? state.serverOffset
            : DateTime.parse(status.serverTime)
                  .difference(sentAt.add(receivedAt.difference(sentAt) ~/ 2)),
        now: receivedAt,
        isLoading: false,
        isOffline: false,
        needsReconcile: false,
      );
      // Load profile after status: avoid two simultaneous token-refresh requests on cold start.
      if (state.user == null) unawaited(_loadProfile());
      await _persist();
      if (ref.mounted) unawaited(_syncNotification());
    } catch (_) {
      if (!ref.mounted || revision != _revision || request != _fetchId) return;
      state = state.copyWith(
        isLoading: false,
        isOffline: true,
        needsReconcile: true,
        errorMessage: 'Could not confirm your timer. Reconnect and retry before changing it.',
      );
    }
  }

  Future<void> _loadProfile() async {
    try {
      final user = await ref.read(onboardingRepositoryProvider).getProfile();
      if (ref.mounted) state = state.copyWith(user: user);
    } catch (_) {}
  }

  /// Starts (or switches to) a timer for [planItemId].
  ///
  /// State update is immediate (0 ms, optimistic). The API call is serialised via
  /// [_actionQueue] so rapid taps never send overlapping requests. Only
  /// [needsReconcile] (a previous failed action) blocks new actions.
  Future<void> startTimer(String planItemId) async {
    if (state.needsReconcile || state.activeItemId == planItemId) return;
    final target = state.items.where((i) => i.id == planItemId).firstOrNull;
    if (target == null) return;
    final before = state.copyWith(now: ref.read(timerNowProvider)());
    final actionRevision = ++_revision;
    // Capture the tap timestamp (server-offset–adjusted) before any await.
    final start = before.effectiveNow;
    final items = before.items.map((i) {
      if (i.id == planItemId) return i.copyWith(startedAt: start);
      if (before.isItemRunning(i)) {
        return i.copyWith(
          remainingSeconds: before.getRemainingSecondsForItem(i),
          clearStartedAt: true,
        );
      }
      return i;
    }).toList();
    // Optimistic update — UI reflects the new state immediately.
    state = before.copyWith(
      items: items,
      activeItemId: planItemId,
      activeStartedAt: start,
      activeRemainingSeconds: target.remainingSeconds,
      clearError: true,
      isLoading: false,
    );
    if (ref.read(timerNotificationsProvider)) {
      unawaited(ref.read(timerAlertsProvider).requestPermission());
    }
    // Serialise the API call; previous action must complete first.
    final clientActionAt = start.toUtc().toIso8601String();
    await _enqueue(() async {
      if (!ref.mounted) return;
      try {
        final result = await ref
            .read(timerRepositoryProvider)
            .startTimer(planItemId, clientActionAt);
        // A newer tap is already on screen; applying this reply would jump the countdown back.
        if (!ref.mounted || actionRevision != _revision) return;
        final updated = state.items.map((i) {
          if (i.id == result.item.id) {
            return result.item.copyWith(
              startedAt: start,
              remainingSeconds: target.remainingSeconds,
            );
          }
          if (i.id == result.autoPausedItem?.id) return result.autoPausedItem!;
          return i;
        }).toList();
        // Keep the optimistic startedAt — the server used clientActionAt so they match.
        // This prevents the countdown from jumping when the round-trip takes 3-4 s.
        state = state.copyWith(
          items: updated,
          activeItemId: result.item.id,
          activeStartedAt: state.activeStartedAt ?? result.item.startedAt,
          activeRemainingSeconds: target.remainingSeconds,
          syncVersion: state.syncVersion + 1,
          now: ref.read(timerNowProvider)(),
          isOffline: false,
        );
        await _persist();
        if (ref.mounted) unawaited(_syncNotification());
      } catch (_) {
        if (!ref.mounted || actionRevision != _revision) return;
        await _recoverFailedAction(before);
      }
    });
  }

  /// Pauses the currently-running timer.
  ///
  /// State update is immediate (0 ms). The API call is serialised via [_actionQueue].
  Future<void> pauseTimer() async {
    if (state.needsReconcile || state.activeItemId == null) return;
    final before = state.copyWith(now: ref.read(timerNowProvider)());
    final id = before.activeItemId!;
    final actionRevision = ++_revision;
    // Capture the tap timestamp for clientActionAt before any await.
    final pauseAt = before.effectiveNow.toUtc().toIso8601String();
    // Optimistic: clear the active item immediately.
    state = before.copyWith(
      items: before.items
          .map(
            (i) => i.id == id
                ? i.copyWith(
                    remainingSeconds: before.getRemainingSecondsForItem(i),
                    clearStartedAt: true,
                  )
                : i,
          )
          .toList(),
      clearActiveItem: true,
      clearError: true,
      isLoading: false,
    );
    unawaited(ref.read(timerAlertsProvider).cancel());
    await _enqueue(() async {
      if (!ref.mounted) return;
      try {
        final result = await ref
            .read(timerRepositoryProvider)
            .pauseTimer(id, clientActionAt: pauseAt);
        if (!ref.mounted || actionRevision != _revision) return;
        state = state.copyWith(
          items: state.items.map((i) => i.id == id ? result.item : i).toList(),
          clearActiveItem: true,
          isOffline: false,
          syncVersion: state.syncVersion + 1,
          now: ref.read(timerNowProvider)(),
        );
        await _persist();
        if (ref.mounted) unawaited(_syncNotification());
      } catch (_) {
        if (!ref.mounted || actionRevision != _revision) return;
        await _recoverFailedAction(before);
      }
    });
  }

  Future<void> _recoverFailedAction(TodayTimerState before) async {
    if (!ref.mounted) return;
    state = before.copyWith(
      now: ref.read(timerNowProvider)(),
      isSyncing: false,
      needsReconcile: true,
    );
    // A timeout may still have committed on the server. Read, never blindly retry the mutation.
    await _fetchStatus();
    if (ref.mounted) {
      state = state.copyWith(
        errorMessage: state.needsReconcile
            ? 'Your last action could not be confirmed. Reconnect and retry to check the timer.'
            : 'The connection was interrupted. Your timer has been refreshed; check its status.',
      );
    }
  }

  Future<bool> endSession() async {
    if (state.needsReconcile) return false;
    if (state.activeItemId != null) unawaited(pauseTimer());
    return ref.mounted &&
        !state.needsReconcile &&
        state.activeItemId == null &&
        state.errorMessage == null;
  }

  Future<void> resetTimer(String planItemId) async {
    if (state.needsReconcile) return;
    final item = state.items.where((i) => i.id == planItemId).firstOrNull;
    if (item == null) return;

    final before = state.copyWith(now: ref.read(timerNowProvider)());
    final actionRevision = ++_revision;

    // Optimistic: reset this item and deduct wiped seconds from wakingSeconds.
    final wasRunning = before.isItemRunning(item);
    final remaining = before.getRemainingSecondsForItem(item);
    final wipedSeconds = wasRunning
        ? (item.plannedSeconds - remaining)
        : (item.plannedSeconds - item.remainingSeconds);

    final newWakingSeconds = (before.wakingSeconds - wipedSeconds)
        .clamp(0, before.wakingSeconds)
        .toInt();

    final updatedItems = before.items.map((i) {
      if (i.id == planItemId) {
        return i.copyWith(
          remainingSeconds: i.plannedSeconds,
          clearStartedAt: true,
        );
      }
      return i;
    }).toList();

    state = before.copyWith(
      items: updatedItems,
      wakingSeconds: newWakingSeconds,
      clearActiveItem: wasRunning,
      clearError: true,
      isLoading: false,
    );

    await _enqueue(() async {
      if (!ref.mounted) return;
      try {
        final result = await ref
            .read(timerRepositoryProvider)
            .resetTimer(planItemId);
        if (!ref.mounted || actionRevision != _revision) return;
        final serverItems = state.items.map((i) {
          if (i.id == planItemId) return result.planItem;
          return i;
        }).toList();
        state = state.copyWith(
          items: serverItems,
          wakingSeconds: result.newWakingSeconds,
          clearActiveItem: wasRunning,
          isOffline: false,
          syncVersion: state.syncVersion + 1,
          now: ref.read(timerNowProvider)(),
        );
        await _persist();
      } catch (_) {
        if (!ref.mounted || actionRevision != _revision) return;
        await _recoverFailedAction(before);
      }
    });
  }

  Future<void> _syncNotification() async {
    if (!ref.mounted) return;
    final alerts = ref.read(timerAlertsProvider);
    final active = state.items
        .where((i) => i.id == state.activeItemId)
        .firstOrNull;
    if (!ref.read(timerNotificationsProvider) || active == null) {
      await alerts.cancel();
      return;
    }
    if (state.isSyncing || state.needsReconcile) return;
    final message = await alerts.schedule(
      active.categoryName,
      state.getRemainingSecondsForItem(active),
      active.id,
    );
    if (ref.mounted) {
      state = state.copyWith(
        notificationMessage: message,
        clearNotificationMessage: message == null,
      );
    }
  }
}

final todayControllerProvider =
    NotifierProvider<TodayController, TodayTimerState>(TodayController.new);

final timerNowProvider = Provider<DateTime Function()>((ref) => DateTime.now);
