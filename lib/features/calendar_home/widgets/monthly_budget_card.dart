import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/app_providers.dart';

/// 每月個人預算進度條 ＋ 每日建議花費額度卡片
class MonthlyBudgetCard extends ConsumerWidget {
  const MonthlyBudgetCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budget = ref.watch(monthlyBudgetProvider).value ?? 0;
    final focusedMonth = ref.watch(focusedMonthProvider);
    final monthTotals = ref.watch(focusedMonthTotalsProvider).value;
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;

    final accentColor = Theme.of(context).colorScheme.primary;

    if (budget <= 0) {
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _showBudgetDialog(context, ref, budget),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: accentColor.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.track_changes_rounded,
                    size: 18,
                    color: accentColor,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '設定本月個人預算',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      Text(
                        '自動試算每天建議花費額度，月底不吃土',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '設定',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: accentColor,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 17, color: accentColor),
              ],
            ),
          ),
        ),
      );
    }

    final spent = monthTotals?.personalExpense ?? 0;
    final remaining = budget - spent;
    final ratio = (spent / budget).clamp(0.0, 1.0);
    final percentText = '${((spent / budget) * 100).round()}%';

    final now = DateTime.now();
    final daysInMonth = DateUtils.getDaysInMonth(
      focusedMonth.year,
      focusedMonth.month,
    );
    final int remainingDays;
    if (focusedMonth.year == now.year && focusedMonth.month == now.month) {
      remainingDays = (daysInMonth - now.day + 1).clamp(1, daysInMonth);
    } else if (focusedMonth.isAfter(DateTime(now.year, now.month, 1))) {
      remainingDays = daysInMonth;
    } else {
      remainingDays = 0;
    }

    final dailyAllowance = (remainingDays > 0 && remaining > 0)
        ? (remaining / remainingDays).floor()
        : 0;

    final Color barColor;
    if (remaining < 0 || ratio >= 0.95) {
      barColor = AppColors.expense;
    } else if (ratio >= 0.72) {
      barColor = const Color(0xFFF59E0B);
    } else {
      barColor = AppColors.income;
    }

    final String adviceLine;
    if (hidePersonal) {
      adviceLine = '已隱藏個人金額（點小眼睛可恢復顯示）';
    } else if (remaining < 0) {
      adviceLine = '本月已超支 ${Formatters.currency(remaining.abs())}，接下來記得省著花喔！';
    } else if (remainingDays > 0) {
      adviceLine =
          '距月底還有 $remainingDays 天 · 每日建議不超過 ${Formatters.currency(dailyAllowance)}';
    } else {
      adviceLine = '該月預算結餘 ${Formatters.currency(remaining)}';
    }

    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => _showBudgetDialog(context, ref, budget),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.track_changes_rounded, size: 17, color: barColor),
                  const SizedBox(width: 6),
                  Text(
                    '${focusedMonth.month} 月個人預算進度',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    hidePersonal
                        ? '\$ •••• / \$ ••••'
                        : '${Formatters.currency(spent)} / ${Formatters.currency(budget)} ($percentText)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: barColor,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.edit_outlined,
                    size: 14,
                    color: context.textHintColor,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: hidePersonal ? 0.0 : ratio,
                  minHeight: 8,
                  backgroundColor: context.subtleBg,
                  valueColor: AlwaysStoppedAnimation<Color>(barColor),
                ),
              ),
              const SizedBox(height: 7),
              Text(
                adviceLine,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: remaining < 0 && !hidePersonal
                      ? AppColors.expense
                      : context.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showBudgetDialog(
    BuildContext context,
    WidgetRef ref,
    int currentBudget,
  ) async {
    final ctrl = TextEditingController(
      text: currentBudget > 0 ? currentBudget.toString() : '',
    );
    const presets = [3000, 4500, 6000, 8000, 10000];

    final result = await showDialog<int>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              title: const Text(
                '設定每月個人預算',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '僅計算「個人花費」（不含公費），並自動算出距離月底每天建議上限：',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: dialogCtx.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final amount in presets)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          label: Text(Formatters.currency(amount)),
                          onPressed: () {
                            setDialogState(() {
                              ctrl.text = amount.toString();
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(
                      labelText: '每月預算金額（NT\$）',
                      hintText: '輸入 0 可關閉預算進度條',
                      prefixText: '\$ ',
                    ),
                  ),
                ],
              ),
              actions: [
                if (currentBudget > 0)
                  TextButton(
                    onPressed: () => Navigator.of(dialogCtx).pop(0),
                    child: const Text('清除預算'),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(null),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    final parsed = int.tryParse(ctrl.text.trim()) ?? 0;
                    Navigator.of(dialogCtx).pop(parsed);
                  },
                  child: const Text('儲存'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null) {
      await ref.read(monthlyBudgetProvider.notifier).setBudget(result);
    }
    ctrl.dispose();
  }
}
