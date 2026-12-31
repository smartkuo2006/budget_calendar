import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../constants/category_icons.dart';

/// 本地 SQLite 資料庫核心管理類別（維護 `categories`、`events`、`transactions` 三張表）
class AppDatabase {
  AppDatabase({DatabaseFactory? databaseFactory, String? customDbPath})
    : _databaseFactory = databaseFactory,
      _customDbPath = customDbPath;

  static const int schemaVersion = 7;
  static const String dbFileName = 'budget_calendar.db';

  final DatabaseFactory? _databaseFactory;
  final String? _customDbPath;
  Database? _database;
  Future<Database>? _openingFuture;

  Future<Database> get database async {
    if (_database != null && _database!.isOpen) {
      return _database!;
    }
    _openingFuture ??= _initDatabase()
        .then((db) {
          _database = db;
          return db;
        })
        .whenComplete(() {
          _openingFuture = null;
        });
    return _openingFuture!;
  }

  Future<Database> _initDatabase() async {
    final factory = _databaseFactory ?? databaseFactory;
    final String dbPath;
    if (_customDbPath != null) {
      dbPath = _customDbPath;
    } else if (kIsWeb) {
      dbPath = dbFileName;
    } else {
      dbPath = p.join(await factory.getDatabasesPath(), dbFileName);
    }

    return factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        onConfigure: (db) async {
          // 強制啟用 SQLite 外鍵約束（確保 ON DELETE RESTRICT 與 ON DELETE SET NULL 生效）
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: (db, version) async {
          await createTables(db);
          await seedDefaultCategories(db);
        },
        onUpgrade: (db, oldVersion, newVersion) async {
          if (oldVersion < 2) {
            await _createWaterLogsTable(db);
          }
          if (oldVersion < 3) {
            await db.execute(
              'ALTER TABLE events ADD COLUMN is_completed INTEGER NOT NULL DEFAULT 0',
            );
          }
          if (oldVersion < 4) {
            await db.execute(
              'ALTER TABLE transactions ADD COLUMN receipt_path TEXT NULL',
            );
            await _createV4ExtraTables(db);
          }
          if (oldVersion < 5) {
            await _createV5ForeignAndFortuneTables(db);
          }
          if (oldVersion < 6) {
            await _createV6CountdownTable(db);
          }
          if (oldVersion < 7) {
            await _createV7Indexes(db);
          }
        },
      ),
    );
  }

  static Future<void> _createV7Indexes(DatabaseExecutor db) async {
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_foreign_tx_currency_date ON foreign_transactions(currency_code, date)',
    );
  }

  static Future<void> _createV6CountdownTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS countdown_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        target_date TEXT NOT NULL,
        color_hex TEXT NOT NULL DEFAULT '#4A90E2',
        icon_key TEXT NOT NULL DEFAULT 'event',
        created_at TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _createV5ForeignAndFortuneTables(
    DatabaseExecutor db,
  ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS foreign_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount INTEGER NOT NULL CHECK(amount > 0),
        type TEXT NOT NULL CHECK(type IN ('expense', 'income')),
        currency_code TEXT NOT NULL DEFAULT 'JPY',
        exchange_rate REAL NOT NULL DEFAULT 0.215,
        twd_equivalent INTEGER NOT NULL DEFAULT 0,
        item_note TEXT NOT NULL DEFAULT '',
        category_tag TEXT NOT NULL DEFAULT '購物',
        date TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_foreign_tx_date ON foreign_transactions(date)',
    );
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_fortunes (
        date TEXT PRIMARY KEY,
        rank TEXT NOT NULL,
        wealth_stars INTEGER NOT NULL,
        wealth_advice TEXT NOT NULL,
        general_advice TEXT NOT NULL,
        lucky_character TEXT NOT NULL,
        lucky_color_hex TEXT NOT NULL,
        lucky_item TEXT NOT NULL,
        drawn_at TEXT NOT NULL
      )
    ''');
  }

  static Future<void> _createV4ExtraTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS savings_goals (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        title TEXT NOT NULL,
        target_amount INTEGER NOT NULL CHECK(target_amount > 0),
        saved_amount INTEGER NOT NULL DEFAULT 0 CHECK(saved_amount >= 0),
        color_hex TEXT NOT NULL DEFAULT '#EC407A',
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS debts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        person_name TEXT NOT NULL,
        item_note TEXT NOT NULL,
        amount INTEGER NOT NULL CHECK(amount > 0),
        direction TEXT NOT NULL CHECK(direction IN ('owed_to_me', 'i_owe')),
        is_settled INTEGER NOT NULL DEFAULT 0,
        date TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS weekly_courses (
        weekday INTEGER PRIMARY KEY CHECK(weekday BETWEEN 1 AND 7),
        courses_text TEXT NOT NULL DEFAULT ''
      )
    ''');
  }

  static Future<void> _createWaterLogsTable(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS water_logs (
        date TEXT PRIMARY KEY,
        cups INTEGER NOT NULL DEFAULT 0 CHECK(cups >= 0),
        updated_at TEXT NOT NULL
      )
    ''');
  }

  /// 建立三張核心資料表與查詢索引
  static Future<void> createTables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE categories (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        type TEXT NOT NULL CHECK(type IN ('expense', 'income')),
        icon_code INTEGER NOT NULL,
        color_hex TEXT NOT NULL,
        quick_notes TEXT NOT NULL DEFAULT '[]',
        sort_order INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT NOT NULL,
        title TEXT NOT NULL,
        note TEXT,
        color_hex TEXT NOT NULL DEFAULT '#F59E0B',
        is_completed INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        amount INTEGER NOT NULL CHECK(amount > 0),
        type TEXT NOT NULL CHECK(type IN ('expense', 'income')),
        scope TEXT NOT NULL DEFAULT 'personal' CHECK(scope IN ('personal', 'public')),
        category_id INTEGER NOT NULL,
        event_id INTEGER NULL,
        item_note TEXT NOT NULL DEFAULT '',
        receipt_path TEXT NULL,
        date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        FOREIGN KEY (category_id) REFERENCES categories(id) ON DELETE RESTRICT,
        FOREIGN KEY (event_id) REFERENCES events(id) ON DELETE SET NULL
      )
    ''');

    // 建立高效查詢索引
    await db.execute('CREATE INDEX idx_events_date ON events(date)');
    await db.execute(
      'CREATE INDEX idx_transactions_date ON transactions(date)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_scope ON transactions(scope)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_category ON transactions(category_id)',
    );
    await db.execute(
      'CREATE INDEX idx_transactions_event ON transactions(event_id)',
    );
    await _createWaterLogsTable(db);
    await _createV4ExtraTables(db);
    await _createV5ForeignAndFortuneTables(db);
    await _createV6CountdownTable(db);
    await _createV7Indexes(db);
  }

  /// 寫入貼合學生日常的預設彩色分類與常用詞快捷鍵
  static Future<void> seedDefaultCategories(DatabaseExecutor db) async {
    final defaults = <Map<String, Object?>>[
      {
        'name': '交通',
        'type': 'expense',
        'icon_code': CategoryIcons.bus,
        'color_hex': '#4A90E2',
        'quick_notes': jsonEncode(['搭公車', '搭捷運', '火車', 'YouBike']),
        'sort_order': 1,
      },
      {
        'name': '飲食',
        'type': 'expense',
        'icon_code': CategoryIcons.food,
        'color_hex': '#FF8A65',
        'quick_notes': jsonEncode(['買早餐', '買午餐', '買晚餐', '買飲料', '學餐', '超商']),
        'sort_order': 2,
      },
      {
        'name': '學業',
        'type': 'expense',
        'icon_code': CategoryIcons.study,
        'color_hex': '#7E57C2',
        'quick_notes': jsonEncode(['印講義', '買文具', '買書']),
        'sort_order': 3,
      },
      {
        'name': '日常',
        'type': 'expense',
        'icon_code': CategoryIcons.shopping,
        'color_hex': '#26A69A',
        'quick_notes': jsonEncode(['日用品', '網購', '剪頭髮']),
        'sort_order': 4,
      },
      {
        'name': '社團活動',
        'type': 'expense',
        'icon_code': CategoryIcons.group,
        'color_hex': '#EC407A',
        'quick_notes': jsonEncode(['社團採買', '聚餐', '場地器材']),
        'sort_order': 5,
      },
      {
        'name': '娛樂',
        'type': 'expense',
        'icon_code': CategoryIcons.game,
        'color_hex': '#FFCA28',
        'quick_notes': jsonEncode(['看電影', '出遊', '訂閱服務']),
        'sort_order': 6,
      },
      {
        'name': '其他花費',
        'type': 'expense',
        'icon_code': CategoryIcons.more,
        'color_hex': '#78909C',
        'quick_notes': jsonEncode(['看診買藥', '其他']),
        'sort_order': 7,
      },
      {
        'name': '生活費',
        'type': 'income',
        'icon_code': CategoryIcons.allowance,
        'color_hex': '#43A047',
        'quick_notes': jsonEncode(['上學生活費', '零用錢', '初始餘額']),
        'sort_order': 101,
      },
      {
        'name': '其他收入',
        'type': 'income',
        'icon_code': CategoryIcons.gift,
        'color_hex': '#00ACC1',
        'quick_notes': jsonEncode(['打工薪資', '獎學金', '紅包']),
        'sort_order': 102,
      },
    ];

    for (final item in defaults) {
      await db.insert('categories', item);
    }
  }

  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
      _database = null;
    }
  }
}
