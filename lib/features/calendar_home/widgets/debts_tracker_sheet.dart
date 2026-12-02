import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/extra_feature_models.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';

/// 🤝「幫朋友代墊／誰欠我錢」待收與待還小清單：支援打勾結清時自動將錢補回／扣除個人錢包！
Future<void> showDebtsTrackerSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _DebtsTrackerContent(),
  );
}

class _DebtsTrackerContent extends ConsumerWidget {
  const _DebtsTrackerContent();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final debtsAsync = ref.watch(debtsProvider);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.76,
      minChildSize: 0.45,
      maxChildSize: 0.93,
      builder: (context, scrollController) {
        final allDebts = debtsAsync.value ?? const <DebtRecordModel>[];
        final pendingOwedToMe = allDebts
            .where((d) => !d.isSettled && d.direction == DebtDirection.owedToMe)
            .fold<int>(0, (s, d) => s + d.amount);
        final pendingIOwe = allDebts
            .where((d) => !d.isSettled && d.direction == DebtDirection.iOwe)
            .fold<int>(0, (s, d) => s + d.amount);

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
              padding: const EdgeInsets.fromLTRB(20, 12, 16, 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.handshake_rounded,
                    color: AppColors.primary,
                    size: 24,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '代墊與欠款小清單',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimaryColor,
                          ),
                        ),
                        Text(
                          '待收 ${Formatters.currency(pendingOwedToMe)} ｜ 待還 ${Formatters.currency(pendingIOwe)}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondaryColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => _showAddDebtDialog(context, ref),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('記一筆'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: debtsAsync.when(
                data: (debts) {
                  if (debts.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          '目前沒有任何未結清的代墊或欠款！幫同學買飲料、訂午餐都可以隨手記在這裡。',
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
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                    itemCount: debts.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, idx) {
                      final d = debts[idx];
                      final isOwedToMe = d.direction == DebtDirection.owedToMe;

                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: context.subtleBg,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: context.borderColor),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: d.isSettled,
                              activeColor: AppColors.income,
                              onChanged: (val) => _toggleSettle(
                                context,
                                ref,
                                d,
                                val ?? !d.isSettled,
                              ),
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isOwedToMe
                                        ? '${d.personName} 欠我 · ${d.itemNote}'
                                        : '我欠 ${d.personName} · ${d.itemNote}',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: d.isSettled
                                          ? context.textHintColor
                                          : context.textPrimaryColor,
                                      decoration: d.isSettled
                                          ? TextDecoration.lineThrough
                                          : null,
                                    ),
                                  ),
                                  Text(
                                    d.date,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: context.textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              Formatters.currency(d.amount),
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: d.isSettled
                                    ? context.textHintColor
                                    : (isOwedToMe
                                          ? AppColors.income
                                          : AppColors.expense),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: context.textHintColor,
                              ),
                              onPressed: () async {
                                await ref
                                    .read(extraFeaturesRepositoryProvider)
                                    .deleteDebt(d.id!);
                                ref
                                    .read(dataRevisionProvider.notifier)
                                    .notifyChanged();
                              },
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('載入錯誤：$e')),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<void> _toggleSettle(
    BuildContext context,
    WidgetRef ref,
    DebtRecordModel debt,
    bool settled,
  ) async {
    await ref
        .read(extraFeaturesRepositoryProvider)
        .setDebtSettled(debt.id!, settled);

    // 若剛剛打勾結清，自動將「收到還款」加回個人錢包，或將「已還錢」從個人錢包扣除！
    if (settled) {
      final categories = await ref
          .read(categoryRepositoryProvider)
          .getAllCategories();
      final isOwedToMe = debt.direction == DebtDirection.owedToMe;
      final targetType = isOwedToMe
          ? TransactionType.income
          : TransactionType.expense;
      final cat = categories.firstWhere(
        (c) => c.type == targetType,
        orElse: () => categories.first,
      );
      final today = DateTime.now();

      await ref
          .read(transactionRepositoryProvider)
          .insertTransaction(
            TransactionModel(
              amount: debt.amount,
              type: targetType,
              scope: ExpenseScope.personal,
              categoryId: cat.id!,
              itemNote: isOwedToMe
                  ? '收到${debt.personName}還款（${debt.itemNote}）'
                  : '歸還${debt.personName}（${debt.itemNote}）',
              date: Formatters.toDateKey(today),
              createdAt: today.toIso8601String(),
            ),
          );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isOwedToMe
                  ? '已結清並自動補回個人錢包 +${Formatters.currency(debt.amount)}！'
                  : '已結清並從個人錢包扣除 -${Formatters.currency(debt.amount)}！',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }

    ref.read(dataRevisionProvider.notifier).notifyChanged();
  }

  Future<void> _showAddDebtDialog(BuildContext context, WidgetRef ref) async {
    final personCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    DebtDirection direction = DebtDirection.owedToMe;
    bool deductAdvanceNow = true;

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text(
            '新增代墊／欠款紀錄',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<DebtDirection>(
                  segments: const [
                    ButtonSegment(
                      value: DebtDirection.owedToMe,
                      label: Text('別人欠我'),
                    ),
                    ButtonSegment(
                      value: DebtDirection.iOwe,
                      label: Text('我欠別人'),
                    ),
                  ],
                  selected: {direction},
                  onSelectionChanged: (s) {
                    setDialogState(() => direction = s.first);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: personCtrl,
                  autofocus: true,
                  decoration: InputDecoration(
                    labelText: '對象名字（如：阿明）',
                    filled: true,
                    fillColor: ctx.subtleBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: noteCtrl,
                  decoration: InputDecoration(
                    labelText: '什麼事？（如：代買飲料、午餐）',
                    filled: true,
                    fillColor: ctx.subtleBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: amtCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    labelText: '金額',
                    prefixText: '\$ ',
                    filled: true,
                    fillColor: ctx.subtleBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
                if (direction == DebtDirection.owedToMe) ...[
                  const SizedBox(height: 6),
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: deductAdvanceNow,
                    onChanged: (v) {
                      setDialogState(() => deductAdvanceNow = v ?? true);
                    },
                    title: const Text(
                      '同步從個人錢包先扣除這筆代墊金額',
                      style: TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                final person = personCtrl.text.trim();
                final note = noteCtrl.text.trim().isEmpty
                    ? '代墊分帳'
                    : noteCtrl.text.trim();
                final amt = int.tryParse(amtCtrl.text.trim()) ?? 0;
                if (person.isEmpty || amt <= 0) return;

                final today = DateTime.now();
                final todayKey = Formatters.toDateKey(today);

                await ref
                    .read(extraFeaturesRepositoryProvider)
                    .insertDebt(
                      DebtRecordModel(
                        personName: person,
                        itemNote: note,
                        amount: amt,
                        direction: direction,
                        date: todayKey,
                        createdAt: today.toIso8601String(),
                      ),
                    );

                if (direction == DebtDirection.owedToMe && deductAdvanceNow) {
                  final categories = await ref
                      .read(categoryRepositoryProvider)
                      .getAllCategories();
                  final expCat = categories.firstWhere(
                    (c) => c.type == TransactionType.expense,
                    orElse: () => categories.first,
                  );
                  await ref
                      .read(transactionRepositoryProvider)
                      .insertTransaction(
                        TransactionModel(
                          amount: amt,
                          type: TransactionType.expense,
                          scope: ExpenseScope.personal,
                          categoryId: expCat.id!,
                          itemNote: '幫$person代墊：$note',
                          date: todayKey,
                          createdAt: today.toIso8601String(),
                        ),
                      );
                }

                ref.read(dataRevisionProvider.notifier).notifyChanged();
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: const Text('儲存'),
            ),
          ],
        ),
      ),
    );
  }
}
