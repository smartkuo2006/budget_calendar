import 'dart:math';
import 'package:sqflite/sqflite.dart';
import '../core/constants/character_birthdays.dart';
import '../core/database/app_database.dart';
import '../models/foreign_and_fortune_models.dart';

/// 獨立外幣帳本 Repository（與台幣 `transactions` 資料表完全隔離）
class ForeignLedgerRepository {
  const ForeignLedgerRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<int> insertTransaction(ForeignTransactionModel tx) async {
    final db = await _appDatabase.database;
    return db.insert('foreign_transactions', tx.toMap());
  }

  Future<void> updateTransaction(ForeignTransactionModel tx) async {
    if (tx.id == null) return;
    final db = await _appDatabase.database;
    await db.update(
      'foreign_transactions',
      tx.toMap(),
      where: 'id = ?',
      whereArgs: [tx.id],
    );
  }

  Future<void> deleteTransaction(int id) async {
    final db = await _appDatabase.database;
    await db.delete('foreign_transactions', where: 'id = ?', whereArgs: [id]);
  }

  /// 取得指定外幣目前的可用餘額（所有入金加總 − 花費加總）
  Future<int> getForeignWalletBalance(String currencyCode) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE -amount END), 0) AS balance
      FROM foreign_transactions
      WHERE currency_code = ?
      ''',
      [currencyCode],
    );
    return (rows.first['balance'] as num?)?.toInt() ?? 0;
  }

  /// 取得指定月份（`yyyy-MM`）的外幣花費總額
  Future<int> getMonthExpenseTotal(
    String monthPrefix,
    String currencyCode,
  ) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(amount), 0) AS total
      FROM foreign_transactions
      WHERE type = 'expense' AND currency_code = ? AND date LIKE ?
      ''',
      [currencyCode, '$monthPrefix-%'],
    );
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  /// 取得指定月份（`yyyy-MM`）外幣花費依當時匯率折算的台幣總額
  Future<int> getMonthTwdExpenseTotal(
    String monthPrefix,
    String currencyCode,
  ) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT COALESCE(SUM(twd_equivalent), 0) AS total
      FROM foreign_transactions
      WHERE type = 'expense' AND currency_code = ? AND date LIKE ?
      ''',
      [currencyCode, '$monthPrefix-%'],
    );
    return (rows.first['total'] as num?)?.toInt() ?? 0;
  }

  /// 依日期彙整指定月份的外幣花費與入金，供月曆格顯示
  Future<Map<String, ForeignDailySummary>> getDailySummariesForMonth(
    String monthPrefix,
    String currencyCode,
  ) async {
    final db = await _appDatabase.database;
    final rows = await db.rawQuery(
      '''
      SELECT
        date,
        COALESCE(SUM(CASE WHEN type = 'expense' THEN amount ELSE 0 END), 0) AS expense_total,
        COALESCE(SUM(CASE WHEN type = 'income' THEN amount ELSE 0 END), 0) AS income_total
      FROM foreign_transactions
      WHERE currency_code = ? AND date LIKE ?
      GROUP BY date
      ''',
      [currencyCode, '$monthPrefix-%'],
    );

    final map = <String, ForeignDailySummary>{};
    for (final row in rows) {
      final date = row['date'].toString();
      map[date] = ForeignDailySummary(
        date: date,
        expense: (row['expense_total'] as num?)?.toInt() ?? 0,
        income: (row['income_total'] as num?)?.toInt() ?? 0,
      );
    }
    return map;
  }

  /// 取得指定日期的外幣交易明細（可選填幣別篩選）
  Future<List<ForeignTransactionModel>> getTransactionsByDate(
    String date, {
    String? currencyCode,
  }) async {
    final db = await _appDatabase.database;
    final where = currencyCode == null
        ? 'date = ?'
        : 'date = ? AND currency_code = ?';
    final whereArgs = currencyCode == null ? [date] : [date, currencyCode];

    final rows = await db.query(
      'foreign_transactions',
      where: where,
      whereArgs: whereArgs,
      orderBy: 'id DESC',
    );
    return rows.map(ForeignTransactionModel.fromMap).toList(growable: false);
  }
}

/// 每日日式御神籤（Omikuji）運勢 Repository（嚴格保證每天只抽一次、跨日不覆蓋）
class FortuneRepository {
  const FortuneRepository(this._appDatabase);

  final AppDatabase _appDatabase;

  Future<DailyFortuneModel?> getFortuneByDate(String date) async {
    final db = await _appDatabase.database;
    final rows = await db.query(
      'daily_fortunes',
      where: 'date = ?',
      whereArgs: [date],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return DailyFortuneModel.fromMap(rows.first);
  }

  /// 抽取並儲存指定日期的運勢籤；若該日已抽過，直接回傳已存在的結果
  Future<DailyFortuneModel> drawAndSaveFortune(
    String date, {
    Random? random,
  }) async {
    final existing = await getFortuneByDate(date);
    if (existing != null) return existing;

    final rng = random ?? Random();
    final template = _pickWeightedTemplate(rng);
    final character =
        CharacterBirthdays.all[rng.nextInt(CharacterBirthdays.all.length)];
    final luckyItem = _luckyItems[rng.nextInt(_luckyItems.length)];

    final generated = DailyFortuneModel(
      date: date,
      rank: template.rank,
      wealthStars: template.wealthStars,
      wealthAdvice:
          template.wealthPool[rng.nextInt(template.wealthPool.length)],
      generalAdvice:
          template.generalPool[rng.nextInt(template.generalPool.length)],
      luckyCharacter: '${character.name}（${character.band}）',
      luckyColorHex: character.colorHex,
      luckyItem: luckyItem,
      drawnAt: DateTime.now().toIso8601String(),
    );

    final db = await _appDatabase.database;
    await db.insert(
      'daily_fortunes',
      generated.toMap(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    return (await getFortuneByDate(date)) ?? generated;
  }

  static _FortuneTierTemplate _pickWeightedTemplate(Random rng) {
    // 權重：大吉 16%、中吉 24%、小吉 24%、吉 18%、末吉 12%、凶 6%
    final roll = rng.nextInt(100);
    if (roll < 16) return _tierTemplates[0];
    if (roll < 40) return _tierTemplates[1];
    if (roll < 64) return _tierTemplates[2];
    if (roll < 82) return _tierTemplates[3];
    if (roll < 94) return _tierTemplates[4];
    return _tierTemplates[5];
  }

  static const List<String> _luckyItems = [
    '冰美式咖啡',
    '推角造型吊飾',
    '線圈筆記本',
    '零錢小包',
    '應援手環',
    '抹茶拿鐵',
    '空扭蛋殼',
    '晴雨兩用折疊傘',
    '悠遊卡套',
    '便利貼',
    '藍牙耳機',
    '帆布托特包',
  ];

  static const List<_FortuneTierTemplate> _tierTemplates = [
    _FortuneTierTemplate(
      rank: '大吉',
      wealthStars: 5,
      wealthPool: [
        '財運爆棚！抽盲盒或一番賞容易一發入魂，但仍記得先守住夢想撲滿底線喔。',
        '今天精準眼光滿點，買周邊或點餐都能挑到性價比最高的心頭好！',
        '守財與偏財運雙旺，順手把多省下的零錢投進夢想撲滿會更順利。',
      ],
      generalPool: [
        '精神飽滿的一天！課堂報告、練團或趕工都能一次到位，效率超高。',
        '人際磁場超佳，主動和同學或推友搭話會有意想不到的好消息！',
      ],
    ),
    _FortuneTierTemplate(
      rank: '中吉',
      wealthStars: 4,
      wealthPool: [
        '花費節奏穩健，適合安排一筆小確幸下午茶，或趁折扣添購必需品。',
        '手頭控制得剛剛好，月底對帳時會感謝今天冷靜比較的自己！',
      ],
      generalPool: [
        '按部就班就能收穫滿滿成就感，別忘了定期起來伸展喝杯溫水。',
        '適合整理待辦清單與書桌，心情清爽後靈感就會接連報到。',
      ],
    ),
    _FortuneTierTemplate(
      rank: '小吉',
      wealthStars: 4,
      wealthPool: ['小額消費有驚喜，超商湊折扣或點數折抵剛剛好派上用場！', '今天記清楚每一筆銅板開銷，零消費日星星其實離你不遠喔。'],
      generalPool: [
        '平穩又可愛的一天，通勤時聽首推團的歌會讓整天心情亮起來。',
        '小事順利就是好預兆，早點完成功課就能安心享受自由時間。',
      ],
    ),
    _FortuneTierTemplate(
      rank: '吉',
      wealthStars: 3,
      wealthPool: [
        '收支平衡日！吃飯前先看一眼個人錢包餘額，就能安心點餐不超支。',
        '適合幫朋友記清楚代墊款項，帳目分明大家相處更自在。',
      ],
      generalPool: [
        '穩紮穩打的一天，別忘了多喝幾杯水照顧自己的喉嚨與精神。',
        '遇到猶豫不決的小事就先放進待辦清單，下午思路會更清晰。',
      ],
    ),
    _FortuneTierTemplate(
      rank: '末吉',
      wealthStars: 2,
      wealthPool: [
        '逛網拍或經過轉蛋機先深呼吸三秒，寫下品項睡一覺再決定買不買！',
        '今天容易被限定包裝吸引，開啟錢包小眼睛先把預算藏起來剛剛好。',
      ],
      generalPool: [
        '慢一點也沒關係，先把最重要的一件待辦打勾就已經很棒了。',
        '出門前再確認一次鑰匙、學生證與悠遊卡有沒有乖乖放進包包。',
      ],
    ),
    _FortuneTierTemplate(
      rank: '凶',
      wealthStars: 1,
      wealthPool: [
        '今日宜守不宜衝動！遠離抽卡、扭蛋與限時優惠頁，就能反轉成零消費省錢神人。',
        '小心隱形小額加價購！自己帶水壺與點心出門就是今天最強的招財護身符。',
      ],
      generalPool: [
        '把凶籤當成神社幫你先擋掉小迷糊的提醒，今天早點休息、聽推角歌療癒一下吧！',
        '放慢腳步專心顧好手邊工作與課業，避開急躁就能安穩度過一整天。',
      ],
    ),
  ];
}

class _FortuneTierTemplate {
  const _FortuneTierTemplate({
    required this.rank,
    required this.wealthStars,
    required this.wealthPool,
    required this.generalPool,
  });

  final String rank;
  final int wealthStars;
  final List<String> wealthPool;
  final List<String> generalPool;
}
