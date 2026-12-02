import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/backup/receipt_image_helper.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/quick_math_evaluator.dart';
import '../../../models/category_model.dart';
import '../../../models/event_model.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';

/// 極簡流記帳輸入面板（v1.1 升級版）：
/// - 新增帳目嚴格限定記錄於「今天當天」（防止誤記到未來日期）
/// - 內建數字鍵盤支援「+ / - 順手算」（如輸入 `39+25` 即時算出 `$64`）
/// - 完整支援淺色與護眼深色模式
Future<void> showTransactionEntrySheet(
  BuildContext context, {
  TransactionModel? existing,
  int? preselectedEventId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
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
  late String _expression;
  late final TextEditingController _noteController;
  final FocusNode _noteFocusNode = FocusNode();
  int? _selectedCategoryId;
  int? _selectedEventId;
  String? _receiptPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _scope = ex?.scope ?? ExpenseScope.personal;
    _type = ex?.type ?? TransactionType.expense;
    _expression = ex != null ? ex.amount.toString() : '';
    _noteController = TextEditingController(text: ex?.itemNote ?? '');
    _selectedCategoryId = ex?.categoryId;
    _selectedEventId = ex?.eventId ?? widget.preselectedEventId;
    _receiptPath = ex?.receiptPath;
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
      // 取得目前最後一段數字，避免開頭輸入多餘的 0
      final lastOpIdx = _expression.lastIndexOf(RegExp(r'[+-]'));
      final currentSegment = lastOpIdx == -1
          ? _expression
          : _expression.substring(lastOpIdx + 1);

      if (currentSegment.isEmpty && (digit == '0' || digit == '00')) {
        return;
      }
      if (currentSegment.length >= 8) return;
      _expression = '$_expression$digit';
    });
  }

  void _onOperatorTap(String op) {
    HapticFeedback.selectionClick();
    if (_expression.isEmpty) return;
    setState(() {
      if (_expression.endsWith('+') || _expression.endsWith('-')) {
        _expression = '${_expression.substring(0, _expression.length - 1)}$op';
      } else {
        _expression = '$_expression$op';
      }
    });
  }

  void _onEqualsTap() {
    HapticFeedback.selectionClick();
    if (_expression.isEmpty) return;
    final val = QuickMathEvaluator.evaluate(_expression);
    setState(() {
      _expression = val > 0 ? val.toString() : '';
    });
  }

  void _onClearTap() {
    HapticFeedback.selectionClick();
    setState(() => _expression = '');
  }

  void _onBackspace() {
    HapticFeedback.selectionClick();
    if (_expression.isEmpty) return;
    setState(() {
      _expression = _expression.substring(0, _expression.length - 1);
    });
  }

  Future<void> _save(CategoryModel activeCategory) async {
    if (_saving) return;
    final amount = QuickMathEvaluator.evaluate(_expression);
    if (amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('計算後的金額需大於 0 元')));
      return;
    }

    setState(() => _saving = true);
    try {
      final today = DateTime.now();
      final todayKey = Formatters.toDateKey(today);
      // 新增記帳一律固定記在「今天當天」，不可記到未來或其他日期！
      final dateStr = widget.existing?.date ?? todayKey;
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
            receiptPath: _receiptPath,
            date: dateStr,
            createdAt: today.toIso8601String(),
          ),
        );
        // 若原本月曆停在其他日期，記完帳自動切回今天方便馬上確認
        ref.read(focusedMonthProvider.notifier).setMonth(today);
        ref.read(selectedDateProvider.notifier).selectDate(today);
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
            receiptPath: _receiptPath,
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
    final todayKey = Formatters.toDateKey(DateTime.now());
    final targetDateKey = widget.existing?.date ?? todayKey;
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

            final parsedAmount = QuickMathEvaluator.evaluate(_expression);
            final showFormula = QuickMathEvaluator.hasOperator(_expression);

            return FutureBuilder<List<EventModel>>(
              future: ref
                  .read(eventRepositoryProvider)
                  .getEventsByDate(targetDateKey),
              builder: (context, evSnapshot) {
                final dayEvents = evSnapshot.data ?? const <EventModel>[];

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
                            color: context.borderColor,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      // 頂部列：個人 / 公費 切換 ＋ 當天記帳標示 ＋ 刪除按鈕
                      Row(
                        children: [
                          Expanded(
                            child: SegmentedButton<ExpenseScope>(
                              segments: [
                                ButtonSegment(
                                  value: ExpenseScope.personal,
                                  icon: const Icon(
                                    Icons.person_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                    _type == TransactionType.income
                                        ? '個人加錢'
                                        : '個人消費',
                                  ),
                                ),
                                ButtonSegment(
                                  value: ExpenseScope.public,
                                  icon: const Icon(
                                    Icons.groups_rounded,
                                    size: 17,
                                  ),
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
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.existing == null
                                    ? '📅 今天（$todayKey）'
                                    : '📅 帳目日：$targetDateKey',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.textSecondaryColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            // 📷 附上收據／發票照片按鈕（公費核銷或大筆消費超實用）
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(
                                _receiptPath != null
                                    ? Icons.check_circle_rounded
                                    : Icons.camera_alt_outlined,
                                size: 15,
                                color: _receiptPath != null
                                    ? AppColors.income
                                    : context.textSecondaryColor,
                              ),
                              label: Text(
                                _receiptPath != null ? '已附收據（點此重選）' : '附收據照片',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.textPrimaryColor,
                                ),
                              ),
                              backgroundColor: context.cardBg,
                              side: BorderSide(color: context.borderColor),
                              onPressed: () async {
                                final saved = await pickAndSaveReceiptImage();
                                if (saved != null && mounted) {
                                  setState(() => _receiptPath = saved);
                                }
                              },
                            ),
                            if (_receiptPath != null)
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: '移除收據照片',
                                icon: const Icon(Icons.close_rounded, size: 16),
                                onPressed: () {
                                  setState(() => _receiptPath = null);
                                },
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      // 金額大顯示框（含算式預覽）＋「做什麼事」輸入欄
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: context.subtleBg,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.borderColor),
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
                                style: TextStyle(
                                  color: context.textPrimaryColor,
                                  fontSize: 14,
                                ),
                                decoration: InputDecoration(
                                  hintText: '做什麼事？（如：搭公車、買午餐）',
                                  hintStyle: TextStyle(
                                    fontSize: 13,
                                    color: context.textHintColor,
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
                                                .read(
                                                  categoryRepositoryProvider,
                                                )
                                                .addQuickNote(
                                                  activeCategory.id!,
                                                  word,
                                                );
                                            ref
                                                .read(
                                                  dataRevisionProvider.notifier,
                                                )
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
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                if (showFormula)
                                  Text(
                                    '${QuickMathEvaluator.formatExpression(_expression)} =',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                      color: context.textSecondaryColor,
                                    ),
                                  ),
                                Text(
                                  Formatters.currency(parsedAmount),
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    color: parsedAmount <= 0
                                        ? context.textHintColor
                                        : (_type == TransactionType.income
                                              ? AppColors.income
                                              : (_scope == ExpenseScope.public
                                                    ? AppColors.publicBadge
                                                    : context
                                                          .textPrimaryColor)),
                                  ),
                                ),
                              ],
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
                                      ? cat.color.withValues(alpha: 0.18)
                                      : context.cardBg,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: selected
                                        ? cat.color
                                        : context.borderColor,
                                    width: selected ? 1.5 : 1,
                                  ),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      cat.iconData,
                                      size: 22,
                                      color: cat.color,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      cat.name,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: context.textPrimaryColor,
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
                      // 常用詞一鍵快選
                      SizedBox(
                        height: 36,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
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
                                        color: context.textPrimaryColor,
                                        fontWeight:
                                            _noteController.text == phrase
                                            ? FontWeight.w800
                                            : FontWeight.w500,
                                      ),
                                    ),
                                    backgroundColor:
                                        _noteController.text == phrase
                                        ? cat.color.withValues(alpha: 0.18)
                                        : context.cardBg,
                                    side: BorderSide(
                                      color: _noteController.text == phrase
                                          ? cat.color
                                          : context.borderColor,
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
                      // 選填綁定當日待辦事項
                      if (dayEvents.isNotEmpty || _selectedEventId != null) ...[
                        const SizedBox(height: 10),
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              Icon(
                                Icons.link_rounded,
                                size: 16,
                                color: context.textSecondaryColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '歸屬待辦：',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondaryColor,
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
                      if (keyboardOpen)
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => FocusScope.of(context).unfocus(),
                              icon: const Icon(Icons.dialpad_rounded, size: 18),
                              label: const Text('切換數字計算鍵盤'),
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
                        _CalculatorNumericKeypad(
                          onDigit: _onDigitTap,
                          onOperator: _onOperatorTap,
                          onEquals: _onEqualsTap,
                          onClear: _onClearTap,
                          onBackspace: _onBackspace,
                          onSubmit: () => _save(activeCategory),
                          saving: _saving,
                          evaluatedAmount: parsedAmount,
                        ),
                    ],
                  ),
                );
              },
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

class _CalculatorNumericKeypad extends StatelessWidget {
  const _CalculatorNumericKeypad({
    required this.onDigit,
    required this.onOperator,
    required this.onEquals,
    required this.onClear,
    required this.onBackspace,
    required this.onSubmit,
    required this.saving,
    required this.evaluatedAmount,
  });

  final ValueChanged<String> onDigit;
  final ValueChanged<String> onOperator;
  final VoidCallback onEquals;
  final VoidCallback onClear;
  final VoidCallback onBackspace;
  final VoidCallback onSubmit;
  final bool saving;
  final int evaluatedAmount;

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
            _KeyBtn(label: '+', isAccent: true, onTap: () => onOperator('+')),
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
            _KeyBtn(label: '−', isAccent: true, onTap: () => onOperator('-')),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            _KeyBtn(label: 'C', isMuted: true, onTap: onClear),
            const SizedBox(width: 8),
            _KeyBtn(label: '0', onTap: () => onDigit('0')),
            const SizedBox(width: 8),
            _KeyBtn(label: '00', onTap: () => onDigit('00')),
            const SizedBox(width: 8),
            _KeyBtn(label: '=', isAccent: true, onTap: onEquals),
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
            label: Text(
              evaluatedAmount > 0
                  ? '完成記帳（${Formatters.currency(evaluatedAmount)}）'
                  : '完成記帳',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
          ),
        ),
      ],
    );
  }
}

class _KeyBtn extends StatelessWidget {
  const _KeyBtn({
    required this.label,
    required this.onTap,
    this.isAccent = false,
    this.isMuted = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isAccent;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final bgColor = isAccent
        ? AppColors.primary.withValues(alpha: context.isDark ? 0.22 : 0.12)
        : context.subtleBg;
    final textColor = isAccent
        ? (context.isDark ? const Color(0xFF60A5FA) : AppColors.primary)
        : (isMuted ? context.textSecondaryColor : context.textPrimaryColor);

    return Expanded(
      child: Material(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: isAccent ? 22 : 18.5,
                  fontWeight: FontWeight.w800,
                  color: textColor,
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
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: SizedBox(
            height: 44,
            child: Center(
              child: Icon(icon, size: 20, color: context.textSecondaryColor),
            ),
          ),
        ),
      ),
    );
  }
}
