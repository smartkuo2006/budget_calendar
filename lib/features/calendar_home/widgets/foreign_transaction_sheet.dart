import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/quick_math_evaluator.dart';
import '../../../models/category_model.dart';
import '../../../models/foreign_and_fortune_models.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';

/// 開啟「外幣記一筆／編輯外幣帳目」底部表單
/// 新增時嚴格綁定今天 (`DateTime.now()`)，並即時依離線匯率試算約當台幣金額
Future<void> showForeignTransactionSheet(
  BuildContext context, {
  ForeignTransactionModel? editingTx,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _ForeignTransactionSheet(editingTx: editingTx),
  );
}

class _ForeignTransactionSheet extends ConsumerStatefulWidget {
  const _ForeignTransactionSheet({this.editingTx});

  final ForeignTransactionModel? editingTx;

  @override
  ConsumerState<_ForeignTransactionSheet> createState() =>
      _ForeignTransactionSheetState();
}

class _ForeignTransactionSheetState
    extends ConsumerState<_ForeignTransactionSheet> {
  static const List<String> _expenseTags = [
    '買周邊',
    '一番賞',
    '拉麵',
    '交通 Suica',
    '扭蛋',
    '超商',
    '伴手禮',
    '飯店',
  ];

  late String _expr;
  late String _selectedTag;
  late TransactionType _type;
  late final TextEditingController _noteController;
  bool _alsoRecordInTwd = false;
  bool _saving = false;

  bool get _isEditing => widget.editingTx != null;

  @override
  void initState() {
    super.initState();
    final editing = widget.editingTx;
    _expr = editing != null ? editing.amount.toString() : '';
    _type = editing?.type ?? TransactionType.expense;
    _selectedTag = editing?.categoryTag ?? _expenseTags.first;
    _noteController = TextEditingController(text: editing?.itemNote ?? '');
  }

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
  }

  int get _evaluatedAmount => QuickMathEvaluator.evaluate(_expr);

  void _appendKey(String key) {
    setState(() {
      if (key == '+' || key == '-') {
        if (_expr.isEmpty) return;
        final last = _expr[_expr.length - 1];
        if (last == '+' || last == '-') {
          _expr = _expr.substring(0, _expr.length - 1) + key;
        } else {
          _expr += key;
        }
        return;
      }
      if (_expr == '0') {
        _expr = key;
      } else if (_expr.length < 18) {
        _expr += key;
      }
    });
  }

  void _backspace() {
    if (_expr.isEmpty) return;
    setState(() {
      _expr = _expr.substring(0, _expr.length - 1);
    });
  }

  @override
  Widget build(BuildContext context) {
    final config =
        ref.watch(foreignCurrencyConfigProvider).value ??
        ForeignCurrencyConfig.defaultJpy;
    final effectiveConfig = _isEditing
        ? ForeignCurrencyConfig.byCode(
            widget.editingTx!.currencyCode,
            customRate: widget.editingTx!.exchangeRate,
          )
        : config;
    final dateKey =
        widget.editingTx?.date ?? Formatters.toDateKey(DateTime.now());

    final amount = _evaluatedAmount;
    final twdPreview = effectiveConfig.toTwd(amount);
    final accentColor = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.of(context).viewInsets.bottom + 18,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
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
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.flight_takeoff_rounded, color: accentColor),
                const SizedBox(width: 8),
                Text(
                  _isEditing ? '編輯外幣帳目' : '記一筆外幣 (${effectiveConfig.code})',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                const Spacer(),
                Text(
                  dateKey,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.textSecondaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // 金額顯示盒 + 即時匯率換算提示
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: context.subtleBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (QuickMathEvaluator.hasOperator(_expr))
                    Text(
                      QuickMathEvaluator.formatExpression(_expr),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: context.textSecondaryColor,
                      ),
                    ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _type == TransactionType.expense
                              ? AppColors.expense.withValues(alpha: 0.14)
                              : AppColors.income.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _type == TransactionType.expense ? '外幣花費' : '外幣入金',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _type == TransactionType.expense
                                ? AppColors.expense
                                : AppColors.income,
                          ),
                        ),
                      ),
                      Text(
                        '${effectiveConfig.symbol} ${Formatters.compactNumber(amount)}',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '匯率 ${effectiveConfig.rateToTwd} 換算 ≈ ${Formatters.currency(twdPreview)} 台幣',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: accentColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (_type == TransactionType.expense) ...[
              Text(
                '常用標籤',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: context.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in _expenseTags)
                    ChoiceChip(
                      label: Text(tag, style: const TextStyle(fontSize: 12)),
                      selected: _selectedTag == tag,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) => setState(() => _selectedTag = tag),
                    ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: _noteController,
              decoration: InputDecoration(
                labelText: '做了什麼消費 / 品項備註',
                hintText: _type == TransactionType.expense
                    ? '例：安利美特立牌、一蘭拉麵'
                    : '例：現場換匯補充',
                isDense: true,
              ),
            ),
            if (!_isEditing && _type == TransactionType.expense) ...[
              const SizedBox(height: 6),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: const Text(
                  '同時折算台幣記一筆到個人台幣帳本',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  twdPreview > 0
                      ? '開啟後將同步扣除個人台幣錢包 ${Formatters.currency(twdPreview)}'
                      : '預設關閉：外幣與台幣帳戶完全分開計算',
                  style: const TextStyle(fontSize: 11.5),
                ),
                value: _alsoRecordInTwd,
                onChanged: (v) => setState(() => _alsoRecordInTwd = v),
              ),
            ],
            const SizedBox(height: 8),
            // 精簡含 +/- 順手算數字鍵盤
            _MathKeypad(
              onKey: _appendKey,
              onBackspace: _backspace,
              onEvaluate: () {
                final val = QuickMathEvaluator.evaluate(_expr);
                setState(() => _expr = val > 0 ? val.toString() : '');
              },
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                if (_isEditing) ...[
                  OutlinedButton.icon(
                    onPressed: _saving ? null : _delete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: AppColors.expense,
                    ),
                    label: const Text(
                      '刪除',
                      style: TextStyle(color: AppColors.expense),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: FilledButton(
                    onPressed: _saving
                        ? null
                        : () => _save(effectiveConfig, dateKey),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        _saving ? '儲存中...' : (_isEditing ? '儲存外幣變更' : '儲存外幣紀錄'),
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save(ForeignCurrencyConfig config, String dateKey) async {
    final amount = _evaluatedAmount;
    if (amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請輸入大於 0 的外幣金額')));
      return;
    }

    setState(() => _saving = true);
    final twdEquivalent = config.toTwd(amount);
    final note = _noteController.text.trim().isEmpty
        ? _selectedTag
        : _noteController.text.trim();

    final repo = ref.read(foreignLedgerRepositoryProvider);
    if (_isEditing) {
      final updated = widget.editingTx!.copyWith(
        amount: amount,
        twdEquivalent: twdEquivalent,
        itemNote: note,
        categoryTag: _selectedTag,
      );
      await repo.updateTransaction(updated);
    } else {
      final nowIso = DateTime.now().toIso8601String();
      final created = ForeignTransactionModel(
        amount: amount,
        type: _type,
        currencyCode: config.code,
        exchangeRate: config.rateToTwd,
        twdEquivalent: twdEquivalent,
        itemNote: note,
        categoryTag: _selectedTag,
        date: dateKey,
        createdAt: nowIso,
      );
      await repo.insertTransaction(created);

      // 若使用者明確開啟「同時折算台幣記一筆到個人台幣帳本」且金額大於 0
      if (_alsoRecordInTwd &&
          _type == TransactionType.expense &&
          twdEquivalent > 0) {
        final expenseCats = await ref
            .read(categoryRepositoryProvider)
            .getCategoriesByType(TransactionType.expense);
        if (expenseCats.isNotEmpty) {
          final targetCat = expenseCats.firstWhere(
            (c) =>
                c.name.contains('娛樂') ||
                c.name.contains('購物') ||
                c.name.contains('其他'),
            orElse: () => expenseCats.first,
          );
          await ref
              .read(transactionRepositoryProvider)
              .insertTransaction(
                TransactionModel(
                  amount: twdEquivalent,
                  type: TransactionType.expense,
                  scope: ExpenseScope.personal,
                  categoryId: targetCat.id!,
                  itemNote: '[${config.code} ${config.symbol}$amount] $note',
                  date: dateKey,
                  createdAt: nowIso,
                ),
              );
        }
      }
    }

    ref.read(dataRevisionProvider.notifier).notifyChanged();
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _delete() async {
    final id = widget.editingTx?.id;
    if (id == null) return;
    setState(() => _saving = true);
    await ref.read(foreignLedgerRepositoryProvider).deleteTransaction(id);
    ref.read(dataRevisionProvider.notifier).notifyChanged();
    if (mounted) Navigator.of(context).pop();
  }
}

class _MathKeypad extends StatelessWidget {
  const _MathKeypad({
    required this.onKey,
    required this.onBackspace,
    required this.onEvaluate,
  });

  final ValueChanged<String> onKey;
  final VoidCallback onBackspace;
  final VoidCallback onEvaluate;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ['7', '8', '9', '+'],
      ['4', '5', '6', '-'],
      ['1', '2', '3', '⌫'],
      ['00', '0', '＝', 'AC'],
    ];

    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: ElevatedButton(
                        onPressed: () {
                          final label = row[i];
                          if (label == '⌫') {
                            onBackspace();
                          } else if (label == '＝') {
                            onEvaluate();
                          } else if (label == 'AC') {
                            // 連續呼叫退位效果改由外部清零不需額外狀態：借用 = 與退位前先處理
                            for (var k = 0; k < 20; k++) {
                              onBackspace();
                            }
                          } else {
                            onKey(label);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          elevation: 0,
                          backgroundColor: (row[i] == '+' || row[i] == '-')
                              ? Theme.of(
                                  context,
                                ).colorScheme.primary.withValues(alpha: 0.14)
                              : context.subtleBg,
                          foregroundColor: context.textPrimaryColor,
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: Text(
                          row[i],
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}
