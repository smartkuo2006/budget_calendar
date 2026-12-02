import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/app_providers.dart';

/// 過去（如昨天）尚未打勾完成的待辦事項「一鍵順延到今天」貼心提示橫幅
class OverdueRolloverBanner extends ConsumerWidget {
  const OverdueRolloverBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dismissed = ref.watch(dismissedOverdueBannerProvider);
    if (dismissed) return const SizedBox.shrink();

    final overdueAsync = ref.watch(overdueEventsProvider);
    final overdueList = overdueAsync.value ?? const [];
    if (overdueList.isEmpty) return const SizedBox.shrink();

    final sampleTitle = overdueList.first.title;
    final count = overdueList.length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
        decoration: BoxDecoration(
          color: AppColors.memoDot.withValues(
            alpha: context.isDark ? 0.16 : 0.10,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.memoDot.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.update_rounded,
              color: AppColors.memoDot,
              size: 21,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '先前有 $count 項未完成待辦，要移到今天繼續做嗎？',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  Text(
                    count == 1
                        ? '待辦：「$sampleTitle」（${overdueList.first.date}）'
                        : '包含「$sampleTitle」等 $count 項未勾選事項',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.textSecondaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            FilledButton.tonal(
              onPressed: () async {
                final today = DateTime.now();
                final todayKey = Formatters.toDateKey(today);
                final ids = overdueList
                    .map((e) => e.id)
                    .whereType<int>()
                    .toList(growable: false);
                await ref
                    .read(eventRepositoryProvider)
                    .rolloverEventsToDate(ids, todayKey);
                ref.read(focusedMonthProvider.notifier).setMonth(today);
                ref.read(selectedDateProvider.notifier).selectDate(today);
                ref.read(dataRevisionProvider.notifier).notifyChanged();

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('已將 $count 項未完成待辦順延到今天！'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                }
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.memoDot,
                foregroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                '順延到今天',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              visualDensity: VisualDensity.compact,
              tooltip: '暫時隱藏',
              icon: Icon(
                Icons.close_rounded,
                size: 17,
                color: context.textSecondaryColor,
              ),
              onPressed: () {
                ref.read(dismissedOverdueBannerProvider.notifier).dismiss();
              },
            ),
          ],
        ),
      ),
    );
  }
}
