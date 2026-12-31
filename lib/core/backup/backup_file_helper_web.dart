import 'dart:convert';
import 'dart:js_interop';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:web/web.dart' as web;

/// 在瀏覽器預覽環境直接觸發 `.json` 檔案下載
Future<bool> saveBackupJsonToDevice({
  required String fileName,
  required String jsonContent,
}) async {
  final bytes = Uint8List.fromList(utf8.encode(jsonContent));
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'application/json;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return true;
}

Future<void> shareBackupJsonFile({
  required String fileName,
  required String jsonContent,
}) async {
  await saveBackupJsonToDevice(fileName: fileName, jsonContent: jsonContent);
}

/// 在瀏覽器選取本機 `.json` 備份檔並解析內容
Future<String?> pickBackupJsonContent() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['json'],
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final bytes = result.files.single.bytes;
  if (bytes == null) return null;
  return utf8.decode(bytes);
}

/// 在瀏覽器預覽環境下載 UTF-8 BOM `.csv` 對帳表
Future<bool> saveCsvToDevice({
  required String fileName,
  required String csvContent,
}) async {
  final bytes = Uint8List.fromList([
    0xEF,
    0xBB,
    0xBF,
    ...utf8.encode(csvContent),
  ]);
  final blob = web.Blob(
    [bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = fileName;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return true;
}
