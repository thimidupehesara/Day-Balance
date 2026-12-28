import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'today_controller.dart';

// Non-blocking inline banner rendered inside the scroll column (never a dialog
// or overlay). Only shown for real errors (errorMessage) or when the state needs
// reconciliation after a failed network action (needsReconcile). The isSyncing
// flag does NOT trigger this banner — background syncs are silent.
class TimerStatusNotice extends StatelessWidget {
  final TodayTimerState state;
  final VoidCallback onRetry;
  const TimerStatusNotice({
    super.key,
    required this.state,
    required this.onRetry,
  });
  @override
  Widget build(BuildContext context) {
    // Only surface real errors / reconcile failures — never show "Saving…" during normal sync.
    final message = state.errorMessage ??
        (state.needsReconcile ? 'Checking your saved timer…' : null);
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.info_outline,
              size: 20,
              color: AppColors.secondary,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(color: AppColors.secondary),
              ),
            ),
            if (!state.isLoading)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}