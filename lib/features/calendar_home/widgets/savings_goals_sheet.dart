import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/extra_feature_models.dart';
import '../../../providers/app_providers.dart';

/// 🎯 夢想存錢撲滿底部面板：投進撲滿的錢會從日常可用個人錢包獨立鎖定保管，避免不小心花掉！
Future<void> showSavingsGoalsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _SavingsGoalsContent(),
  );
}

class _SavingsGoalsContent extends ConsumerWidget {
  const _SavingsGoalsContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goalsAsync = ref.watch(savingsGoalsProvider);
    final totalLocked = ref.watch(totalPiggyLockedProvider).value ?? 0;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.72,
      minChildSize: 0.45,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Column(
          children: [
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
              child: Row(
                children: [
                  const Icon(
                    Icons.savings_rounded,
                    color: Color(0xFFEC407A),
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '夢想存錢撲滿',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimaryColor,
                          ),
                        ),
                        Text(
                          '目前共鎖入 ${Formatters.currency(totalLocked)}（已從日常可用錢包獨立保留）',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showCreateGoalDialog(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('開新撲滿'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: goalsAsync.when(
                data: (goals) {
                  if (goals.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          '還沒有建立撲滿！點右上角「開新撲滿」設定想買的周邊、門票或 3C 目標吧！',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: context.textHintColor,
                          ),
                        ),
                      ),
                    );
                  }

                  return ListView.separated(
                    controller: scrollController,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                    itemCount: goals.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, index) {
                      final goal = goals[index];
                      final pct = (goal.progress * 100).toStringAsFixed(0);
                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.subtleBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  goal.isCompleted
                                      ? Icons.emoji_events_rounded
                                      : Icons.flag_rounded,
                                  color: goal.color,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    goal.title,
                                    style: TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: context.textPrimaryColor,
                                    ),
                                  ),
                                ),
                                Text(
                                  '$pct%',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: goal.color,
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: '刪除撲滿（存款將退回可用錢包）',
                                  icon: Icon(
                                    Icons.delete_outline_rounded,
                                    size: 18,
                                    color: context.textHintColor,
                                  ),
                                  onPressed: () async {
                                    await ref
                                        .read(extraFeaturesRepositoryProvider)
                                        .deleteSavingsGoal(goal.id!);
                                    ref
                                        .read(dataRevisionProvider.notifier)
                                        .notifyChanged();
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                value: goal.progress,
                                minHeight: 8,
                                backgroundColor: context.cardBg,
                                color: goal.color,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '已存 ${Formatters.currency(goal.savedAmount)} / 目標 ${Formatters.currency(goal.targetAmount)}',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: context.textSecondaryColor,
                                    ),
                                  ),
                                ),
                                if (goal.savedAmount > 0)
                                  TextButton(
                                    onPressed: () => _showAdjustDialog(
                                      context,
                                      ref,
                                      goal,
                                      isDeposit: false,
                                    ),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                    ),
                                    child: const Text('取回'),
                                  ),
                                const SizedBox(width: 4),
                                FilledButton.tonalIcon(
                                  onPressed: () => _showAdjustDialog(
                                    context,
                                    ref,
                                    goal,
                                    isDeposit: true,
                                  ),
                                  style: FilledButton.styleFrom(
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  icon: const Icon(Icons.add_rounded, size: 16),
                                  label: const Text('投錢'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('載入失敗：$e')),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showCreateGoalDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    String chosenHex = '#EC407A';

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            '建立夢想存錢撲滿',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: '想買什麼？（如：演唱會門票、周邊）',
                  filled: true,
                  fillColor: ctx.subtleBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: targetCtrl,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: '目標金額',
                  prefixText: '\$ ',
                  filled: true,
                  fillColor: ctx.subtleBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: AppColors.categoryPaletteHex.take(6).map((hex) {
                  final c = AppColors.fromHex(hex);
                  return GestureDetector(
                    onTap: () => setDialogState(() => chosenHex = hex),
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: c,
                        shape: BoxShape.circle,
                        border: chosenHex == hex
                            ? Border.all(
                                color: ctx.textPrimaryColor,
                                width: 2.5,
                              )
                            : null,
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                final title = titleCtrl.text.trim();
                final target = int.tryParse(targetCtrl.text.trim()) ?? 0;
                if (title.isEmpty || target <= 0) return;
                await ref
                    .read(extraFeaturesRepositoryProvider)
                    .insertSavingsGoal(
                      SavingsGoalModel(
                        title: title,
                        targetAmount: target,
                        colorHex: chosenHex,
                        createdAt: DateTime.now().toIso8601String(),
                      ),
                    );
                ref.read(dataRevisionProvider.notifier).notifyChanged();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('建立'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAdjustDialog(
    BuildContext context,
    WidgetRef ref,
    SavingsGoalModel goal, {
    required bool isDeposit,
  }) async {
    final amtCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isDeposit ? '投錢進「${goal.title}」' : '從「${goal.title}」取回',
          style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: amtCtrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: isDeposit ? '投入金額（將從可用錢包鎖入撲滿）' : '取回金額（將退回日常可用錢包）',
            prefixText: '\$ ',
            filled: true,
            fillColor: ctx.subtleBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final amt = int.tryParse(amtCtrl.text.trim()) ?? 0;
              if (amt <= 0) return;
              await ref
                  .read(extraFeaturesRepositoryProvider)
                  .adjustSavingsGoalAmount(goal.id!, isDeposit ? amt : -amt);
              ref.read(dataRevisionProvider.notifier).notifyChanged();
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: Text(isDeposit ? '確認投入' : '確認取回'),
          ),
        ],
      ),
    );
  }
}
