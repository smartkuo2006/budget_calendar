import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/event_model.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';

/// 極簡流記帳輸入面板（支援新增與編輯）：
/// - 頂部切換「個人／公費」
/// - 點選「搭公車、搭捷運、買午餐」常用詞自動選好分類並帶入文字（不帶預設金額）
/// - 可選填綁定當日備忘 (`event_id`)
/// - 內建清爽數字鍵盤快速輸入金額
Future<void> showTransactionEntrySheet(
  BuildContext context, {
  TransactionModel? existing,
  int? preselectedEventId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => _TransactionEntrySheetContent(
      existing: existing,
      preselectedEventId: preselectedEventId,
    ),
  );
}

class _TransactionEntrySheetContent extends ConsumerStatefulWidget {
  const _TransactionEntrySheetContent({this.existing, this.preselectedEventId});

  final TransactionModel? existing;
  final int? preselectedEventId;

  @override
  ConsumerState<_TransactionEntrySheetContent> createState() =>
      _TransactionEntrySheetContentState();
}

class _TransactionEntrySheetContentState
    extends ConsumerState<_TransactionEntrySheetContent> {
  late ExpenseScope _scope;
  late TransactionType _type;
  late String _amountDigits;
  late final TextEditingController _noteController;
  final FocusNode _noteFocusNode = FocusNode();
  int? _selectedCategoryId;
  int? _selectedEventId;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _scope = ex?.scope ?? ExpenseScope.personal;
    _type = ex?.type ?? TransactionType.expense;
    _amountDigits = ex != null ? ex.amount.toString() : '';
    _noteController = TextEditingController(text: ex?.itemNote ?? '');
    _selectedCategoryId = ex?.categoryId;
    _selectedEventId = ex?.eventId ?? widget.preselectedEventId;
    _noteFocusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _noteController.dispose();
    _noteFocusNode.dispose();
    super.dispose();
  }

  void _onDigitTap(String digit) {
    HapticFeedback.selectionClick();
    setState(() {
      if (_amountDigits.isEmpty && (digit == '0' || digit == '00')) {
        return;
      }
      final next = '$_amountDigits$digit';
      // 上限 9 位數防溢位
      if (next.length <= 9) {
        _amountDigits = next;
      }
    });
  }

  void _onBackspace() {
    HapticFeedback.selectionClick();
    if (_amountDigits.isEmpty) return;
    setState(() {
      _amountDigits = _amountDigits.substring(0, _amountDigits.length - 1);
    });
  }

  Future<void> _save(CategoryModel activeCategory) async {
    if (_saving) return;
    final amount = int.tryParse(_amountDigits) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請先按數字鍵盤輸入消費金額')));
      return;
    }

    setState(() => _saving = true);
    try {
      final selectedDate = ref.read(selectedDateProvider);
      final dateStr =
          widget.existing?.date ?? Formatters.toDateKey(selectedDate);
      final noteText = _noteController.text.trim().isEmpty
          ? activeCategory.name
          : _noteController.text.trim();

      final repo = ref.read(transactionRepositoryProvider);
      if (widget.existing == null) {
        await repo.insertTransaction(
          TransactionModel(
            amount: amount,
            type: _type,
            scope: _scope,
            categoryId: activeCategory.id!,
            eventId: _selectedEventId,
            itemNote: noteText,
            date: dateStr,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
      } else {
        await repo.updateTransaction(
          TransactionModel(
            id: widget.existing!.id,
            amount: amount,
            type: _type,
            scope: _scope,
            categoryId: activeCategory.id!,
            eventId: _selectedEventId,
            itemNote: noteText,
            date: dateStr,
            createdAt: widget.existing!.createdAt,
          ),
        );
      }

      ref.read(dataRevisionProvider.notifier).notifyChanged();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _deleteExisting() async {
    final ex = widget.existing;
    if (ex?.id == null || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(transactionRepositoryProvider).deleteTransaction(ex!.id!);
      ref.read(dataRevisionProvider.notifier).notifyChanged();
      if (mounted) Navigator.of(context).pop();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final dayEventsAsync = ref.watch(selectedDateEventsProvider);
    final dayEvents = dayEventsAsync.value ?? const <EventModel>[];
    final keyboardOpen = MediaQuery.of(context).viewInsets.bottom > 0;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SafeArea(
        top: false,
        child: categoriesAsync.when(
          data: (allCategories) {
            final filteredCategories = allCategories
                .where((c) => c.type == _type)
                .toList(growable: false);
            final activeCategory = filteredCategories.firstWhere(
              (c) => c.id == _selectedCategoryId,
              orElse: () => filteredCategories.first,
            );

            final parsedAmount = int.tryParse(_amountDigits) ?? 0;

            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 頂部列：個人 / 公費 切換 ＋ 刪除按鈕（編輯模式）
                  Row(
                    children: [
                      Expanded(
                        child: SegmentedButton<ExpenseScope>(
                          segments: [
                            ButtonSegment(
                              value: ExpenseScope.personal,
                              icon: const Icon(Icons.person_rounded, size: 17),
                              label: Text(
                                _type == TransactionType.income
                                    ? '個人加錢'
                                    : '個人消費',
                              ),
                            ),
                            ButtonSegment(
                              value: ExpenseScope.public,
                              icon: const Icon(Icons.groups_rounded, size: 17),
                              label: Text(
                                _type == TransactionType.income
                                    ? '公費加錢'
                                    : '公費開銷',
                              ),
                            ),
                          ],
                          selected: {_scope},
                          onSelectionChanged: (selection) {
                            setState(() => _scope = selection.first);
                          },
                          style: const ButtonStyle(
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ),
                      if (widget.existing != null) ...[
                        const SizedBox(width: 8),
                        IconButton(
                          onPressed: _deleteExisting,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.expense,
                          ),
                          tooltip: '刪除此筆帳目',
                        ),
                      ],
                    ],
                  ),
                  if (_type == TransactionType.expense &&
                      _scope == ExpenseScope.public)
                    const Padding(
                      padding: EdgeInsets.only(top: 6),
                      child: Text(
                        '💡 公費將獨立統計，不會扣掉你的個人錢包剩餘總額',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.publicBadge,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  // 金額大顯示框 ＋「做什麼事」輸入欄
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.cardBorder),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: activeCategory.color.withValues(
                            alpha: 0.16,
                          ),
                          child: Icon(
                            activeCategory.iconData,
                            color: activeCategory.color,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _noteController,
                            focusNode: _noteFocusNode,
                            decoration: InputDecoration(
                              hintText: '做什麼事？（如：搭公車、買午餐）',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textHint,
                              ),
                              isDense: true,
                              border: InputBorder.none,
                              suffixIcon:
                                  _noteController.text.trim().isNotEmpty &&
                                      !activeCategory.quickNotes.contains(
                                        _noteController.text.trim(),
                                      )
                                  ? IconButton(
                                      tooltip: '將此說明加入常用詞',
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(
                                        Icons.bookmark_add_outlined,
                                        size: 18,
                                        color: AppColors.primary,
                                      ),
                                      onPressed: () async {
                                        final word = _noteController.text
                                            .trim();
                                        await ref
                                            .read(categoryRepositoryProvider)
                                            .addQuickNote(
                                              activeCategory.id!,
                                              word,
                                            );
                                        ref
                                            .read(dataRevisionProvider.notifier)
                                            .notifyChanged();
                                        if (context.mounted) {
                                          ScaffoldMessenger.of(
                                            context,
                                          ).showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '已將「$word」加入「${activeCategory.name}」常用詞！',
                                              ),
                                            ),
                                          );
                                        }
                                      },
                                    )
                                  : null,
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          Formatters.currency(parsedAmount),
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            color: parsedAmount == 0
                                ? AppColors.textHint
                                : (_type == TransactionType.income
                                      ? AppColors.income
                                      : (_scope == ExpenseScope.public
                                            ? AppColors.publicBadge
                                            : AppColors.textPrimary)),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 彩色分類橫向圖示列
                  SizedBox(
                    height: 66,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: filteredCategories.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final cat = filteredCategories[index];
                        final selected = cat.id == activeCategory.id;
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setState(() => _selectedCategoryId = cat.id);
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? cat.color.withValues(alpha: 0.15)
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: selected
                                    ? cat.color
                                    : AppColors.cardBorder,
                                width: selected ? 1.5 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(cat.iconData, size: 22, color: cat.color),
                                const SizedBox(height: 3),
                                Text(
                                  cat.name,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: selected
                                        ? FontWeight.w800
                                        : FontWeight.w600,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  // 常用詞一鍵快選（只帶入文字與分類，不帶預設金額！）
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        // 優先列出目前選取分類的常用詞，接著列出其他分類常用詞供一鍵跨分類快選
                        for (final cat in [
                          activeCategory,
                          ...filteredCategories.where(
                            (c) => c.id != activeCategory.id,
                          ),
                        ])
                          for (final phrase in cat.quickNotes)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ActionChip(
                                visualDensity: VisualDensity.compact,
                                avatar: CircleAvatar(
                                  backgroundColor: Colors.transparent,
                                  child: Icon(
                                    cat.iconData,
                                    size: 13,
                                    color: cat.color,
                                  ),
                                ),
                                label: Text(
                                  phrase,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: _noteController.text == phrase
                                        ? FontWeight.w800
                                        : FontWeight.w500,
                                  ),
                                ),
                                backgroundColor: _noteController.text == phrase
                                    ? cat.color.withValues(alpha: 0.15)
                                    : Colors.white,
                                side: BorderSide(
                                  color: _noteController.text == phrase
                                      ? cat.color
                                      : AppColors.cardBorder,
                                ),
                                onPressed: () {
                                  FocusScope.of(context).unfocus();
                                  setState(() {
                                    _selectedCategoryId = cat.id;
                                    _noteController.text = phrase;
                                  });
                                },
                              ),
                            ),
                      ],
                    ),
                  ),
                  // 選填綁定當日備忘／活動（當日有備忘或原本已綁定時顯示）
                  if (dayEvents.isNotEmpty || _selectedEventId != null) ...[
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          const Icon(
                            Icons.link_rounded,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                          const SizedBox(width: 6),
                          const Text(
                            '歸屬備忘：',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          ChoiceChip(
                            label: const Text(
                              '不綁定',
                              style: TextStyle(fontSize: 11.5),
                            ),
                            selected: _selectedEventId == null,
                            visualDensity: VisualDensity.compact,
                            onSelected: (_) {
                              setState(() => _selectedEventId = null);
                            },
                          ),
                          const SizedBox(width: 6),
                          ...dayEvents.map((ev) {
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(
                                  ev.title,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                selected: _selectedEventId == ev.id,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) {
                                  setState(() => _selectedEventId = ev.id);
                                },
                              ),
                            );
                          }),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  // 當系統文字鍵盤未開啟時，顯示清爽自訂數字鍵盤；若正在打字則顯示收合鍵盤與儲存鈕
                  if (keyboardOpen)
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => FocusScope.of(context).unfocus(),
                          icon: const Icon(Icons.dialpad_rounded, size: 18),
                          label: const Text('切換數字鍵盤'),
                        ),
                        const Spacer(),
                        FilledButton.icon(
                          onPressed: _saving
                              ? null
                              : () => _save(activeCategory),
                          icon: const Icon(Icons.check_rounded),
                          label: const Text('完成記帳'),
                        ),
                      ],
                    )
                  else
                    _NumericKeypad(
                      onDigit: _onDigitTap,
                      onBackspace: _onBackspace,
                      onSubmit: () => _save(activeCategory),
                      saving: _saving,
                    ),
                ],
              ),
            );
          },
          loading: () => const SizedBox(
            height: 200,
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (err, _) => Padding(
            padding: const EdgeInsets.all(24),
            child: Text('載入失敗：$err'),
          ),
        ),
      ),
    );
  }
}

class _NumericKeypad extends StatelessWidget {
  const _NumericKeypad({
    required this.onDigit,
    required this.onBackspace,
    required this.onSubmit,
    required this.saving,
  });

  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final bool saving;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            _KeyBtn(label: '7', onTap: () => onDigit('7')),
            const SizedBox(width: 8),
            _KeyBtn(label: '8', onTap: () => onDigit('8')),
            const SizedBox(width: 8),
            _KeyBtn(label: '9', onTap: () => onDigit('9')),
            const SizedBox(width: 8),
            _KeyIconBtn(icon: Icons.backspace_outlined, onTap: onBackspace),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _KeyBtn(label: '4', onTap: () => onDigit('4')),
            const SizedBox(width: 8),
            _KeyBtn(label: '5', onTap: () => onDigit('5')),
            const SizedBox(width: 8),
            _KeyBtn(label: '6', onTap: () => onDigit('6')),
            const SizedBox(width: 8),
            _KeyBtn(label: '00', onTap: () => onDigit('00')),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _KeyBtn(label: '1', onTap: () => onDigit('1')),
            const SizedBox(width: 8),
            _KeyBtn(label: '2', onTap: () => onDigit('2')),
            const SizedBox(width: 8),
            _KeyBtn(label: '3', onTap: () => onDigit('3')),
            const SizedBox(width: 8),
            _KeyBtn(label: '0', onTap: () => onDigit('0')),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton.icon(
            onPressed: saving ? null : onSubmit,
            style: FilledButton.styleFrom(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            icon: const Icon(Icons.check_rounded, size: 20),
            label: const Text(
              '完成記帳',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

class _KeyBtn extends StatelessWidget {
  const _KeyBtn({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Center(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _KeyIconBtn extends StatelessWidget {
  const _KeyIconBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 46,
            child: Center(
              child: Icon(icon, size: 20, color: AppColors.textSecondary),
            ),
          ),
        ),
      ),
    );
  }
}
