import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

/// 瀏覽器預覽環境將選取的收據圖片轉為本機 Data URI
Future<String?> pickAndSaveReceiptImage() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.image,
    withData: true,
  );
  if (result == null || result.files.isEmpty) return null;
  final bytes = result.files.single.bytes;
  if (bytes == null) return null;
  return 'data:image/jpeg;base64,${base64Encode(bytes)}';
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
  return const Center(child: Text('無法顯示收據預覽'));
}
