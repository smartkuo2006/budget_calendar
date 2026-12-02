import 'package:sqflite/sqflite.dart';
import '../core/database/app_database.dart';
import '../models/water_log_model.dart';

/// 負責管理每日喝水杯數紀錄的增減與單月查詢
class WaterRepository {
  const WaterRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  /// 取得指定日期（`YYYY-MM-DD`）的喝水杯數，無紀錄時回傳 0
  Future<int> getCupsByDate(String date) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'water_logs',
      columns: ['cups'],
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    if (rows.isEmpty) return 0;
    return (rows.first['cups'] as num?)?.toInt() ?? 0;
  }

  /// 直接設定指定日期的喝水杯數（若歸零則移除該筆紀錄保持資料表精簡）
  Future<int> setCups(String date, int cups) async {
    final clamped = cups < 0 ? 0 : cups;
    final db = await _appDatabase.database;

    if (clamped == 0) {
      await db.delete('water_logs', where: 'date = ?', whereArgs: [date]);
      return 0;
    }

    final record = WaterLogModel(
      date: date,
      cups: clamped,
      updatedAt: DateTime.now().toIso8601String(),
    );
    await db.insert(
      'water_logs',
      record.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    return clamped;
  }

  /// 增減指定日期的喝水杯數（例如 `+1` 或 `-1`，最低為 0）
  Future<int> adjustCups(String date, int delta) async {
    final current = await getCupsByDate(date);
    return setCups(date, current + delta);
  }

  /// 查詢指定月份（`YYYY-MM`）每日喝水杯數對照表
  Future<Map<String, int>> getMonthWaterMap(String yearMonth) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'water_logs',
      where: 'date LIKE ?',
      whereArgs: ['$yearMonth-%'],
    );
    final map = <String, int>{};
    for (final row in rows) {
      final date = row['date'] as String;
      final cups = (row['cups'] as num?)?.toInt() ?? 0;
      if (cups > 0) {
        map[date] = cups;
      }
    }
    return map;
  }
}
