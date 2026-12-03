import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/foreign_and_fortune_models.dart';
import '../../../providers/app_providers.dart';
import 'foreign_transaction_sheet.dart';

/// 外幣模式專屬「當日外幣收支明細卡片」：支援點擊編輯、長按複製到今天再記或刪除
class ForeignTransactionsCard extends ConsumerWidget {
  const ForeignTransactionsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final config =
        ref.watch(foreignCurrencyConfigProvider).value ??
        ForeignCurrencyConfig.defaultJpy;
    final listAsync = ref.watch(selectedDateForeignTransactionsProvider);
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;

    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final selectedMidnight = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
    final isFuture = selectedMidnight.isAfter(todayMidnight);
    final items = listAsync.value ?? const <ForeignTransactionModel>[];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.currency_yen_rounded,
                  size: 18,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  '當日外幣明細（${config.code}）',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                const Spacer(),
                Text(
                  '共 ${items.length} 筆',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: context.textSecondaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (isFuture && items.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: context.subtleBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '未來日期無法預先記帳，點右下角可回到今天記外幣帳',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: context.textSecondaryColor,
                  ),
                ),
              )
            else if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Center(
                  child: Text(
                    '這天還沒有 ${config.code} 外幣收支紀錄',
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ),
              )
            else
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) Divider(height: 12, color: context.borderColor),
                _ForeignTxRow(
                  tx: items[i],
                  symbol: config.symbol,
                  hidePersonal: hidePersonal,
                  onTap: () =>
                      showForeignTransactionSheet(context, editingTx: items[i]),
                  onLongPress: () => _showActionMenu(context, ref, items[i]),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Future<void> _showActionMenu(
    BuildContext context,
    WidgetRef ref,
    ForeignTransactionModel tx,
  ) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetCtx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.copy_rounded),
              title: const Text('複製到今天再記一筆'),
              onTap: () => Navigator.of(sheetCtx).pop('clone_today'),
            ),
            ListTile(
              leading: const Icon(Icons.edit_rounded),
              title: const Text('編輯這筆外幣帳目'),
              onTap: () => Navigator.of(sheetCtx).pop('edit'),
            ),
            ListTile(
              leading: const Icon(
                Icons.delete_outline_rounded,
                color: AppColors.expense,
              ),
              title: const Text(
                '刪除此筆紀錄',
                style: TextStyle(color: AppColors.expense),
              ),
              onTap: () => Navigator.of(sheetCtx).pop('delete'),
            ),
          ],
        ),
      ),
    );

    if (!context.mounted || action == null) return;

    if (action == 'edit') {
      await showForeignTransactionSheet(context, editingTx: tx);
      return;
    }

    if (action == 'delete' && tx.id != null) {
      await ref.read(foreignLedgerRepositoryProvider).deleteTransaction(tx.id!);
      ref.read(dataRevisionProvider.notifier).notifyChanged();
      return;
    }

    if (action == 'clone_today') {
      final today = DateTime.now();
      final todayKey = Formatters.toDateKey(today);
      final cloned = ForeignTransactionModel(
        amount: tx.amount,
        type: tx.type,
        currencyCode: tx.currencyCode,
        exchangeRate: tx.exchangeRate,
        twdEquivalent: tx.twdEquivalent,
        itemNote: tx.itemNote,
        categoryTag: tx.categoryTag,
        date: todayKey,
        createdAt: today.toIso8601String(),
      );
      await ref.read(foreignLedgerRepositoryProvider).insertTransaction(cloned);
      if (!isSameDay(ref.read(selectedDateProvider), today)) {
        ref.read(focusedMonthProvider.notifier).setMonth(today);
        ref.read(selectedDateProvider.notifier).selectDate(today);
      }
      ref.read(dataRevisionProvider.notifier).notifyChanged();
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已複製此筆外幣帳目到今天！')));
      }
    }
  }
}

class _ForeignTxRow extends StatelessWidget {
  const _ForeignTxRow({
    required this.tx,
    required this.symbol,
    required this.hidePersonal,
    required this.onTap,
    required this.onLongPress,
  });

  final ForeignTransactionModel tx;
  final String symbol;
  final bool hidePersonal;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final isExpense = tx.type == TransactionType.expense;
    final amountColor = isExpense ? AppColors.expense : AppColors.income;
    final sign = isExpense ? '-' : '+';

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      onLongPress: onLongPress,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              decoration: BoxDecoration(
                color: amountColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                tx.categoryTag,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: amountColor,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tx.itemNote.isEmpty ? tx.categoryTag : tx.itemNote,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: context.textPrimaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    hidePersonal
                        ? '≈ NT\$ ••••'
                        : '≈ ${Formatters.currency(tx.twdEquivalent)} (匯率 ${tx.exchangeRate})',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              hidePersonal
                  ? '$sign$symbol ••••'
                  : '$sign$symbol ${Formatters.compactNumber(tx.amount)}',
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: hidePersonal ? context.textSecondaryColor : amountColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
