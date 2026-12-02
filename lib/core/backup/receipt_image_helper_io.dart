import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// 選取手機收據／發票照片並複製儲存至 App 本機專屬沙盒資料夾
Future<String?> pickAndSaveReceiptImage() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.image,
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;

  final picked = result.files.single;
  final appDir = await getApplicationDocumentsDirectory();
  final receiptsDir = Directory(p.join(appDir.path, 'receipts'));
  if (!await receiptsDir.exists()) {
    await receiptsDir.create(recursive: true);
  }

  final ext = p.extension(picked.name).isNotEmpty
      ? p.extension(picked.name)
      : '.jpg';
  final targetPath = p.join(
    receiptsDir.path,
    'receipt_${DateTime.now().millisecondsSinceEpoch}$ext',
  );

  if (picked.bytes != null) {
    await File(targetPath).writeAsBytes(picked.bytes!, flush: true);
    return targetPath;
  }
  if (picked.path != null) {
    await File(picked.path!).copy(targetPath);
    return targetPath;
  }
  return null;
}

Widget buildReceiptImageWidget(
  String receiptPath, {
  BoxFit fit = BoxFit.contain,
}) {
  if (receiptPath.startsWith('data:image')) {
    final commaIdx = receiptPath.indexOf(',');
    if (commaIdx != -1) {
      final bytes = base64Decode(receiptPath.substring(commaIdx + 1));
      return Image.memory(bytes, fit: fit);
    }
  }
  final file = File(receiptPath);
  if (!file.existsSync()) {
    return const Center(child: Text('找不到本機收據圖片檔案'));
  }
  return Image.file(file, fit: fit);
}
