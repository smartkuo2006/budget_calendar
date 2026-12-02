import 'dart:convert';
import '../core/database/app_database.dart';
import '../models/category_model.dart';
import '../models/event_model.dart';
import '../models/transaction_model.dart';
import '../models/water_log_model.dart';

/// 匯入備份檔時的格式預檢結果摘要
class BackupPreview {
  const BackupPreview({
    required this.exportedAt,
    required this.categories,
    required this.events,
    required this.transactions,
    this.waterLogs = const [],
  });

  final String exportedAt;
  final List<CategoryModel> categories;
  final List<EventModel> events;
  final List<TransactionModel> transactions;
  final List<WaterLogModel> waterLogs;
}

class BackupFormatException implements Exception {
  const BackupFormatException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// 負責處理本地 JSON 備份匯出、離線結構預檢與 SQLite Transaction 原子性還原
class BackupRepository {
  const BackupRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  /// 將資料庫完整序列化為格式化 JSON 字串（含喝水紀錄）
  Future<String> exportToJsonString() async {
    final db = await _appDatabase.database;
    final categories = await db.query('categories', orderBy: 'id ASC');
    final events = await db.query('events', orderBy: 'id ASC');
    final transactions = await db.query('transactions', orderBy: 'id ASC');
    final waterLogs = await db.query('water_logs', orderBy: 'date ASC');

    final payload = <String, Object?>{
      'app_name': 'budget_calendar',
      'schema_version': AppDatabase.schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'data': {
        'categories': categories,
        'events': events,
        'transactions': transactions,
        'water_logs': waterLogs,
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// 離線驗證 JSON 字串結構與外鍵合法性，回傳預覽資訊（尚未寫入資料庫）
  BackupPreview validateAndParseJson(String jsonContent) {
    final Object? decoded;
    try {
      decoded = jsonDecode(jsonContent);
    } catch (_) {
      throw const BackupFormatException('檔案不是有效的 JSON 格式。');
    }

    if (decoded is! Map<String, Object?>) {
      throw const BackupFormatException('備份檔根結構格式錯誤。');
    }

    if (decoded['app_name'] != 'budget_calendar') {
      throw const BackupFormatException('此檔案不是「記帳行事曆」產生的備份檔。');
    }

    final data = decoded['data'];
    if (data is! Map<String, Object?>) {
      throw const BackupFormatException('備份檔缺少 data 資料區塊。');
    }

    final rawCategories = data['categories'];
    final rawEvents = data['events'];
    final rawTransactions = data['transactions'];
    final rawWaterLogs = data['water_logs'];

    if (rawCategories is! List ||
        rawEvents is! List ||
        rawTransactions is! List) {
      throw const BackupFormatException(
        '備份檔缺少 categories、events 或 transactions 清單。',
      );
    }

    try {
      final categories = rawCategories
          .map(
            (e) => CategoryModel.fromMap(Map<String, Object?>.from(e as Map)),
          )
          .toList(growable: false);
      if (categories.isEmpty) {
        throw const BackupFormatException('備份檔內至少需包含一個收支分類。');
      }

      final categoryIds = categories.map((c) => c.id).whereType<int>().toSet();
      final events = rawEvents
          .map((e) => EventModel.fromMap(Map<String, Object?>.from(e as Map)))
          .toList(growable: false);
      final eventIds = events.map((e) => e.id).whereType<int>().toSet();

      final transactions = rawTransactions
          .map(
            (e) =>
                TransactionModel.fromMap(Map<String, Object?>.from(e as Map)),
          )
          .toList(growable: false);

      final waterLogs = rawWaterLogs is List
          ? rawWaterLogs
                .map(
                  (e) => WaterLogModel.fromMap(
                    Map<String, Object?>.from(e as Map),
                  ),
                )
                .where((w) => w.cups > 0)
                .toList(growable: false)
          : const <WaterLogModel>[];

      for (final tx in transactions) {
        if (tx.amount <= 0) {
          throw const BackupFormatException('備份檔內含有金額小於或等於 0 的異常帳目。');
        }
        if (!categoryIds.contains(tx.categoryId)) {
          throw BackupFormatException(
            '帳目「${tx.itemNote}」參照了不存在的分類 ID (${tx.categoryId})。',
          );
        }
        if (tx.eventId != null && !eventIds.contains(tx.eventId)) {
          throw BackupFormatException(
            '帳目「${tx.itemNote}」參照了不存在的備忘 ID (${tx.eventId})。',
          );
        }
      }

      return BackupPreview(
        exportedAt: decoded['exported_at']?.toString() ?? '未知時間',
        categories: categories,
        events: events,
        transactions: transactions,
        waterLogs: waterLogs,
      );
    } on BackupFormatException {
      rethrow;
    } catch (e) {
      throw BackupFormatException('解析備份欄位時發生錯誤：$e');
    }
  }

  /// 在單一 SQLite Transaction 內原子性覆寫還原；若中途失敗自動回滾
  Future<void> restoreFromPreview(BackupPreview preview) async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('events');
      await txn.delete('categories');
      await txn.delete('water_logs');

      for (final category in preview.categories) {
        await txn.insert('categories', category.toMap());
      }
      for (final event in preview.events) {
        await txn.insert('events', event.toMap());
      }
      for (final tx in preview.transactions) {
        await txn.insert('transactions', tx.toMap());
      }
      for (final water in preview.waterLogs) {
        await txn.insert('water_logs', water.toMap());
      }
    });
  }

  /// 清空所有帳目、備忘與喝水紀錄，並重新載入預設分類
  Future<void> resetAllData() async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('events');
      await txn.delete('categories');
      await txn.delete('water_logs');
      await AppDatabase.seedDefaultCategories(txn);
    });
  }
}
