import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// 透過系統「另存新檔」對話框直接將 JSON 備份存入手機本機資料夾（如 Download）
Future<bool> saveBackupJsonToDevice({
  required String fileName,
  required String jsonContent,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(jsonContent));
  final outputPath = await FilePicker.platform.saveFile(
    dialogTitle: '儲存記帳行事曆備份檔',
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: ['json'],
    bytes: bytes,
  );

  if (outputPath == null) return false;

  // Android / iOS 由系統 SAF / DocumentPicker 直接寫入 bytes，回傳的可能是 content URI（如 /document/709），不可再呼叫 File.writeAsBytes
  if (!Platform.isAndroid && !Platform.isIOS) {
    final outFile = File(outputPath);
    if (!await outFile.exists() || await outFile.length() == 0) {
      await outFile.writeAsBytes(bytes, flush: true);
    }
  }
  return true;
}

/// 透過 Android 原生分享選單匯出 JSON 備份檔
Future<void> shareBackupJsonFile({
  required String fileName,
  required String jsonContent,
}) async {
  final tempDir = await getTemporaryDirectory();
  final filePath = p.join(tempDir.path, fileName);
  final file = File(filePath);
  await file.writeAsString(jsonContent, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(filePath, mimeType: 'application/json')],
      subject: fileName,
    ),
  );
}

/// 從手機本機選取 `.json` 備份檔並讀取文字內容
Future<String?> pickBackupJsonContent() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;

  final picked = result.files.single;
  if (picked.bytes != null) {
    return utf8.decode(picked.bytes!);
  }
  if (picked.path != null) {
    return File(picked.path!).readAsString();
  }
  return null;
}

/// 匯出 UTF-8 (含 BOM) `.csv` 對帳表至本機（Excel 直接開啟不亂碼）
Future<bool> saveCsvToDevice({
  required String fileName,
  required String csvContent,
}) async {
  // 加上 UTF-8 BOM (0xEF, 0xBB, 0xBF) 確保 Windows Excel 開啟繁體中文不亂碼
  final bytes = Uint8List.fromList([
    0xEF,
    0xBB,
    0xBF,
    ...utf8.encode(csvContent),
  ]);
  final outputPath = await FilePicker.platform.saveFile(
    dialogTitle: '匯出 CSV 對帳明細表',
    fileName: fileName,
    type: FileType.custom,
    allowedExtensions: ['csv'],
    bytes: bytes,
  );
  if (outputPath == null) return false;
  if (!Platform.isAndroid && !Platform.isIOS) {
    final outFile = File(outputPath);
    if (!await outFile.exists() || await outFile.length() == 0) {
      await outFile.writeAsBytes(bytes, flush: true);
    }
  }
  return true;
}
