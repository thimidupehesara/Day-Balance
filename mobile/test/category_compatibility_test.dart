import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:day_balance/features/onboarding/data/onboarding_repository.dart';
import 'package:day_balance/features/onboarding/presentation/onboarding_controller.dart';
import 'package:day_balance/features/planning/data/plans_repository.dart';
import 'package:day_balance/features/planning/presentation/plan_controller.dart';

const legacyId = 'custom:user:ea8b93f4-c313-4baf-a8bc-4585638677a1';
const uuidId = 'd76ba49e-1120-4465-8a50-5022c1e6750b';
const newId = 'a043492b-bfb9-44dd-a2e2-c84cfbe5503d';

Map<String, dynamic> category(String id) => {
  'id': id,
  'name': id == 'academic' ? 'Academic' : 'Category $id',
  'description': 'Test category',
  'color': '#A9CEC6',
  'icon': 'category',
  'sortOrder': 100,
};

// Every request is intercepted, including unexpected ones: no network fallback.
class CategoryApi {
  final dio = Dio();
  final requests = <RequestOptions>[];
  final failures = <String>{};
  List<String> available = ['academic', legacyId, uuidId];
  List<String> selected = ['academic', legacyId, uuidId];
  Map<String, dynamic>? plan;
  Completer<void>? availableWait;

  CategoryApi() {
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          requests.add(options);
          if (failures.contains(options.path)) {
            handler.reject(
              DioException(requestOptions: options, message: 'Offline'),
            );
            return;
          }
          Object? result;
          switch ('${options.method} ${options.path}') {
            case 'GET /api/categories/available':
              final snapshot = available.map(category).toList();
              if (availableWait != null) await availableWait!.future;
              result = {'categories': snapshot};
            case 'GET /api/categories/mine':
              result = {'categories': selected.map(category).toList()};
            case 'PUT /api/categories/mine':
              selected = List<String>.from(options.data['categoryIds'] as List);
              result = {'categories': selected.map(category).toList()};
            case 'POST /api/categories/custom':
              available.add(newId);
              selected.add(newId);
              result = {'category': category(newId)};
            case 'GET /api/users/me':
            case 'PATCH /api/users/me':
              result = {
                'user': {
                  'id': 'user',
                  'email': 'test@example.com',
                  'wakeTime': '07:00:00',
                  'bedtime': '23:00:00',
                  'routineMinutes': 90,
                },
              };
            case 'GET /api/plans/today':
            case 'PATCH /api/plans/plan':
              result = {'plan': plan};
            default:
              handler.reject(
                DioException(
                  requestOptions: options,
                  message: 'Unexpected offline request: ${options.path}',
                ),
              );
              return;
          }
          handler.resolve(
            Response(
              requestOptions: options,
              statusCode: 200,
              data: {'data': result},
            ),
          );
        },
      ),
    );
  }

  ProviderContainer container() {
    final container = ProviderContainer(
      overrides: [
        onboardingRepositoryProvider.overrideWithValue(
          OnboardingRepository(dio),
        ),
        plansRepositoryProvider.overrideWithValue(PlansRepository(dio)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }
}

void main() {
  test(
    'API models and saved selections preserve every ID format unchanged',
    () async {
      final api = CategoryApi();
      final repo = OnboardingRepository(api.dio);
      expect(
        (await repo.getAvailableCategories()).map((c) => c.id),
        api.available,
      );
      expect(await repo.getUserCategories(), api.selected);
      expect(await repo.updateUserCategories([legacyId, uuidId]), [
        legacyId,
        uuidId,
      ]);
      expect(api.requests.last.data, {
        'categoryIds': [legacyId, uuidId],
      });
    },
  );

  test(
    'onboarding restores saved choices on reload and retains category edits',
    () async {
      final api = CategoryApi()..selected = [legacyId, uuidId];
      final container = api.container();
      final controller = container.read(onboardingControllerProvider.notifier);
      await controller.loadAvailableCategories();
      expect(container.read(onboardingControllerProvider).selectedCategories, {
        legacyId,
        uuidId,
      });
      controller.toggleCategory(legacyId);
      await controller.loadAvailableCategories();
      expect(container.read(onboardingControllerProvider).selectedCategories, {
        uuidId,
      });
      expect(await controller.completeOnboarding(), isTrue);
      expect(api.selected, [uuidId]);
      final reloaded = api.container();
      await reloaded
          .read(onboardingControllerProvider.notifier)
          .loadAvailableCategories();
      expect(reloaded.read(onboardingControllerProvider).selectedCategories, {
        uuidId,
      });
      expect(
        reloaded
            .read(onboardingControllerProvider)
            .availableCategories
            .map((c) => c.id),
        ['academic', legacyId, uuidId],
      );
    },
  );

  test(
    'a UUID created during a stale GET remains visible and selected',
    () async {
      final api = CategoryApi()..availableWait = Completer<void>();
      final container = api.container();
      final controller = container.read(onboardingControllerProvider.notifier);
      final loading = controller.loadAvailableCategories();
      while (api.requests.isEmpty) {
        await Future<void>.delayed(Duration.zero);
      }
      expect(
        await controller.addCustomCategory('Music', '', '#A9CEC6'),
        isTrue,
      );
      api.availableWait!.complete();
      await loading;
      final state = container.read(onboardingControllerProvider);
      expect(
        state.availableCategories.where((c) => c.id == newId),
        hasLength(1),
      );
      expect(state.selectedCategories, contains(newId));
      expect(await controller.completeFullOnboarding(), isTrue);
      final reloaded = api.container();
      await reloaded
          .read(onboardingControllerProvider.notifier)
          .loadAvailableCategories();
      expect(
        reloaded.read(onboardingControllerProvider).selectedCategories,
        contains(newId),
      );
    },
  );

  for (final path in ['/api/categories/available', '/api/categories/mine']) {
    test(
      'failed $path preserves selections and prevents unsafe initial save',
      () async {
        final api = CategoryApi()..failures.add(path);
        final container = api.container();
        final controller = container.read(
          onboardingControllerProvider.notifier,
        );
        await controller.loadAvailableCategories();
        expect(await controller.completeFullOnboarding(), isFalse);
        expect(await controller.completeOnboarding(), isFalse);
        expect(api.selected, ['academic', legacyId, uuidId]);
        expect(api.requests.where((r) => r.method == 'PUT'), isEmpty);
        expect(
          container.read(onboardingControllerProvider).errorMessage,
          isNotNull,
        );
        api.failures.clear();
        await controller.loadAvailableCategories();
        controller.toggleCategory('academic');
        api.failures.add(path);
        await controller.loadAvailableCategories();
        final state = container.read(onboardingControllerProvider);
        expect(state.selectedCategories, {legacyId, uuidId});
        expect(state.availableCategories.map((c) => c.id), [
          'academic',
          legacyId,
          uuidId,
        ]);
        expect(state.errorMessage, isNotNull);
      },
    );
  }

  test('plan loads UUID selections and existing allocations after preference edits', () async {
    final api = CategoryApi()..selected = [uuidId];
    api.plan = {
      'id': 'plan',
      'userId': 'user',
      'planDate': '2026-11-17',
      'wakingSeconds': 54000,
      'items': [
        for (final id in [legacyId, uuidId])
          {
            'id': 'item-$id',
            'dailyPlanId': 'plan',
            'categoryId': id,
            'categoryName': 'Category $id',
            'categoryDescription': '',
            'categoryColor': '#A9CEC6',
            'categoryIcon': 'category',
            'plannedSeconds': 1800,
            'remainingSeconds': 1800,
          },
      ],
    };
    final container = api.container();
    final controller = container.read(planControllerProvider.notifier);
    await controller.initPlanForToday();
    final state = container.read(planControllerProvider);
    expect(state.errorMessage, isNull);
    expect(state.availableCategories.map((c) => c.id), [
      'academic',
      legacyId,
      uuidId,
    ]);
    expect(state.selectedCategoryIds, containsAll([legacyId, uuidId]));
    expect(state.plannedSeconds, {legacyId: 1800, uuidId: 1800});
    controller.incrementCategory(uuidId);
    expect(await controller.savePlan(), isTrue);
    expect(
      api.requests.last.data['items'],
      contains(equals({'categoryId': uuidId, 'plannedSeconds': 3600})),
    );
    for (final path in ['/api/categories/available', '/api/categories/mine']) {
      api.failures.add(path);
      await controller.initPlanForToday();
      final failed = container.read(planControllerProvider);
      expect(failed.isLoading, isFalse);
      expect(failed.errorMessage, isNotNull);
      expect(failed.availableCategories.map((c) => c.id), [
        'academic',
        legacyId,
        uuidId,
      ]);
      expect(failed.selectedCategoryIds, containsAll([legacyId, uuidId]));
      expect(failed.plannedSeconds[uuidId], 3600);
      api.failures.clear();
    }
  });

  test(
    'plan requests available categories for built-in-only selections too',
    () async {
      final api = CategoryApi()..selected = ['academic'];
      final container = api.container();
      await container.read(planControllerProvider.notifier).initPlanForToday();
      expect(
        api.requests.where((r) => r.path == '/api/categories/available'),
        hasLength(1),
      );
      expect(container.read(planControllerProvider).selectedCategoryIds, [
        'academic',
      ]);
      expect(
        container
            .read(planControllerProvider)
            .availableCategories
            .map((c) => c.id),
        api.available,
      );
    },
  );
}
