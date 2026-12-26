import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import 'today_controller.dart';

// Non-blocking inline banner: renders as a Container inside the scroll column,
// never as a dialog or overlay. Error messages from _recoverFailedAction are
// surfaced here without blocking user interaction.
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
    final message = state.isSyncing
        ? 'Saving your timer…'
        : state.errorMessage ??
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
            Icon(
              state.isSyncing
                  ? Icons.cloud_upload_outlined
                  : Icons.info_outline,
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
            if (!state.isSyncing && !state.isLoading)
              TextButton(onPressed: onRetry, child: const Text('Retry')),
          ],
        ),
      ),
    );
  }
}
