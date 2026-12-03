import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/foreign_and_fortune_models.dart';
import '../../../providers/app_providers.dart';

/// 獨立外幣錢包總覽卡片：顯示外幣餘額、約當台幣、本月外幣花費與離線匯率編輯按鈕
class ForeignWalletCard extends ConsumerWidget {
  const ForeignWalletCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config =
        ref.watch(foreignCurrencyConfigProvider).value ??
        ForeignCurrencyConfig.defaultJpy;
    final balance = ref.watch(foreignWalletBalanceProvider).value ?? 0;
    final monthExpense =
        ref.watch(foreignMonthExpenseProvider).value ??
        (foreignTotal: 0, twdTotal: 0);
    final focusedMonth = ref.watch(focusedMonthProvider);
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;

    final accentColor = Theme.of(context).colorScheme.primary;
    final twdBalance = config.toTwd(balance);
    final balanceText = hidePersonal
        ? '${config.symbol} ••••'
        : '${config.symbol} ${Formatters.compactNumber(balance)}';
    final twdText = hidePersonal
        ? '≈ NT\$ ••••'
        : '≈ ${Formatters.currency(twdBalance)}';

    return Card(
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
                  decoration: BoxDecoration(
                    color: accentColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '外幣錢包剩餘（${config.label}）',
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
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => _showRateEditorDialog(context, ref, config),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${config.code} 匯率 ${config.rateToTwd}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: accentColor,
                          ),
                        ),
                        const SizedBox(width: 3),
                        Icon(Icons.edit_rounded, size: 12, color: accentColor),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () =>
                      ref.read(hidePersonalAmountsProvider.notifier).toggle(),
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
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      balanceText,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: (!hidePersonal && balance < 0)
                            ? AppColors.expense
                            : context.textPrimaryColor,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  twdText,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: context.textSecondaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    hidePersonal
                        ? '${focusedMonth.month}月外幣花費：${config.symbol} ••••'
                        : '${focusedMonth.month}月花費：${config.symbol}${Formatters.compactNumber(monthExpense.foreignTotal)}（≈ ${Formatters.currency(monthExpense.twdTotal)}）',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: context.textSecondaryColor,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonalIcon(
                  onPressed: () => showForeignTopUpSheet(context),
                  icon: const Icon(Icons.add_card_rounded, size: 16),
                  label: const Text(
                    '外幣加錢 / 換匯',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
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

  Future<void> _showRateEditorDialog(
    BuildContext context,
    WidgetRef ref,
    ForeignCurrencyConfig current,
  ) async {
    var selectedCode = current.code;
    final rateController = TextEditingController(
      text: current.rateToTwd.toString(),
    );

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setState) {
            return AlertDialog(
              title: const Text(
                '切換外幣與離線匯率',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '選擇旅遊／代購常用外幣（各幣別餘額彼此獨立計算）：',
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
                      for (final preset in ForeignCurrencyConfig.presets)
                        ChoiceChip(
                          label: Text('${preset.symbol} ${preset.code}'),
                          selected: selectedCode == preset.code,
                          onSelected: (_) {
                            setState(() {
                              selectedCode = preset.code;
                              rateController.text = preset.rateToTwd.toString();
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: rateController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: '1 $selectedCode 折合台幣（NT\$）',
                      helperText: '純離線儲存於本機，出國沒網路也能照常換算',
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(true),
                  child: const Text('套用設定'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved == true) {
      final parsedRate = double.tryParse(rateController.text.trim());
      if (parsedRate != null && parsedRate > 0) {
        await ref
            .read(foreignCurrencyConfigProvider.notifier)
            .setCurrencyAndRate(selectedCode, parsedRate);
      } else {
        await ref
            .read(foreignCurrencyConfigProvider.notifier)
            .selectPreset(selectedCode);
      }
    }
    rateController.dispose();
  }
}

/// 開啟「外幣加錢 / 換匯入金」底部彈窗（嚴格限制只能於今天日期入帳）
Future<void> showForeignTopUpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _ForeignTopUpSheet(),
  );
}

class _ForeignTopUpSheet extends ConsumerStatefulWidget {
  const _ForeignTopUpSheet();

  @override
  ConsumerState<_ForeignTopUpSheet> createState() => _ForeignTopUpSheetState();
}

class _ForeignTopUpSheetState extends ConsumerState<_ForeignTopUpSheet> {
  final _amountController = TextEditingController();
  final _noteController = TextEditingController(text: '換匯入金');
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  List<int> _quickAmountsFor(String code) {
    switch (code) {
      case 'JPY':
        return [5000, 10000, 30000, 50000];
      case 'KRW':
        return [50000, 100000, 300000, 500000];
      default:
        return [50, 100, 200, 500];
    }
  }

  @override
  Widget build(BuildContext context) {
    final config =
        ref.watch(foreignCurrencyConfigProvider).value ??
        ForeignCurrencyConfig.defaultJpy;
    final today = DateTime.now();
    final todayKey = Formatters.toDateKey(today);
    final rawAmount = int.tryParse(_amountController.text.trim()) ?? 0;
    final twdPreview = config.toTwd(rawAmount);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        16,
        18,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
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
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.currency_exchange_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                '${config.label} 加錢／換匯入金',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor,
                ),
              ),
              const Spacer(),
              Text(
                todayKey,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: context.textSecondaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final presetAmt in _quickAmountsFor(config.code))
                ActionChip(
                  label: Text(
                    '+${config.symbol}${Formatters.compactNumber(presetAmt)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: () {
                    setState(() {
                      _amountController.text = presetAmt.toString();
                    });
                  },
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: '外幣金額 (${config.code})',
              prefixText: '${config.symbol} ',
              suffixText: rawAmount > 0
                  ? '≈ ${Formatters.currency(twdPreview)}'
                  : null,
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _noteController,
            decoration: const InputDecoration(
              labelText: '備註（例：出發前銀行換匯、ATM 領現）',
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _saving ? null : () => _submit(config, todayKey),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  _saving ? '儲存中...' : '確認存入外幣錢包',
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
    );
  }

  Future<void> _submit(ForeignCurrencyConfig config, String todayKey) async {
    final amount = int.tryParse(_amountController.text.trim()) ?? 0;
    if (amount <= 0) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('請輸入大於 0 的外幣金額')));
      return;
    }
    setState(() => _saving = true);
    final note = _noteController.text.trim().isEmpty
        ? '換匯入金'
        : _noteController.text.trim();
    final tx = ForeignTransactionModel(
      amount: amount,
      type: TransactionType.income,
      currencyCode: config.code,
      exchangeRate: config.rateToTwd,
      twdEquivalent: config.toTwd(amount),
      itemNote: note,
      categoryTag: '換匯',
      date: todayKey,
      createdAt: DateTime.now().toIso8601String(),
    );
    await ref.read(foreignLedgerRepositoryProvider).insertTransaction(tx);
    ref.read(dataRevisionProvider.notifier).notifyChanged();
    if (mounted) Navigator.of(context).pop();
  }
}
