import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/database/app_database.dart';
import '../models/category_model.dart';
import '../models/event_model.dart';
import '../models/extra_feature_models.dart';
import '../models/foreign_and_fortune_models.dart';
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
    this.savingsGoals = const [],
    this.debts = const [],
    this.weeklyCourses = const {},
    this.foreignTransactions = const [],
    this.dailyFortunes = const [],
    this.countdowns = const [],
    this.preferences = const {},
  });

  final String exportedAt;
  final List<CategoryModel> categories;
  final List<EventModel> events;
  final List<TransactionModel> transactions;
  final List<WaterLogModel> waterLogs;
  final List<SavingsGoalModel> savingsGoals;
  final List<DebtRecordModel> debts;
  final Map<int, String> weeklyCourses;
  final List<ForeignTransactionModel> foreignTransactions;
  final List<DailyFortuneModel> dailyFortunes;
  final List<CountdownEventModel> countdowns;
  final Map<String, Object?> preferences;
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

  /// 將資料庫完整序列化為格式化 JSON 字串（含撲滿、代墊紀錄、課表與喝水紀錄）
  Future<String> exportToJsonString() async {
    final db = await _appDatabase.database;
    final categories = await db.query('categories', orderBy: 'id ASC');
    final events = await db.query('events', orderBy: 'id ASC');
    final transactions = await db.query('transactions', orderBy: 'id ASC');
    final waterLogs = await db.query('water_logs', orderBy: 'date ASC');
    final savingsGoals = await db.query('savings_goals', orderBy: 'id ASC');
    final debts = await db.query('debts', orderBy: 'id ASC');
    final weeklyCourses = await db.query(
      'weekly_courses',
      orderBy: 'weekday ASC',
    );
    final foreignTransactions = await db.query(
      'foreign_transactions',
      orderBy: 'id ASC',
    );
    final dailyFortunes = await db.query('daily_fortunes', orderBy: 'date ASC');
    final countdowns = await db.query(
      'countdown_events',
      orderBy: 'target_date ASC, id ASC',
    );
    final preferences = await _exportPreferencesSafely();

    final payload = <String, Object?>{
      'app_name': 'budget_calendar',
      'schema_version': AppDatabase.schemaVersion,
      'exported_at': DateTime.now().toIso8601String(),
      'data': {
        'categories': categories,
        'events': events,
        'transactions': transactions,
        'water_logs': waterLogs,
        'savings_goals': savingsGoals,
        'debts': debts,
        'weekly_courses': weeklyCourses,
        'foreign_transactions': foreignTransactions,
        'daily_fortunes': dailyFortunes,
        'countdown_events': countdowns,
        'preferences': preferences,
      },
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// 離線驗證 JSON 字串結構與外鍵合法性，回傳預覽資訊（向下相容舊版備份檔）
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
    final rawSavings = data['savings_goals'];
    final rawDebts = data['debts'];
    final rawCourses = data['weekly_courses'];
    final rawForeignTransactions = data['foreign_transactions'];
    final rawDailyFortunes = data['daily_fortunes'];
    final rawCountdowns = data['countdown_events'];
    final rawPreferences = data['preferences'];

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

      final savingsGoals = rawSavings is List
          ? rawSavings
                .map(
                  (e) => SavingsGoalModel.fromMap(
                    Map<String, Object?>.from(e as Map),
                  ),
                )
                .toList(growable: false)
          : const <SavingsGoalModel>[];

      final debts = rawDebts is List
          ? rawDebts
                .map(
                  (e) => DebtRecordModel.fromMap(
                    Map<String, Object?>.from(e as Map),
                  ),
                )
                .toList(growable: false)
          : const <DebtRecordModel>[];

      final weeklyCourses = <int, String>{};
      if (rawCourses is List) {
        for (final item in rawCourses) {
          if (item is Map) {
            final day = (item['weekday'] as num?)?.toInt();
            final text = item['courses_text']?.toString().trim() ?? '';
            if (day != null && day >= 1 && day <= 7 && text.isNotEmpty) {
              weeklyCourses[day] = text;
            }
          }
        }
      }

      final foreignTransactions = rawForeignTransactions is List
          ? rawForeignTransactions
                .map(
                  (e) => ForeignTransactionModel.fromMap(
                    Map<String, Object?>.from(e as Map),
                  ),
                )
                .toList(growable: false)
          : const <ForeignTransactionModel>[];

      for (final ftx in foreignTransactions) {
        if (ftx.amount <= 0) {
          throw const BackupFormatException('備份檔內含有金額小於或等於 0 的異常外幣帳目。');
        }
      }

      final dailyFortunes = rawDailyFortunes is List
          ? rawDailyFortunes
                .map(
                  (e) => DailyFortuneModel.fromMap(
                    Map<String, Object?>.from(e as Map),
                  ),
                )
                .toList(growable: false)
          : const <DailyFortuneModel>[];

      final countdowns = rawCountdowns is List
          ? rawCountdowns
                .map(
                  (e) => CountdownEventModel.fromMap(
                    Map<String, Object?>.from(e as Map),
                  ),
                )
                .toList(growable: false)
          : const <CountdownEventModel>[];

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
            '帳目「${tx.itemNote}」參照了不存在的待辦 ID (${tx.eventId})。',
          );
        }
      }

      final preferences = rawPreferences is Map
          ? Map<String, Object?>.from(rawPreferences)
          : const <String, Object?>{};

      return BackupPreview(
        exportedAt: decoded['exported_at']?.toString() ?? '未知時間',
        categories: categories,
        events: events,
        transactions: transactions,
        waterLogs: waterLogs,
        savingsGoals: savingsGoals,
        debts: debts,
        weeklyCourses: weeklyCourses,
        foreignTransactions: foreignTransactions,
        dailyFortunes: dailyFortunes,
        countdowns: countdowns,
        preferences: preferences,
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
      await txn.delete('savings_goals');
      await txn.delete('debts');
      await txn.delete('weekly_courses');
      await txn.delete('foreign_transactions');
      await txn.delete('daily_fortunes');
      await txn.delete('countdown_events');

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
      for (final goal in preview.savingsGoals) {
        await txn.insert('savings_goals', goal.toMap());
      }
      for (final debt in preview.debts) {
        await txn.insert('debts', debt.toMap());
      }
      for (final entry in preview.weeklyCourses.entries) {
        await txn.insert('weekly_courses', {
          'weekday': entry.key,
          'courses_text': entry.value,
        });
      }
      for (final ftx in preview.foreignTransactions) {
        await txn.insert('foreign_transactions', ftx.toMap());
      }
      for (final fortune in preview.dailyFortunes) {
        await txn.insert('daily_fortunes', fortune.toMap());
      }
      for (final countdown in preview.countdowns) {
        await txn.insert('countdown_events', countdown.toMap());
      }
    });
    if (preview.preferences.isNotEmpty) {
      await _restorePreferencesSafely(preview.preferences);
    }
  }

  static const List<String> _intPrefKeys = [
    'quick_top_up_amount',
    'water_daily_goal_v2',
    'monthly_personal_budget',
  ];
  static const List<String> _stringPrefKeys = [
    'app_theme_mode',
    'selected_character_theme',
    'invoice_carrier_barcode',
    'foreign_currency_code',
  ];
  static const String _whatToEatKey = 'what_to_eat_options';

  Future<Map<String, Object?>> _exportPreferencesSafely() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final out = <String, Object?>{};
      for (final k in _intPrefKeys) {
        final v = prefs.getInt(k);
        if (v != null) out[k] = v;
      }
      for (final k in _stringPrefKeys) {
        final v = prefs.getString(k);
        if (v != null && v.isNotEmpty) out[k] = v;
      }
      final foods = prefs.getStringList(_whatToEatKey);
      if (foods != null && foods.isNotEmpty) {
        out[_whatToEatKey] = foods;
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  Future<void> _restorePreferencesSafely(Map<String, Object?> raw) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      for (final k in _intPrefKeys) {
        final v = raw[k];
        if (v is num) {
          await prefs.setInt(k, v.toInt());
        }
      }
      for (final k in _stringPrefKeys) {
        final v = raw[k];
        if (v is String && v.isNotEmpty) {
          await prefs.setString(k, v);
        }
      }
      final foods = raw[_whatToEatKey];
      if (foods is List) {
        final list = foods
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList(growable: false);
        if (list.isNotEmpty) {
          await prefs.setStringList(_whatToEatKey, list);
        }
      }
    } catch (_) {
      // 測試或無 SharedPreferences 環境下略過
    }
  }

  /// 清空所有帳目、待辦、撲滿、代墊與喝水紀錄，並重新載入預設分類
  Future<void> resetAllData() async {
    final db = await _appDatabase.database;
    await db.transaction((txn) async {
      await txn.delete('transactions');
      await txn.delete('events');
      await txn.delete('categories');
      await txn.delete('water_logs');
      await txn.delete('savings_goals');
      await txn.delete('debts');
      await txn.delete('weekly_courses');
      await txn.delete('foreign_transactions');
      await txn.delete('daily_fortunes');
      await txn.delete('countdown_events');
      await AppDatabase.seedDefaultCategories(txn);
    });
  }
}
