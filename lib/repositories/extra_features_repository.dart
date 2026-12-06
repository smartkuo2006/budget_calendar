import 'package:sqflite/sqflite.dart';
import '../core/database/app_database.dart';
import '../models/extra_feature_models.dart';

/// 管理「夢想存錢撲滿」、「幫朋友代墊／待收待還」與「每週固定課表」的存取層
class ExtraFeaturesRepository {
  const ExtraFeaturesRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  // ==================== 1. 夢想存錢撲滿 ====================

  Future<List<SavingsGoalModel>> getAllSavingsGoals() async {
    final db = await _appDatabase.database;
    final rows = await db.query('savings_goals', orderBy: 'id DESC');
    return rows.map(SavingsGoalModel.fromMap).toList(growable: false);
  }

  Future<int> getTotalLockedInPiggyBanks() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(saved_amount), 0) AS total FROM savings_goals',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<int> insertSavingsGoal(SavingsGoalModel goal) async {
    final db = await _appDatabase.database;
    return db.insert('savings_goals', goal.toMap());
  }

  Future<void> adjustSavingsGoalAmount(int goalId, int delta) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'savings_goals',
      where: 'id = ?',
      whereArgs: [goalId],
      limit: 1,
    );
    if (rows.isEmpty) return;
    final current = SavingsGoalModel.fromMap(rows.first);
    final nextAmount = (current.savedAmount + delta) < 0
        ? 0
        : (current.savedAmount + delta);
    await db.update(
      'savings_goals',
      {'saved_amount': nextAmount},
      where: 'id = ?',
      whereArgs: [goalId],
    );
  }

  Future<void> deleteSavingsGoal(int goalId) async {
    final db = await _appDatabase.database;
    await db.delete('savings_goals', where: 'id = ?', whereArgs: [goalId]);
  }

  // ==================== 2. 幫朋友代墊／誰欠我錢 ====================

  Future<List<DebtRecordModel>> getAllDebts() async {
    final db = await _appDatabase.database;
    final rows = await db.query('debts', orderBy: 'is_settled ASC, id DESC');
    return rows.map(DebtRecordModel.fromMap).toList(growable: false);
  }

  Future<int> insertDebt(DebtRecordModel debt) async {
    final db = await _appDatabase.database;
    return db.insert('debts', debt.toMap());
  }

  Future<void> setDebtSettled(int debtId, bool settled) async {
    final db = await _appDatabase.database;
    await db.update(
      'debts',
      {'is_settled': settled ? 1 : 0},
      where: 'id = ?',
      whereArgs: [debtId],
    );
  }

  Future<void> deleteDebt(int debtId) async {
    final db = await _appDatabase.database;
    await db.delete('debts', where: 'id = ?', whereArgs: [debtId]);
  }

  // ==================== 3. 每週固定課表 ====================

  Future<Map<int, String>> getWeeklyCoursesMap() async {
    final db = await _appDatabase.database;
    final rows = await db.query('weekly_courses', orderBy: 'weekday ASC');
    final result = <int, String>{};
    for (final row in rows) {
      final day = (row['weekday'] as num?)?.toInt();
      final text = (row['courses_text'] as String?)?.trim() ?? '';
      if (day != null && text.isNotEmpty) {
        result[day] = text;
      }
    }
    return result;
  }

  Future<void> setWeekdayCourses(int weekday, String coursesText) async {
    if (weekday < 1 || weekday > 7) return;
    final db = await _appDatabase.database;
    final trimmed = coursesText.trim();
    if (trimmed.isEmpty) {
      await db.delete(
        'weekly_courses',
        where: 'weekday = ?',
        whereArgs: [weekday],
      );
    } else {
      await db.insert('weekly_courses', {
        'weekday': weekday,
        'courses_text': trimmed,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  // ==================== 4. 重要事件倒數日 ====================

  Future<List<CountdownEventModel>> getAllCountdowns() async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'countdown_events',
      orderBy: 'target_date ASC, id DESC',
    );
    return rows.map(CountdownEventModel.fromMap).toList(growable: false);
  }

  Future<int> insertCountdown(CountdownEventModel item) async {
    final db = await _appDatabase.database;
    return db.insert('countdown_events', item.toMap());
  }

  Future<void> updateCountdown(CountdownEventModel item) async {
    if (item.id == null) return;
    final db = await _appDatabase.database;
    await db.update(
      'countdown_events',
      item.toMap(),
      where: 'id = ?',
      whereArgs: [item.id],
    );
  }

  Future<void> deleteCountdown(int id) async {
    final db = await _appDatabase.database;
    await db.delete('countdown_events', where: 'id = ?', whereArgs: [id]);
  }
}
