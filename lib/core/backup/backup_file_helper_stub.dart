Future<bool> saveBackupJsonToDevice({
  required String fileName,
  required String jsonContent,
}) async => false;

Future<void> shareBackupJsonFile({
  required String fileName,
  required String jsonContent,
}) async {}

Future<String?> pickBackupJsonContent() async => null;

Future<bool> saveCsvToDevice({
  required String fileName,
  required String csvContent,
}) async => false;
