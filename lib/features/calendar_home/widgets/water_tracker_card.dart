import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/app_providers.dart';

/// 當日喝水紀錄清爽卡片：一鍵 `+1 杯` / `-1` 或直接點水滴圖示記錄喝水杯數
class WaterTrackerCard extends ConsumerWidget {
  const WaterTrackerCard({super.key});

  static const Color waterColor = Color(0xFF0EA5E9);

  Future<void> _setCups(WidgetRef ref, String dateKey, int newCups) async {
    HapticFeedback.lightImpact();
    await ref.read(waterRepositoryProvider).setCups(dateKey, newCups);
    ref.read(dataRevisionProvider.notifier).notifyChanged();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final dateKey = Formatters.toDateKey(selectedDate);
    final cupsAsync = ref.watch(selectedDateWaterCupsProvider);
    final goalAsync = ref.watch(waterDailyGoalProvider);

    final cups = cupsAsync.value ?? 0;
    final goal = goalAsync.value ?? 4;
    final reachedGoal = cups >= goal;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: waterColor.withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.water_drop_rounded,
                    size: 18,
                    color: waterColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '當日喝水紀錄',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          if (reachedGoal) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.income.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                '達標！',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.income,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      Text(
                        '已喝 $cups / $goal 杯',
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondaryColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                // -1 按鈕
                IconButton.outlined(
                  onPressed: cups > 0
                      ? () => _setCups(ref, dateKey, cups - 1)
                      : null,
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.remove_rounded, size: 18),
                  tooltip: '減少一杯',
                ),
                const SizedBox(width: 6),
                // +1 杯 按鈕
                FilledButton.tonalIcon(
                  onPressed: () => _setCups(ref, dateKey, cups + 1),
                  style: FilledButton.styleFrom(
                    backgroundColor: waterColor.withValues(alpha: 0.14),
                    foregroundColor: waterColor,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text(
                    '1 杯',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 互動式水滴進度列（可直接點第幾顆水滴快速設定杯數）
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: List.generate(goal > cups ? goal : cups, (index) {
                final cupNumber = index + 1;
                final filled = cupNumber <= cups;
                return GestureDetector(
                  onTap: () {
                    final target = (cups == cupNumber)
                        ? cupNumber - 1
                        : cupNumber;
                    _setCups(ref, dateKey, target);
                  },
                  child: Icon(
                    filled
                        ? Icons.water_drop_rounded
                        : Icons.water_drop_outlined,
                    size: 22,
                    color: filled
                        ? waterColor
                        : AppColors.textHint.withValues(alpha: 0.45),
                  ),
                );
              }),
            ),
          ],
        ),
      ),
    );
  }
}
