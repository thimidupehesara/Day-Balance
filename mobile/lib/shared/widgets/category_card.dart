import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'app_progress_bar.dart';

class CategoryTimerCard extends StatelessWidget {
  final String categoryName;
  final Color categoryColor;
  final String plannedText;
  final String remainingText;
  final double progress;
  final bool isRunning;
  final bool isOvertime;
  final bool isBusy;
  final bool hasUsedTime;
  final String? overtimeText;
  final String? usedText;
  final VoidCallback onAction;
  final VoidCallback? onTap;
  const CategoryTimerCard({
    super.key,
    required this.categoryName,
    required this.categoryColor,
    required this.plannedText,
    required this.remainingText,
    required this.progress,
    this.isRunning = false,
    this.isOvertime = false,
    this.isBusy = false,
    this.hasUsedTime = false,
    this.overtimeText,
    this.usedText,
    required this.onAction,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final action = isRunning
        ? 'Pause'
        : hasUsedTime
        ? 'Resume'
        : 'Start';
    final color = isOvertime ? AppColors.error : AppColors.primarySage;
    final time = isOvertime ? overtimeText ?? remainingText : remainingText;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isRunning
                  ? Color.alphaBlend(
                      categoryColor.withValues(alpha: .1),
                      AppColors.surface,
                    )
                  : AppColors.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isRunning || isOvertime
                    ? color
                    : AppColors.outline.withValues(alpha: .25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 4,
                      height: 28,
                      decoration: BoxDecoration(
                        color: categoryColor,
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        categoryName,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    if (isRunning)
                      const Padding(
                        padding: EdgeInsets.only(left: 8),
                        child: Icon(
                          Icons.graphic_eq,
                          color: AppColors.primarySage,
                          size: 20,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (isRunning || isOvertime) ...[
                  Text(
                    isOvertime
                        ? (isRunning ? 'OVERTIME' : 'PAUSED · OVERTIME')
                        : '● RUNNING',
                    style: TextStyle(
                      color: color,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      letterSpacing: .5,
                    ),
                  ),
                  const SizedBox(height: 6),
                ],
                LayoutBuilder(
                  builder: (context, constraints) {
                    final stacked =
                        constraints.maxWidth < 290 ||
                        MediaQuery.textScalerOf(context).scale(14) > 18;
                    final detail = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          time,
                          style: TextStyle(
                            color: isOvertime
                                ? AppColors.error
                                : AppColors.text,
                            fontSize: isRunning ? 30 : 24,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isOvertime
                              ? 'Planned $plannedText · ${usedText ?? ''} used'
                              : 'Planned $plannedText',
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontSize: 12,
                          ),
                        ),
                        if (!isOvertime)
                          const Text(
                            'remaining',
                            style: TextStyle(
                              color: AppColors.secondary,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    );
                    final button = FilledButton.tonalIcon(
                      onPressed: isBusy ? null : onAction,
                      icon: Icon(
                        isRunning
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                        size: 20,
                      ),
                      label: Text(action),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(100, 48),
                      ),
                    );
                    return stacked
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              detail,
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.centerRight,
                                child: button,
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              Expanded(child: detail),
                              const SizedBox(width: 12),
                              button,
                            ],
                          );
                  },
                ),
                const SizedBox(height: 14),
                AppProgressBar(
                  progress: progress,
                  fillColor: isOvertime ? AppColors.error : categoryColor,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
