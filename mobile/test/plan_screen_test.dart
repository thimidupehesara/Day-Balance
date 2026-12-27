import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:day_balance/features/planning/presentation/plan_controller.dart';
import 'package:day_balance/features/planning/presentation/plan_screen.dart';
import 'package:day_balance/core/constants/categories.dart';

class TestPlanController extends PlanController {
  final PlanState _initialState;
  TestPlanController(this._initialState);

  @override
  PlanState build() => _initialState;

  @override
  Future<void> initPlanForToday() async {}
}

void main() {
  Widget createWidget(PlanState state) {
    return ProviderScope(
      overrides: [
        planControllerProvider.overrideWith(() => TestPlanController(state)),
      ],
      child: const MaterialApp(
        home: PlanScreen(),
      ),
    );
  }

  group('PlanScreen Widget Tests', () {
    testWidgets('renders a persisted custom category with adjustable time', (tester) async {
      const custom = Category(id: 'custom:user:guitar', name: 'Guitar practice', description: 'Learning songs',
        color: Color(0xFFA9CEC6), icon: Icons.category_outlined, sortOrder: 100);
      await tester.pumpWidget(createWidget(const PlanState(wakingSeconds: 7200,
        availableCategories: [custom], selectedCategoryIds: ['custom:user:guitar'],
        plannedSeconds: {'custom:user:guitar': 1800})));
      await tester.pumpAndSettle();
      expect(find.text('Guitar practice'), findsOneWidget);
      expect(find.text('0h 30m'), findsOneWidget);
      final container = ProviderScope.containerOf(tester.element(find.byType(PlanScreen)));
      container.read(planControllerProvider.notifier).incrementCategory(custom.id);
      await tester.pumpAndSettle();
      expect(container.read(planControllerProvider).plannedSeconds[custom.id], 3600);
      expect(tester.takeException(), isNull);
    });
    testWidgets('renders normal planning state (08_daily_planning)',
        (tester) async {
      const state = PlanState(
        wakingSeconds: 14 * 3600 + 1800, // 14h 30m
        selectedCategoryIds: ['academic', 'life_family', 'career'],
        plannedSeconds: {
          'academic': 4 * 3600,
          'life_family': 2 * 3600,
          'career': 1 * 3600 + 1800,
        }, // 7h 30m planned, 7h 00m left
      );

      await tester.pumpWidget(createWidget(state));
      await tester.pumpAndSettle();

      expect(find.text('Plan your day'), findsOneWidget);
      expect(find.text('Hours left to plan'), findsOneWidget);
      expect(find.text('7h 00m'), findsOneWidget);
      expect(find.text('of 14h 30m'), findsOneWidget);

      // Selected categories displayed
      expect(find.text('Academic'), findsOneWidget);
      expect(find.text('Life/Family'), findsOneWidget);
      expect(find.text('Career'), findsOneWidget);

      // Extra breathing room text
      expect(
        find.text('7h will stay as extra breathing room.'),
        findsOneWidget,
      );

      // Start button active
      expect(find.text('Start my day'), findsOneWidget);
    });

    testWidgets(
        'only renders categories whose IDs are in selectedCategoryIds (fix: no fallback to all)',
        (tester) async {
      // 7 available categories but only 3 are selected
      const state = PlanState(
        wakingSeconds: 14 * 3600,
        availableCategories: kCategories, // all 7 system categories
        selectedCategoryIds: ['academic', 'life_family', 'career'],
        plannedSeconds: {
          'academic': 2 * 3600,
          'life_family': 1 * 3600,
          'career': 1 * 3600,
        },
      );

      await tester.pumpWidget(createWidget(state));
      await tester.pumpAndSettle();

      // The 3 selected categories must appear
      expect(find.text('Academic'), findsOneWidget);
      expect(find.text('Life/Family'), findsOneWidget);
      expect(find.text('Career'), findsOneWidget);

      // The 4 non-selected categories must NOT appear
      expect(find.text('Entertainment'), findsNothing);
      expect(find.text('Personal/Reading'), findsNothing);
      expect(find.text('Unplanned/Extra capacity'), findsNothing);
      expect(find.text('Rest/Recovery'), findsNothing);
    });

    testWidgets(
        'renders entertainment gentle nudge when entertainment > 30% of planned',
        (tester) async {
      const state = PlanState(
        wakingSeconds: 14 * 3600 + 1800,
        selectedCategoryIds: ['academic', 'entertainment'],
        plannedSeconds: {
          'academic': 4 * 3600,
          'entertainment': 3 * 3600, // 3h / 7h = 42.8%
        },
      );

      await tester.pumpWidget(createWidget(state));
      await tester.pumpAndSettle();

      expect(
        find.text(
          '3h for Entertainment. Does that leave enough room for the rest of your day?',
        ),
        findsOneWidget,
      );
    });

    testWidgets('renders zero hours left state (08_daily_planning_zero_hours_left)',
        (tester) async {
      const state = PlanState(
        wakingSeconds: 14 * 3600 + 1800, // 14h 30m
        selectedCategoryIds: ['academic', 'life_family'],
        plannedSeconds: {
          'academic': 8 * 3600,
          'life_family': 6 * 3600 + 1800,
        }, // exactly 14h 30m
      );

      await tester.pumpWidget(createWidget(state));
      await tester.pumpAndSettle();

      expect(find.text('0h 00m'), findsOneWidget);
      expect(
        find.text(
          'Every hour has a place. You can adjust your plan as the day unfolds.',
        ),
        findsOneWidget,
      );
      expect(find.text('Start my day'), findsOneWidget);
    });

    testWidgets(
        'renders over-allocated state (08_daily_planning_over_allocated)',
        (tester) async {
      const state = PlanState(
        wakingSeconds: 14 * 3600 + 1800, // 14h 30m
        selectedCategoryIds: ['academic', 'life_family'],
        plannedSeconds: {
          'academic': 9 * 3600,
          'life_family': 6 * 3600 + 1800,
        }, // 15h 30m planned = 1h over
      );

      await tester.pumpWidget(createWidget(state));
      await tester.pumpAndSettle();

      // Negative hours left with minus
      expect(find.text('−1h 00m'), findsOneWidget);

      // Warning text
      expect(
        find.text(
          'You’re 1h over. Free up an hour before starting your day.',
        ),
        findsOneWidget,
      );

      // Disabled button with "Free up 1h to continue"
      expect(find.text('Free up 1h to continue'), findsOneWidget);
      expect(find.text('Start my day'), findsNothing);
    });
  });
}
