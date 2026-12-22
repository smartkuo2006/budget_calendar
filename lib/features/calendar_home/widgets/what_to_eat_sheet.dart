import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../providers/app_providers.dart';
import 'transaction_entry_sheet.dart';

/// 開啟「今天吃什麼？離線隨機抽籤轉盤」底部彈窗，抽中後可直接一鍵順手記餐費！
Future<void> showWhatToEatSheet(BuildContext context) async {
  final shouldRecordMeal = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _WhatToEatSheet(),
  );
  if (shouldRecordMeal == true && context.mounted) {
    await showTransactionEntrySheet(context);
  }
}

class _WhatToEatSheet extends ConsumerStatefulWidget {
  const _WhatToEatSheet();

  @override
  ConsumerState<_WhatToEatSheet> createState() => _WhatToEatSheetState();
}

class _WhatToEatSheetState extends ConsumerState<_WhatToEatSheet> {
  final _addCtrl = TextEditingController();
  final _random = Random();
  Timer? _spinTimer;
  String? _displayFood;
  String? _pickedFood;
  bool _spinning = false;

  @override
  void dispose() {
    _spinTimer?.cancel();
    _addCtrl.dispose();
    super.dispose();
  }

  void _startSpin(List<String> options) {
    if (_spinning || options.isEmpty) return;
    _spinTimer?.cancel();
    setState(() {
      _spinning = true;
      _pickedFood = null;
    });

    var tick = 0;
    const totalTicks = 14;
    _spinTimer = Timer.periodic(const Duration(milliseconds: 70), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      tick++;
      final candidate = options[_random.nextInt(options.length)];
      setState(() {
        _displayFood = candidate;
      });
      if (tick >= totalTicks) {
        timer.cancel();
        setState(() {
          _spinning = false;
          _pickedFood = candidate;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final options =
        ref.watch(whatToEatOptionsProvider).value ??
        WhatToEatOptionsNotifier.defaultOptions;
    final accentColor = Theme.of(context).colorScheme.primary;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        18,
        14,
        18,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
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
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(Icons.restaurant_menu_rounded, color: accentColor),
                const SizedBox(width: 8),
                Text(
                  '今天吃什麼？隨機抽籤',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: _spinning
                      ? null
                      : () => ref
                            .read(whatToEatOptionsProvider.notifier)
                            .resetDefaults(),
                  child: const Text('恢復預設', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
            const SizedBox(height: 12),
            // 抽籤轉盤顯示盒
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: _pickedFood != null
                    ? accentColor.withValues(alpha: 0.12)
                    : context.subtleBg,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: _pickedFood != null
                      ? accentColor.withValues(alpha: 0.5)
                      : context.borderColor,
                  width: _pickedFood != null ? 1.8 : 1,
                ),
              ),
              child: Column(
                children: [
                  Text(
                    _spinning
                        ? '抽籤中...'
                        : (_pickedFood != null ? '抽出結果' : '點擊下方開始抽籤'),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: context.textSecondaryColor,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (_displayFood == null)
                    Icon(
                      Icons.restaurant_rounded,
                      size: 32,
                      color: context.textHintColor,
                    )
                  else
                    Text(
                      _displayFood!,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: _pickedFood != null
                            ? accentColor
                            : context.textPrimaryColor,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _spinning ? null : () => _startSpin(options),
                    icon: const Icon(Icons.casino_rounded),
                    label: Text(
                      _spinning
                          ? '抽籤中...'
                          : (_pickedFood == null ? '幫我決定吃什麼！' : '再抽一次'),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                    ),
                  ),
                ),
                if (_pickedFood != null && !_spinning) ...[
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => Navigator.of(context).pop(true),
                    icon: const Icon(Icons.edit_note_rounded, size: 19),
                    label: const Text(
                      '記這餐',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 16),
            Text(
              '我的口袋名單（共 ${options.length} 項，點 × 移除）',
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: context.textSecondaryColor,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final food in options)
                  InputChip(
                    label: Text(food, style: const TextStyle(fontSize: 12.5)),
                    visualDensity: VisualDensity.compact,
                    onDeleted: options.length > 2
                        ? () => ref
                              .read(whatToEatOptionsProvider.notifier)
                              .removeOption(food)
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _addCtrl,
                    decoration: const InputDecoration(
                      hintText: '新增常吃的店或餐點（例：八方雲集）',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addFood(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.tonal(
                  onPressed: _addFood,
                  child: const Text(
                    '新增',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _addFood() async {
    final text = _addCtrl.text.trim();
    if (text.isEmpty) return;
    await ref.read(whatToEatOptionsProvider.notifier).addOption(text);
    _addCtrl.clear();
  }
}
