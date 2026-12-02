import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';

/// 「加錢（收入）」底部面板：支援切換「個人錢包／公費帳戶」加錢，以及個人一鍵 +6,000 生活費
Future<void> showTopUpSheet(
  BuildContext context, {
  ExpenseScope initialScope = ExpenseScope.personal,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _TopUpSheetContent(initialScope: initialScope),
  );
}

class _TopUpSheetContent extends ConsumerStatefulWidget {
  const _TopUpSheetContent({required this.initialScope});
  final ExpenseScope initialScope;

  @override
  ConsumerState<_TopUpSheetContent> createState() => _TopUpSheetContentState();
}

class _TopUpSheetContentState extends ConsumerState<_TopUpSheetContent> {
  late ExpenseScope _scope;
  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  int? _selectedCategoryId;
  bool _saving = false;

  static const List<String> _publicQuickPhrases = [
    '領社團公費',
    '活動經費撥款',
    '報帳核銷入帳',
    '公費初始金額',
  ];

  @override
  void initState() {
    super.initState();
    _scope = widget.initialScope;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _saveIncome({
    required int amount,
    required int categoryId,
    required String note,
  }) async {
    if (_saving || amount <= 0) return;
    setState(() => _saving = true);

    try {
      final today = DateTime.now();
      final todayKey = Formatters.toDateKey(today);
      final defaultLabel = _scope == ExpenseScope.public ? '公費入帳' : '個人加錢';
      final tx = TransactionModel(
        amount: amount,
        type: TransactionType.income,
        scope: _scope,
        categoryId: categoryId,
        itemNote: note.trim().isEmpty ? defaultLabel : note.trim(),
        date: todayKey,
        createdAt: today.toIso8601String(),
      );

      await ref.read(transactionRepositoryProvider).insertTransaction(tx);
      ref.read(focusedMonthProvider.notifier).setMonth(today);
      ref.read(selectedDateProvider.notifier).selectDate(today);
      ref.read(dataRevisionProvider.notifier).notifyChanged();

      if (mounted) {
        final targetName = _scope == ExpenseScope.public ? '公費帳戶' : '個人錢包';
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '已存入$targetName +${Formatters.currency(amount)}（${tx.itemNote}）',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final quickAmountAsync = ref.watch(quickTopUpAmountProvider);
    final todayKey = Formatters.toDateKey(DateTime.now());
    final quickAmount = quickAmountAsync.value ?? 6000;
    final isPublic = _scope == ExpenseScope.public;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: categoriesAsync.when(
        data: (allCategories) {
          final incomeCategories = allCategories
              .where((c) => c.type == TransactionType.income)
              .toList(growable: false);
          final fallbackCat = incomeCategories.isNotEmpty
              ? incomeCategories.first
              : allCategories.first;
          final currentCatId = _selectedCategoryId ?? fallbackCat.id!;

          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isPublic ? '公費帳戶加錢' : '個人錢包加錢',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  Text(
                    '入帳日：今天（$todayKey）',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              // 切換：加到個人錢包 vs 加到公費帳戶
              SegmentedButton<ExpenseScope>(
                segments: const [
                  ButtonSegment(
                    value: ExpenseScope.personal,
                    icon: Icon(Icons.person_rounded, size: 17),
                    label: Text('加到個人錢包'),
                  ),
                  ButtonSegment(
                    value: ExpenseScope.public,
                    icon: Icon(Icons.groups_rounded, size: 17),
                    label: Text('加到公費帳戶'),
                  ),
                ],
                selected: {_scope},
                onSelectionChanged: (s) {
                  setState(() {
                    _scope = s.first;
                    _noteController.clear();
                  });
                },
              ),
              const SizedBox(height: 14),
              // 若為個人錢包，顯示 ⚡ 一鍵入帳 +6,000 生活費按鈕
              if (!isPublic) ...[
                FilledButton.icon(
                  onPressed: _saving
                      ? null
                      : () => _saveIncome(
                          amount: quickAmount,
                          categoryId: fallbackCat.id!,
                          note: '上學生活費',
                        ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.income,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.bolt_rounded),
                  label: Text(
                    '一鍵入帳 +${Formatters.currency(quickAmount)}（上學生活費）',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      Expanded(child: Divider()),
                      Padding(
                        padding: EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '或輸入自訂金額',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textHint,
                          ),
                        ),
                      ),
                      Expanded(child: Divider()),
                    ],
                  ),
                ),
              ],
              // 常用來源說明快選（依個人／公費自動切換對應快捷詞）
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: isPublic
                    ? _publicQuickPhrases.map((phrase) {
                        return ActionChip(
                          avatar: const Icon(
                            Icons.groups_rounded,
                            size: 15,
                            color: AppColors.publicBadge,
                          ),
                          label: Text(
                            phrase,
                            style: const TextStyle(fontSize: 12),
                          ),
                          backgroundColor: Colors.white,
                          side: const BorderSide(color: AppColors.cardBorder),
                          onPressed: () {
                            setState(() => _noteController.text = phrase);
                          },
                        );
                      }).toList()
                    : [
                        for (final cat in incomeCategories)
                          for (final phrase in cat.quickNotes)
                            ActionChip(
                              avatar: Icon(
                                cat.iconData,
                                size: 15,
                                color: cat.color,
                              ),
                              label: Text(
                                phrase,
                                style: const TextStyle(fontSize: 12),
                              ),
                              backgroundColor: Colors.white,
                              side: const BorderSide(
                                color: AppColors.cardBorder,
                              ),
                              onPressed: () {
                                setState(() {
                                  _selectedCategoryId = cat.id;
                                  _noteController.text = phrase;
                                });
                              },
                            ),
                      ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: TextField(
                      controller: _amountController,
                      autofocus: isPublic,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: '金額',
                        prefixText: '\$ ',
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 6,
                    child: TextField(
                      controller: _noteController,
                      decoration: InputDecoration(
                        labelText: isPublic ? '公費來源（如：領社團公費）' : '來源說明（如：零用錢）',
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: _saving
                    ? null
                    : () {
                        final amount =
                            int.tryParse(_amountController.text.trim()) ?? 0;
                        if (amount <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('請輸入大於 0 的加錢金額')),
                          );
                          return;
                        }
                        _saveIncome(
                          amount: amount,
                          categoryId: currentCatId,
                          note: _noteController.text,
                        );
                      },
                style: FilledButton.styleFrom(
                  backgroundColor: isPublic
                      ? AppColors.publicBadge
                      : AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  isPublic ? '確認存入公費帳戶' : '確認存入個人錢包',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          );
        },
        loading: () => const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (err, _) => Text('載入失敗：$err'),
      ),
    );
  }
}
