import 'package:sqflite/sqflite.dart';
import '../core/database/app_database.dart';
import '../models/category_model.dart';
import '../models/event_model.dart';
import '../models/transaction_model.dart';

/// 單月總覽數字（供首頁頂部膠囊與統計報表使用）
class MonthTotals {
  const MonthTotals({
    this.personalExpense = 0,
    this.personalIncome = 0,
    this.publicExpense = 0,
    this.publicIncome = 0,
  });

  final int personalExpense;
  final int personalIncome;
  final int publicExpense;
  final int publicIncome;
}

class TransactionRepository {
  const TransactionRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<int> insertTransaction(TransactionModel transaction) async {
    final db = await _appDatabase.database;
    return db.insert('transactions', transaction.toMap());
  }

  Future<int> updateTransaction(TransactionModel transaction) async {
    final db = await _appDatabase.database;
    return db.update(
      'transactions',
      transaction.toMap(),
      where: 'id = ?',
      whereArgs: [transaction.id],
    );
  }

  Future<int> deleteTransaction(int id) async {
    final db = await _appDatabase.database;
    return db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  /// 計算「目前個人錢包可用剩餘總額」：
  /// 公式 = 累計個人加錢 - 累計個人花費 - 鎖進「夢想存錢撲滿」的金額
  /// 公費支出 (`scope='public'`) 不會扣除個人錢包餘額。
  Future<int> getPersonalWalletBalance() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery('''
      SELECT COALESCE(
        SUM(
          CASE
            WHEN type = 'income' AND scope = 'personal' THEN amount
            WHEN type = 'expense' AND scope = 'personal' THEN -amount
            ELSE 0
          END
        ),
        0
      ) AS balance
      FROM transactions
    ''');
    final netTx = Sqflite.firstIntValue(rows) ?? 0;

    final piggyRows = await db.rawQuery(
      'SELECT COALESCE(SUM(saved_amount), 0) AS locked FROM savings_goals',
    );
    final lockedPiggy = Sqflite.firstIntValue(piggyRows) ?? 0;
    return netTx - lockedPiggy;
  }

  /// 取得最早一筆帳目或喝水紀錄的日期（供「零消費日星星徽章」判斷起算日）
  Future<String?> getEarliestActivityDate() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery('''
      SELECT MIN(d) AS min_date FROM (
        SELECT MIN(date) AS d FROM transactions
        UNION ALL
        SELECT MIN(date) AS d FROM water_logs
        UNION ALL
        SELECT MIN(date) AS d FROM events
      ) WHERE d IS NOT NULL
    ''');
    if (rows.isEmpty) return null;
    return rows.first['min_date'] as String?;
  }

  /// 計算「目前公費剩餘總額」：
  /// 公式 = 累計公費加錢 (`type='income' AND scope='public'`)
  ///      - 累計公費花費 (`type='expense' AND scope='public'`)
  Future<int> getPublicWalletBalance() async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery('''
      SELECT COALESCE(
        SUM(
          CASE
            WHEN type = 'income' AND scope = 'public' THEN amount
            WHEN type = 'expense' AND scope = 'public' THEN -amount
            ELSE 0
          END
        ),
        0
      ) AS balance
      FROM transactions
    ''');
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  /// 取得指定月份（`YYYY-MM`）的個人花費、個人加錢、公費花費與公費加錢
  Future<MonthTotals> getMonthTotals(String yearMonth) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        COALESCE(SUM(CASE WHEN type = 'expense' AND scope = 'personal' THEN amount ELSE 0 END), 0) AS personal_expense,
        COALESCE(SUM(CASE WHEN type = 'income' AND scope = 'personal' THEN amount ELSE 0 END), 0) AS personal_income,
        COALESCE(SUM(CASE WHEN type = 'expense' AND scope = 'public' THEN amount ELSE 0 END), 0) AS public_expense,
        COALESCE(SUM(CASE WHEN type = 'income' AND scope = 'public' THEN amount ELSE 0 END), 0) AS public_income
      FROM transactions
      WHERE date LIKE ?
      ''',
      ['$yearMonth-%'],
    );

    if (rows.isEmpty) return const MonthTotals();
    final row = rows.first;
    return MonthTotals(
      personalExpense: (row['personal_expense'] as num?)?.toInt() ?? 0,
      personalIncome: (row['personal_income'] as num?)?.toInt() ?? 0,
      publicExpense: (row['public_expense'] as num?)?.toInt() ?? 0,
      publicIncome: (row['public_income'] as num?)?.toInt() ?? 0,
    );
  }

  /// 取得指定月份（`YYYY-MM`）每日的花費、加錢、公費與備忘數量，供月曆每格直接渲染
  Future<Map<String, DailyCalendarSummary>> getDailySummariesForMonth(
    String yearMonth,
  ) async {
    final db = await _appDatabase.database;
    final txRows = await db.rawQuery(
      '''
      SELECT
        date,
        COALESCE(SUM(CASE WHEN type = 'expense' AND scope = 'personal' THEN amount ELSE 0 END), 0) AS personal_expense,
        COALESCE(SUM(CASE WHEN type = 'income' AND scope = 'personal' THEN amount ELSE 0 END), 0) AS personal_income,
        COALESCE(SUM(CASE WHEN type = 'expense' AND scope = 'public' THEN amount ELSE 0 END), 0) AS public_expense
      FROM transactions
      WHERE date LIKE ?
      GROUP BY date
      ''',
      ['$yearMonth-%'],
    );

    final eventRows = await db.rawQuery(
      '''
      SELECT date, COUNT(*) AS memo_count
      FROM events
      WHERE date LIKE ?
      GROUP BY date
      ''',
      ['$yearMonth-%'],
    );

    final waterRows = await db.rawQuery(
      '''
      SELECT date, cups
      FROM water_logs
      WHERE date LIKE ?
      ''',
      ['$yearMonth-%'],
    );

    final result = <String, DailyCalendarSummary>{};

    for (final row in txRows) {
      final date = row['date'] as String;
      result[date] = DailyCalendarSummary(
        date: date,
        personalExpense: (row['personal_expense'] as num?)?.toInt() ?? 0,
        personalIncome: (row['personal_income'] as num?)?.toInt() ?? 0,
        publicExpense: (row['public_expense'] as num?)?.toInt() ?? 0,
      );
    }

    for (final row in eventRows) {
      final date = row['date'] as String;
      final memoCount = (row['memo_count'] as num?)?.toInt() ?? 0;
      final existing = result[date];
      result[date] = DailyCalendarSummary(
        date: date,
        personalExpense: existing?.personalExpense ?? 0,
        personalIncome: existing?.personalIncome ?? 0,
        publicExpense: existing?.publicExpense ?? 0,
        memoCount: memoCount,
        waterCups: existing?.waterCups ?? 0,
      );
    }

    for (final row in waterRows) {
      final date = row['date'] as String;
      final cups = (row['cups'] as num?)?.toInt() ?? 0;
      if (cups <= 0) continue;
      final existing = result[date];
      result[date] = DailyCalendarSummary(
        date: date,
        personalExpense: existing?.personalExpense ?? 0,
        personalIncome: existing?.personalIncome ?? 0,
        publicExpense: existing?.publicExpense ?? 0,
        memoCount: existing?.memoCount ?? 0,
        waterCups: cups,
      );
    }

    return result;
  }

  /// 查詢單日所有收支明細（含分類與選填備忘詳情）
  Future<List<TransactionWithDetails>> getTransactionsByDate(
    String date,
  ) async {
    return _queryWithDetails(
      whereClause: 'WHERE t.date = ?',
      whereArgs: [date],
    );
  }

  /// 查詢綁定至特定備忘／活動 (`event_id`) 的所有帳目明細
  Future<List<TransactionWithDetails>> getTransactionsByEventId(
    int eventId,
  ) async {
    return _queryWithDetails(
      whereClause: 'WHERE t.event_id = ?',
      whereArgs: [eventId],
    );
  }

  /// 依關鍵字搜尋歷史帳目（比對消費說明、分類名稱或關聯待辦標題）
  Future<List<TransactionWithDetails>> searchTransactions(
    String keyword, {
    ExpenseScope? scope,
  }) async {
    final trimmed = keyword.trim();
    if (trimmed.isEmpty) return const [];

    final pattern = '%$trimmed%';
    final conditions = <String>[
      "(t.item_note LIKE ? OR c.name LIKE ? OR COALESCE(e.title, '') LIKE ?)",
    ];
    final args = <Object?>[pattern, pattern, pattern];

    if (scope != null) {
      conditions.add('t.scope = ?');
      args.add(scope.dbValue);
    }

    return _queryWithDetails(
      whereClause: 'WHERE ${conditions.join(' AND ')}',
      whereArgs: args,
    );
  }

  /// 查詢指定月份或全部期間的帳目明細（可依 `personal` / `public` 篩選，供統計報表使用）
  Future<List<TransactionWithDetails>> getTransactionsForReport({
    String? yearMonth,
    ExpenseScope? scope,
  }) async {
    final conditions = <String>[];
    final args = <Object?>[];

    if (yearMonth != null && yearMonth.isNotEmpty) {
      conditions.add('t.date LIKE ?');
      args.add('$yearMonth-%');
    }
    if (scope != null) {
      conditions.add('t.scope = ?');
      args.add(scope.dbValue);
    }

    final whereClause = conditions.isEmpty
        ? ''
        : 'WHERE ${conditions.join(' AND ')}';

    return _queryWithDetails(whereClause: whereClause, whereArgs: args);
  }

  Future<List<TransactionWithDetails>> _queryWithDetails({
    required String whereClause,
    required List<Object?> whereArgs,
  }) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery('''
      SELECT
        t.id AS t_id,
        t.amount AS t_amount,
        t.type AS t_type,
        t.scope AS t_scope,
        t.category_id AS t_category_id,
        t.event_id AS t_event_id,
        t.item_note AS t_item_note,
        t.receipt_path AS t_receipt_path,
        t.date AS t_date,
        t.created_at AS t_created_at,
        c.id AS c_id,
        c.name AS c_name,
        c.type AS c_type,
        c.icon_code AS c_icon_code,
        c.color_hex AS c_color_hex,
        c.quick_notes AS c_quick_notes,
        c.sort_order AS c_sort_order,
        e.id AS e_id,
        e.date AS e_date,
        e.title AS e_title,
        e.note AS e_note,
        e.color_hex AS e_color_hex,
        e.is_completed AS e_is_completed,
        e.created_at AS e_created_at
      FROM transactions t
      INNER JOIN categories c ON t.category_id = c.id
      LEFT JOIN events e ON t.event_id = e.id
      $whereClause
      ORDER BY t.date DESC, t.id DESC
      ''', whereArgs);

    return rows
        .map((row) {
          final transaction = TransactionModel.fromMap({
            'id': row['t_id'],
            'amount': row['t_amount'],
            'type': row['t_type'],
            'scope': row['t_scope'],
            'category_id': row['t_category_id'],
            'event_id': row['t_event_id'],
            'item_note': row['t_item_note'],
            'receipt_path': row['t_receipt_path'],
            'date': row['t_date'],
            'created_at': row['t_created_at'],
          });

          final category = CategoryModel.fromMap({
            'id': row['c_id'],
            'name': row['c_name'],
            'type': row['c_type'],
            'icon_code': row['c_icon_code'],
            'color_hex': row['c_color_hex'],
            'quick_notes': row['c_quick_notes'],
            'sort_order': row['c_sort_order'],
          });

          EventModel? event;
          if (row['e_id'] != null) {
            event = EventModel.fromMap({
              'id': row['e_id'],
              'date': row['e_date'],
              'title': row['e_title'],
              'note': row['e_note'],
              'color_hex': row['e_color_hex'],
              'is_completed': row['e_is_completed'],
              'created_at': row['e_created_at'],
            });
          }

          return TransactionWithDetails(
            transaction: transaction,
            category: category,
            event: event,
          );
        })
        .toList(growable: false);
  }
}
