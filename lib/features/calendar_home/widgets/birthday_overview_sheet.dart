import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/character_birthdays.dart';
import '../../../providers/app_providers.dart';

/// 顯示《BanG Dream! 交織的樂章（Our Notes）》1～12 月角色生日一覽彈窗，點擊可直接跳轉月曆日期
Future<void> showBirthdayOverviewSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _BirthdayOverviewContent(),
  );
}

class _BirthdayOverviewContent extends ConsumerWidget {
  const _BirthdayOverviewContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final upcoming = CharacterBirthdays.nextUpcoming(now);
    final focusedYear = ref.watch(focusedMonthProvider).year;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
              child: Row(
                children: [
                  const Icon(Icons.cake_rounded, color: Color(0xFFEC407A)),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Our Notes 角色生日一覽',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    '共 ${CharacterBirthdays.all.length} 位',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            // 即將到來壽星橫幅
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: upcoming.character.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: upcoming.character.color.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.celebration_rounded,
                      size: 18,
                      color: upcoming.character.color,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        upcoming.daysUntil == 0
                            ? '今天是 ${upcoming.character.name}（${upcoming.character.band}）的生日！'
                            : '下一位壽星：${upcoming.character.monthDayLabel} ${upcoming.character.name}（還有 ${upcoming.daysUntil} 天）',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.builder(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                itemCount: 12,
                itemBuilder: (context, index) {
                  final month = index + 1;
                  final list = CharacterBirthdays.forMonth(month);
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 42,
                              child: Text(
                                '$month月',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.primary,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: list.map((char) {
                                  return ActionChip(
                                    avatar: CircleAvatar(
                                      backgroundColor: char.color,
                                      radius: 8,
                                    ),
                                    label: Text(
                                      '${char.month}.${char.day} ${char.name}',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    backgroundColor: char.color.withValues(
                                      alpha: 0.08,
                                    ),
                                    side: BorderSide(
                                      color: char.color.withValues(alpha: 0.35),
                                    ),
                                    onPressed: () {
                                      final targetDate = DateTime(
                                        focusedYear,
                                        char.month,
                                        char.day,
                                      );
                                      ref
                                          .read(focusedMonthProvider.notifier)
                                          .setMonth(targetDate);
                                      ref
                                          .read(selectedDateProvider.notifier)
                                          .selectDate(targetDate);
                                      Navigator.of(context).pop();
                                    },
                                  );
                                }).toList(),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }
}
