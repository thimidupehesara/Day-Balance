import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../shared/widgets/app_page.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/notifications/notification_service.dart';
import '../../planning/domain/plan_model.dart';
import '../data/timer_store.dart';
import 'switch_sheet.dart';
import 'today_controller.dart';
import 'timer_status_notice.dart';

class ActiveTimerScreen extends ConsumerStatefulWidget {
  final String? initialPlanItemId;
  const ActiveTimerScreen({super.key, this.initialPlanItemId});
  @override
  ConsumerState<ActiveTimerScreen> createState() => _ActiveTimerScreenState();
}

class _ActiveTimerScreenState extends ConsumerState<ActiveTimerScreen> {
  String? _selectedId;
  @override
  void initState() {
    super.initState();
    _selectedId = widget.initialPlanItemId;
    Future.microtask(() {
      if (mounted && ref.read(todayControllerProvider).items.isEmpty) {
        ref.read(todayControllerProvider.notifier).fetchStatus();
      }
    });
  }

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(todayControllerProvider);
    final controller = ref.read(todayControllerProvider.notifier);
    final view = ref.watch(clockViewProvider);
    final item =
        state.items
            .where((i) => i.id == (_selectedId ?? state.activeItemId))
            .firstOrNull ??
        state.items.firstOrNull;
    final busy = state.needsReconcile;
    return AppPage(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(
                        tooltip: 'Back to Today',
                        onPressed: _back,
                        icon: const Icon(AppIcons.back),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Focus time',
                          style: TextStyle(fontSize: 22),
                        ),
                      ),
                    ],
                  ),
                  TimerStatusNotice(
                    state: state,
                    onRetry: controller.fetchStatus,
                  ),
                  if (item == null) ...[
                    const SizedBox(height: 48),
                    Text(
                      state.isLoading
                          ? 'Loading your timer…'
                          : 'No active plan found for today.',
                    ),
                  ] else
                    ..._timerContent(
                      context,
                      state,
                      controller,
                      item,
                      view,
                      busy,
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _timerContent(
    BuildContext context,
    TodayTimerState state,
    TodayController controller,
    PlanItemModel item,
    ClockView view,
    bool busy,
  ) {
    final running = state.isItemRunning(item);
    final remaining = state.getRemainingSecondsForItem(item);
    final overtime = remaining < 0;
    final used = math.max(0, item.plannedSeconds - remaining);
    final time = overtime
        ? TodayTimerState.formatOvertime(-remaining)
        : TodayTimerState.formatCountdown(remaining);
    final progress = item.plannedSeconds <= 0
        ? 1.0
        : (used / item.plannedSeconds).clamp(0.0, 1.0);
    final others = state.items.where((i) => i.id != item.id).toList();
    final detail = running
        ? 'Running since ${DateFormat('h:mm a').format((state.activeStartedAt ?? state.now).toLocal())} · ${TodayTimerState.formatShort(used)} used'
        : '${overtime ? 'Overtime' : 'Paused'} · ${TodayTimerState.formatShort(used)} used';
    final digits = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            time,
            style: TextStyle(
              fontSize: view == ClockView.digital ? 64 : 42,
              fontWeight: FontWeight.w600,
              color: overtime ? AppColors.error : AppColors.text,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          overtime
              ? 'overtime'
              : 'remaining of ${TodayTimerState.formatDuration(item.plannedSeconds)}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: AppColors.secondary, fontSize: 14),
        ),
      ],
    );
    return [
      const SizedBox(height: 20),
      Row(
        children: [
          Icon(AppIcons.iconForCategory(item.categoryId)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              item.categoryName,
              style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      const Text(
        'Just this, for now.',
        style: TextStyle(color: AppColors.secondary),
      ),
      const SizedBox(height: 24),
      Center(
        child: SegmentedButton<ClockView>(
          segments: const [
            ButtonSegment(
              value: ClockView.analog,
              label: Text('Analog'),
              icon: Icon(Icons.timelapse),
            ),
            ButtonSegment(
              value: ClockView.digital,
              label: Text('Digital'),
              icon: Icon(Icons.timer_outlined),
            ),
          ],
          selected: {view},
          showSelectedIcon: false,
          onSelectionChanged: (selected) =>
              ref.read(clockViewProvider.notifier).select(selected.first),
        ),
      ),
      const SizedBox(height: 24),
      Semantics(
        label: 'Timer for ${item.categoryName}: $time',
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 200),
          child: view == ClockView.digital
              ? Container(
                  key: const ValueKey('digital-clock'),
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 40,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: digits,
                )
              : Center(
                  key: const ValueKey('analog-clock'),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 300),
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: CustomPaint(
                        painter: _TimerDialPainter(
                          progress: progress,
                          overtime: overtime,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(32),
                          child: Center(child: digits),
                        ),
                      ),
                    ),
                  ),
                ),
        ),
      ),
      const SizedBox(height: 16),
      Text(
        detail,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.secondary, fontSize: 13),
      ),
      const SizedBox(height: 24),
      Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              onPressed: busy
                  ? null
                  : () {
                      if (running) {
                        controller.pauseTimer();
                      } else {
                        _start(item, state, controller);
                      }
                    },
              icon: Icon(
                running ? Icons.pause_rounded : Icons.play_arrow_rounded,
              ),
              label: Text(running ? 'Pause' : 'Resume'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: OutlinedButton(
              onPressed: busy || others.isEmpty
                  ? null
                  : () => _chooseCategory(others, state, controller),
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 52)),
              child: const Text('Switch'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: busy
            ? null
            : () async {
                // Only end this screen's session; a different category may be running.
                final success = running ? await controller.endSession() : true;
                if (!context.mounted || !success) return;
                context.go('/home');
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Session ended. Your remaining time is saved.',
                    ),
                  ),
                );
              },
        icon: const Icon(Icons.stop_rounded),
        label: const Text('End session'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        'End session saves your remaining time. Back leaves a running timer on.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.secondary, fontSize: 12),
      ),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: (busy || (used == 0 && !running))
            ? null
            : () => _confirmReset(item, used, running, state, controller),
        icon: const Icon(Icons.restart_alt_rounded, size: 18),
        label: const Text('Reset timer'),
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
        ),
      ),
      const SizedBox(height: 4),
      Text(
        'Clears all tracked time for ${item.categoryName} and deducts it from your day.',
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.secondary, fontSize: 11),
      ),
      if (state.notificationMessage != null) ...[
        const SizedBox(height: 16),
        Text(
          state.notificationMessage!,
          style: const TextStyle(color: AppColors.secondary),
        ),
        TextButton(
          onPressed: () async {
            await ref.read(timerAlertsProvider).enablePreciseAlerts();
            if (mounted) await controller.fetchStatus();
          },
          child: const Text('Enable precise alerts'),
        ),
      ],
      if (others.isNotEmpty) ...[
        const SizedBox(height: 28),
        const Text(
          'MOVE TO SOMETHING ELSE',
          style: TextStyle(
            color: AppColors.secondary,
            fontSize: 12,
            letterSpacing: .5,
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: others
              .map(
                (other) => ActionChip(
                  avatar: Icon(
                    AppIcons.iconForCategory(other.categoryId),
                    size: 20,
                  ),
                  label: Text(other.categoryName),
                  onPressed: busy
                      ? null
                      : () => _start(other, state, controller),
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 8,
                  ),
                ),
              )
              .toList(),
        ),
        const SizedBox(height: 12),
        Text(
          'Switching pauses ${item.categoryName}. Your time stays here.',
          style: const TextStyle(color: AppColors.secondary, fontSize: 12),
        ),
      ],
    ];
  }

  void _confirmReset(
    PlanItemModel item,
    int usedSeconds,
    bool isRunning,
    TodayTimerState state,
    TodayController controller,
  ) {
    final usedStr = TodayTimerState.formatShort(usedSeconds);
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reset ${item.categoryName}?'),
        content: Text(
          'This clears $usedStr from ${item.categoryName} and deducts that time from your hours left today. This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            child: const Text('Reset'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed != true || !mounted) return;
      controller.resetTimer(item.id);
    });
  }

  void _chooseCategory(
    List<PlanItemModel> others,
    TodayTimerState state,
    TodayController controller,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .7,
          ),
          child: ListView(
            shrinkWrap: true,
            children: [
              const Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'Choose a category',
                  style: TextStyle(fontSize: 22),
                ),
              ),
              ...others.map(
                (item) => ListTile(
                  title: Text(item.categoryName),
                  subtitle: Text(
                    '${TodayTimerState.formatShort(math.max(0, state.getRemainingSecondsForItem(item)))} remaining',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _start(item, state, controller);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _start(
    PlanItemModel target,
    TodayTimerState state,
    TodayController controller,
  ) {
    void start() {
      setState(() => _selectedId = target.id);
      controller.startTimer(target.id);
    }

    final active = state.items
        .where((i) => i.id == state.activeItemId)
        .firstOrNull;
    if (active == null || active.id == target.id) {
      start();
      return;
    }
    SwitchSheet.show(
      context,
      activeCategoryName: active.categoryName,
      activeRemainingText: TodayTimerState.formatShort(
        math.max(0, state.getRemainingSecondsForItem(active)),
      ),
      targetCategoryName: target.categoryName,
      targetRemainingText: TodayTimerState.formatShort(
        math.max(0, state.getRemainingSecondsForItem(target)),
      ),
      targetCategoryColor: AppColors.colorForCategory(
        target.categoryId,
        hexFallback: target.categoryColor,
      ),
      targetCategoryIcon: AppIcons.iconForCategory(target.categoryId),
      onConfirm: start,
    );
  }
}

class _TimerDialPainter extends CustomPainter {
  final double progress;
  final bool overtime;
  _TimerDialPainter({required this.progress, required this.overtime});
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;
    final color = overtime ? AppColors.error : AppColors.primarySage;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = AppColors.timerTrack
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8,
    );
    for (var tick = 0; tick < 60; tick++) {
      final angle = tick * math.pi / 30;
      final direction = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(
        center + direction * (radius - 13),
        center + direction * (radius - (tick % 5 == 0 ? 22 : 17)),
        Paint()
          ..color = AppColors.secondary.withValues(alpha: .45)
          ..strokeWidth = 1.5,
      );
    }
    final sweep = math.pi * 2 * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(
      center +
          Offset(math.cos(sweep - math.pi / 2), math.sin(sweep - math.pi / 2)) *
              radius,
      6,
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TimerDialPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.overtime != overtime;
}
