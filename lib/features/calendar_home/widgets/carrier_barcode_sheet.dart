import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../providers/app_providers.dart';
import 'transaction_entry_sheet.dart';

/// 開啟完全獨立的全螢幕「手機發票載具掃描專頁」
/// 結帳出示給店員掃描時完全遮蔽背景，不會露出任何錢包餘額、月曆或消費明細！
Future<void> showCarrierBarcodeSheet(BuildContext context) async {
  final shouldRecordExpense = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => const CarrierBarcodeScreen(),
    ),
  );
  if (shouldRecordExpense == true && context.mounted) {
    await showTransactionEntrySheet(context);
  }
}

/// 獨立全螢幕發票載具條碼頁（純白高對比掃描模式，零資訊外洩）
class CarrierBarcodeScreen extends ConsumerStatefulWidget {
  const CarrierBarcodeScreen({super.key});

  @override
  ConsumerState<CarrierBarcodeScreen> createState() =>
      _CarrierBarcodeScreenState();
}

class _CarrierBarcodeScreenState extends ConsumerState<CarrierBarcodeScreen> {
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

    // 顯示條碼時強制使用純白全螢幕背景，確保掃描槍一刷即過且完全看不到其他任何資訊
    return Scaffold(
      backgroundColor: showEditor ? context.cardBg : Colors.white,
      appBar: AppBar(
        backgroundColor: showEditor ? context.cardBg : Colors.white,
        foregroundColor: showEditor ? context.textPrimaryColor : Colors.black87,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          tooltip: '關閉載具畫面',
          icon: const Icon(Icons.close_rounded),
          onPressed: () => Navigator.of(context).pop(false),
        ),
        title: Text(
          showEditor ? '設定手機發票載具' : '電子發票載具',
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: showEditor ? context.textPrimaryColor : Colors.black87,
          ),
        ),
        actions: [
          if (savedCode.isNotEmpty && !showEditor)
            TextButton.icon(
              onPressed: () {
                _codeCtrl.text = savedCode;
                setState(() => _editing = true);
              },
              style: TextButton.styleFrom(foregroundColor: Colors.black54),
              icon: const Icon(Icons.edit_outlined, size: 17),
              label: const Text(
                '修改',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: showEditor
            ? _buildEditorBody(context, savedCode)
            : _buildScannerBody(context, savedCode),
      ),
    );
  }

  Widget _buildEditorBody(BuildContext context, String savedCode) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '請輸入你的財政部共通性手機條碼（共 8 碼，斜線 / 開頭）：',
            style: TextStyle(
              fontSize: 14,
              color: context.textSecondaryColor,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _codeCtrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              hintText: '例如：/ABC1234',
              filled: true,
              fillColor: context.subtleBg,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              if (savedCode.isNotEmpty) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _editing = false),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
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
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  child: const Text(
                    '儲存載具條碼',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildScannerBody(BuildContext context, String savedCode) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Spacer(),
          // 獨立純淨條碼區：加大尺寸與留白靜區，畫面完全不顯示其他記帳資料
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 112,
                  width: double.infinity,
                  child: CustomPaint(painter: _Code39Painter(data: savedCode)),
                ),
                const SizedBox(height: 18),
                Text(
                  savedCode,
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 4.5,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '請將條碼出示給店員掃描',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Colors.black45,
            ),
          ),
          const Spacer(),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 15),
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
