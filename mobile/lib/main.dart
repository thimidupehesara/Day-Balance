import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/network/dio_client.dart';
import 'features/onboarding/data/onboarding_repository.dart';
import 'features/timer/data/timer_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Reopening the app must recover the session instead of forcing another login.
  try {
    if (await AuthInterceptor.getAccessToken() != null) {
      final cached = await TimerStore().read();
      if (cached != null) {
        appRouter.go('/home');
      } else {
        try {
          final user = await OnboardingRepository(createDioClient())
              .getProfile();
          appRouter.go(user.onboardingDone ? '/home' : '/onboarding/schedule');
        } catch (_) {
          if (await AuthInterceptor.getAccessToken() != null) {
            appRouter.go('/home');
          }
        }
      }
    }
  } catch (_) {
    /* Secure storage can be unavailable on unsupported platforms. */
  }
  runApp(const ProviderScope(child: DayBalanceApp()));
}

class DayBalanceApp extends StatelessWidget {
  const DayBalanceApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Day-Balance',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      routerConfig: appRouter,
    );
  }
}
