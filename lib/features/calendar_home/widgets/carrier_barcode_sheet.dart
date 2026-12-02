import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../providers/app_providers.dart';
import 'transaction_entry_sheet.dart';

/// 首頁一鍵彈出「發票載具條碼（Code-39 標準）」面板，刷完條碼可一鍵接著「順手記一筆」！
Future<void> showCarrierBarcodeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _CarrierBarcodeContent(),
  );
}

class _CarrierBarcodeContent extends ConsumerStatefulWidget {
  const _CarrierBarcodeContent();

  @override
  ConsumerState<_CarrierBarcodeContent> createState() =>
      _CarrierBarcodeContentState();
}

class _CarrierBarcodeContentState
    extends ConsumerState<_CarrierBarcodeContent> {
  bool _editing = false;
  final TextEditingController _codeCtrl = TextEditingController();

  @override
  void dispose() {
    _codeCtrl.dispose();
    super.dispose();
  }

  bool _isValidCode39(String code) {
    if (code.isEmpty) return false;
    for (var i = 0; i < code.length; i++) {
      if (!_Code39Painter.patterns.containsKey(code[i])) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final codeAsync = ref.watch(carrierBarcodeProvider);
    final savedCode = codeAsync.value ?? '';
    final showEditor = _editing || savedCode.isEmpty;

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 14,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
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
                  Icons.qr_code_scanner_rounded,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '手機發票載具條碼',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                ),
                if (savedCode.isNotEmpty && !showEditor)
                  TextButton.icon(
                    onPressed: () {
                      _codeCtrl.text = savedCode;
                      setState(() => _editing = true);
                    },
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('修改條碼'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (showEditor) ...[
              Text(
                '請輸入你的財政部共通性手機條碼（共 8 碼，斜線 / 開頭）：',
                style: TextStyle(
                  fontSize: 13,
                  color: context.textSecondaryColor,
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _codeCtrl,
                autofocus: true,
                textCapitalization: TextCapitalization.characters,
                decoration: InputDecoration(
                  hintText: '例如：/ABC1234',
                  filled: true,
                  fillColor: context.subtleBg,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  if (savedCode.isNotEmpty) ...[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _editing = false),
                        child: const Text('取消'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () async {
                        var raw = _codeCtrl.text.trim().toUpperCase();
                        if (raw.isNotEmpty && !raw.startsWith('/')) {
                          raw = '/$raw';
                        }
                        if (!_isValidCode39(raw) || raw.length < 2) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('條碼格式不正確，僅限 / 與英數字、+ - . 符號'),
                            ),
                          );
                          return;
                        }
                        await ref
                            .read(carrierBarcodeProvider.notifier)
                            .setBarcode(raw);
                        if (mounted) setState(() => _editing = false);
                      },
                      child: const Text(
                        '儲存載具條碼',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ] else ...[
              // 條碼顯示區：固定純白高對比底色，確保超商紅外線／影像掃描槍一刷即過！
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 20,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: context.borderColor),
                ),
                child: Column(
                  children: [
                    SizedBox(
                      height: 82,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _Code39Painter(data: savedCode),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      savedCode,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.5,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: () {
                  Navigator.of(context).pop();
                  showTransactionEntrySheet(context);
                },
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.edit_note_rounded, size: 22),
                label: const Text(
                  '刷完了，順手記一筆！',
                  style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 標準 ISO/IEC 16388 Code-39 一維條碼繪製器（台灣電子發票手機條碼專用）
class _Code39Painter extends CustomPainter {
  const _Code39Painter({required this.data});
  final String data;

  static const Map<String, String> patterns = {
    '0': 'nnnwwnwnn',
    '1': 'wnnwnnnnw',
    '2': 'nnwwnnnnw',
    '3': 'wnwwnnnnn',
    '4': 'nnnwwnnnw',
    '5': 'wnnwwnnnn',
    '6': 'nnwwwnnnn',
    '7': 'nnnwnnwnw',
    '8': 'wnnwnnwnn',
    '9': 'nnwwnnwnn',
    'A': 'wnnnnwnnw',
    'B': 'nnwnnwnnw',
    'C': 'wnwnnwnnn',
    'D': 'nnnnwwnnw',
    'E': 'wnnnwwnnn',
    'F': 'nnwnwwnnn',
    'G': 'nnnnnwwnw',
    'H': 'wnnnnwwnn',
    'I': 'nnwnnwwnn',
    'J': 'nnnnwwwnn',
    'K': 'wnnnnnnww',
    'L': 'nnwnnnnww',
    'M': 'wnwnnnnwn',
    'N': 'nnnnwnnww',
    'O': 'wnnnwnnwn',
    'P': 'nnwnwnnwn',
    'Q': 'nnnnnnwww',
    'R': 'wnnnnnwwn',
    'S': 'nnwnnnwwn',
    'T': 'nnnnwnwwn',
    'U': 'wwnnnnnnw',
    'V': 'nwwnnnnnw',
    'W': 'wwwnnnnnn',
    'X': 'nwnnwnnnw',
    'Y': 'wwnnwnnnn',
    'Z': 'nwwnwnnnn',
    '-': 'nwnnnnwnw',
    '.': 'wwnnnnwnn',
    ' ': 'nwwnnnwnn',
    '\$': 'nwnwnwnnn',
    '/': 'nwnwnnnwn',
    '+': 'nwnnnwnwn',
    '%': 'nnnwnwnwn',
    '*': 'nwnnwnwnn',
  };

  @override
  void paint(Canvas canvas, Size size) {
    final fullCode = '*${data.toUpperCase()}*';
    const wideRatio = 2.5;

    // 計算總單位寬度（含左右各 10 單位靜區 Quiet Zone）
    double totalUnits = 20.0;
    for (var i = 0; i < fullCode.length; i++) {
      final p = patterns[fullCode[i]];
      if (p == null) continue;
      for (var j = 0; j < p.length; j++) {
        totalUnits += (p[j] == 'w') ? wideRatio : 1.0;
      }
      if (i < fullCode.length - 1) {
        totalUnits += 1.0; // 字元間窄空白
      }
    }

    final unitWidth = size.width / totalUnits;
    var cursorX = unitWidth * 10.0;
    final barPaint = Paint()
      ..color = Colors.black
      ..style = PaintingStyle.fill;

    for (var i = 0; i < fullCode.length; i++) {
      final p = patterns[fullCode[i]];
      if (p == null) continue;
      for (var j = 0; j < p.length; j++) {
        final w = ((p[j] == 'w') ? wideRatio : 1.0) * unitWidth;
        final isBar = j.isEven;
        if (isBar) {
          canvas.drawRect(Rect.fromLTWH(cursorX, 0, w, size.height), barPaint);
        }
        cursorX += w;
      }
      cursorX += unitWidth; // 字元間空白
    }
  }

  @override
  bool shouldRepaint(covariant _Code39Painter oldDelegate) {
    return oldDelegate.data != data;
  }
}
