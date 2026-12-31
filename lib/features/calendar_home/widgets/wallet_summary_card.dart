import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../providers/app_providers.dart';

/// 首頁頂部「雙錢包總覽卡片」：並排顯示「個人錢包剩餘」與「公費帳戶剩餘」，各自具備獨立「+ 加錢」按鈕！
class WalletSummaryCard extends ConsumerWidget {
  const WalletSummaryCard({super.key, required this.onTapAddMoney});

  final ValueChanged<ExpenseScope> onTapAddMoney;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final personalBalAsync = ref.watch(personalWalletBalanceProvider);
    final publicBalAsync = ref.watch(publicWalletBalanceProvider);
    final monthTotalsAsync = ref.watch(focusedMonthTotalsProvider);
    final focusedMonth = ref.watch(focusedMonthProvider);

    final personalBal = personalBalAsync.value ?? 0;
    final publicBal = publicBalAsync.value ?? 0;
    final monthTotals = monthTotalsAsync.value;
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;

    return Row(
      children: [
        // 左側：個人錢包卡片（附 👁️ 防偷看一鍵隱藏小眼睛按鈕）
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.personalBadge,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '個人錢包剩餘',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.textSecondaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(hidePersonalAmountsProvider.notifier)
                              .toggle();
                        },
                        child: Padding(
                          padding: const EdgeInsets.all(2),
                          child: Icon(
                            hidePersonal
                                ? Icons.visibility_off_rounded
                                : Icons.visibility_outlined,
                            size: 17,
                            color: context.textSecondaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      hidePersonal
                          ? '\$ ••••'
                          : Formatters.currency(personalBal),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: (!hidePersonal && personalBal < 0)
                            ? AppColors.expense
                            : context.textPrimaryColor,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    hidePersonal
                        ? '${focusedMonth.month}月花費 \$ ••••'
                        : '${focusedMonth.month}月花費 ${Formatters.currency(monthTotals?.personalExpense ?? 0)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: context.textHintColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () => onTapAddMoney(ExpenseScope.personal),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.income.withValues(
                          alpha: 0.14,
                        ),
                        foregroundColor: AppColors.income,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text(
                        '個人加錢',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        // 右側：公費帳戶卡片
        Expanded(
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: AppColors.publicBadge,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '公費目前剩餘',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.textSecondaryColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Formatters.currency(publicBal),
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: publicBal < 0
                            ? AppColors.expense
                            : (context.isDark
                                  ? const Color(0xFFA78BFA)
                                  : AppColors.publicBadge),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${focusedMonth.month}月公費 ${Formatters.currency(monthTotals?.publicExpense ?? 0)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: context.textHintColor,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () => onTapAddMoney(ExpenseScope.public),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.publicBadge.withValues(
                          alpha: 0.13,
                        ),
                        foregroundColor: AppColors.publicBadge,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(11),
                        ),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text(
                        '公費加錢',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
