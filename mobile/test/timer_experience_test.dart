import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:day_balance/core/theme/app_theme.dart';
import 'package:day_balance/features/timer/data/timer_store.dart';
import 'package:day_balance/features/timer/presentation/active_timer_screen.dart';
import 'package:day_balance/features/timer/presentation/today_screen.dart';
import 'package:day_balance/features/timer/presentation/today_controller.dart';

import 'timer_recovery_test.dart' show a, b;

class ScreenTimer extends TodayController {
  final TodayTimerState initial;
  int ends = 0;
  ScreenTimer(this.initial);
  @override
  TodayTimerState build() => initial;
  @override
  Future<void> fetchStatus() async {}
  @override
  Future<bool> endSession() async {
    ends++;
    state = state.copyWith(clearActiveItem: true);
    return true;
  }
}

class ScreenClock extends ClockViewPreference {
  @override
  ClockView build() => ClockView.analog;
  @override
  Future<void> select(ClockView view) async {
    state = view;
  }
}

void main() {
  final now = DateTime(2026, 12, 3, 10);
  TodayTimerState fixture() => TodayTimerState(
    now: now,
    planId: 'plan',
    wakingSeconds: 7200,
    items: [
      a.copyWith(startedAt: now),
      b.copyWith(categoryName: 'Career and personal development'),
    ],
    activeItemId: 'a',
    activeStartedAt: now,
    activeRemainingSeconds: 600,
  );
  testWidgets(
    'clock view changes, Back leaves timer running, End session stops it',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = ScreenTimer(fixture());
      final router = GoRouter(
        initialLocation: '/timer',
        routes: [
          GoRoute(path: '/timer', builder: (_, _) => const ActiveTimerScreen()),
          GoRoute(
            path: '/home',
            builder: (_, _) => const Scaffold(body: Text('Today destination')),
          ),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayControllerProvider.overrideWith(() => controller),
            clockViewProvider.overrideWith(ScreenClock.new),
          ],
          child: MaterialApp.router(
            theme: AppTheme.light,
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Digital'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('digital-clock')), findsOneWidget);
      await tester.tap(find.byTooltip('Back to Today'));
      await tester.pumpAndSettle();
      expect(controller.ends, 0);
      expect(find.text('Today destination'), findsOneWidget);
      router.go('/timer');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('End session'));
      await tester.tap(find.text('End session'));
      await tester.pumpAndSettle();
      expect(controller.ends, 1);
      expect(find.text('Today destination'), findsOneWidget);
    },
  );

  testWidgets(
    'running and overtime layouts fit narrow screens, enlarged text, and both clock views',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      for (final size in [const Size(320, 700), const Size(430, 1000)]) {
        tester.view.physicalSize = size;
        for (final page in [const TodayScreen(), const ActiveTimerScreen()]) {
          for (final overtime in [false, true]) {
            await tester.pumpWidget(const SizedBox());
            final key = GlobalKey();
            final state = fixture().copyWith(
              activeRemainingSeconds: overtime ? -600 : 600,
            );
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  todayControllerProvider.overrideWith(
                    () => ScreenTimer(state),
                  ),
                  clockViewProvider.overrideWith(ScreenClock.new),
                ],
                child: MaterialApp(
                  theme: AppTheme.light,
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(
                        size.width == 320 ? 1.5 : 1,
                      ),
                    ),
                    child: child!,
                  ),
                  home: RepaintBoundary(key: key, child: page),
                ),
              ),
            );
            await tester.pumpAndSettle();
            expect(
              tester.takeException(),
              isNull,
              reason: '$page $size overtime=$overtime',
            );
            if (size.width == 430 && !overtime) {
              final boundary =
                  key.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              await tester.runAsync(() async {
                final image = await boundary.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final name = page is TodayScreen ? 'today' : 'timer';
                await Directory('build/timer-previews').create(recursive: true);
                await File('build/timer-previews/$name.png')
                    .writeAsBytes(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            if (page is ActiveTimerScreen) {
              await tester.tap(find.text('Digital'));
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
            }
          }
        }
      }
    },
  );

  testWidgets(
    'no "Saving your timer" banner appears while isSyncing is true',
    (tester) async {
      tester.view.physicalSize = const Size(430, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      // Simulate a state where isSyncing = true (action in flight)
      final syncingState = fixture().copyWith(isSyncing: true);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            todayControllerProvider.overrideWith(() => ScreenTimer(syncingState)),
            clockViewProvider.overrideWith(ScreenClock.new),
          ],
          child: MaterialApp(theme: AppTheme.light, home: const ActiveTimerScreen()),
        ),
      );
      await tester.pumpAndSettle();
      // The "Saving your timer…" message must NOT appear — syncing is silent.
      expect(find.text('Saving your timer\u2026'), findsNothing);
      expect(find.textContaining('Saving'), findsNothing);
      // Buttons must remain enabled (not grayed out) during background sync.
      final pauseBtn = tester.widget<FilledButton>(
        find.ancestor(
          of: find.text('Pause'),
          matching: find.byType(FilledButton),
        ),
      );
      expect(pauseBtn.onPressed, isNotNull);
      expect(tester.takeException(), isNull);
    },
  );
}