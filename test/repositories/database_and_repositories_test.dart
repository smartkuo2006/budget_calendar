import 'package:budget_calendar/core/constants/character_birthdays.dart';
import 'package:budget_calendar/core/database/app_database.dart';
import 'package:budget_calendar/core/services/app_update_service.dart';
import 'package:budget_calendar/core/services/exchange_rate_service.dart';
import 'package:budget_calendar/core/utils/quick_math_evaluator.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:budget_calendar/models/category_model.dart';
import 'package:budget_calendar/models/event_model.dart';
import 'package:budget_calendar/models/extra_feature_models.dart';
import 'package:budget_calendar/models/foreign_and_fortune_models.dart';
import 'package:budget_calendar/models/transaction_model.dart';
import 'package:budget_calendar/repositories/backup_repository.dart';
import 'package:budget_calendar/repositories/category_repository.dart';
import 'package:budget_calendar/repositories/event_repository.dart';
import 'package:budget_calendar/repositories/extra_features_repository.dart';
import 'package:budget_calendar/repositories/foreign_and_fortune_repository.dart';
import 'package:budget_calendar/repositories/transaction_repository.dart';
import 'package:budget_calendar/repositories/water_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  group('Phase 1 SQLite & Repositories', () {
    late AppDatabase appDb;
    late CategoryRepository categoryRepo;
    late EventRepository eventRepo;
    late TransactionRepository txRepo;
    late BackupRepository backupRepo;
    late WaterRepository waterRepo;

    setUp(() {
      appDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customDbPath: inMemoryDatabasePath,
      );
      categoryRepo = CategoryRepository(appDb);
      eventRepo = EventRepository(appDb);
      txRepo = TransactionRepository(appDb);
      backupRepo = BackupRepository(appDb);
      waterRepo = WaterRepository(appDb);
    });

    tearDown(() async {
      await appDb.close();
    });

    test('seeds default categories with student quick notes', () async {
      final categories = await categoryRepo.getAllCategories();
      expect(categories.length, greaterThanOrEqualTo(8));

      final transport = categories.firstWhere((c) => c.name == '交通');
      expect(transport.type, equals(TransactionType.expense));
      expect(transport.quickNotes, containsAll(['搭公車', '搭捷運']));

      final allowance = categories.firstWhere((c) => c.name == '生活費');
      expect(allowance.type, equals(TransactionType.income));
      expect(allowance.quickNotes, contains('上學生活費'));
    });

    test(
      'calculates personal wallet balance excluding public expenses',
      () async {
        final categories = await categoryRepo.getAllCategories();
        final allowanceCat = categories.firstWhere((c) => c.name == '生活費');
        final transportCat = categories.firstWhere((c) => c.name == '交通');
        final groupCat = categories.firstWhere((c) => c.name == '社團活動');

        // 1. 一鍵入帳上學生活費 +6000
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 6000,
            type: TransactionType.income,
            scope: ExpenseScope.personal,
            categoryId: allowanceCat.id!,
            itemNote: '上學生活費',
            date: '2026-12-01',
            createdAt: '2026-12-01T08:00:00',
          ),
        );

        // 2. 個人搭公車 -15、搭捷運 -25
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 15,
            type: TransactionType.expense,
            scope: ExpenseScope.personal,
            categoryId: transportCat.id!,
            itemNote: '搭公車',
            date: '2026-12-01',
            createdAt: '2026-12-01T09:00:00',
          ),
        );
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 25,
            type: TransactionType.expense,
            scope: ExpenseScope.personal,
            categoryId: transportCat.id!,
            itemNote: '搭捷運',
            date: '2026-12-01',
            createdAt: '2026-12-01T18:00:00',
          ),
        );

        // 3. 公費社團採買 -500（不應扣除個人錢包剩餘總額！）
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 500,
            type: TransactionType.expense,
            scope: ExpenseScope.public,
            categoryId: groupCat.id!,
            itemNote: '社團採買',
            date: '2026-12-01',
            createdAt: '2026-12-01T19:00:00',
          ),
        );

        final walletBalance = await txRepo.getPersonalWalletBalance();
        expect(walletBalance, equals(5960)); // 6000 - 15 - 25 = 5960

        // 4. 公費入帳 +2000 -> 公費剩餘應為 2000 - 500 = 1500，且個人錢包維持 5960
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 2000,
            type: TransactionType.income,
            scope: ExpenseScope.public,
            categoryId: allowanceCat.id!,
            itemNote: '領社團公費',
            date: '2026-12-01',
            createdAt: '2026-12-01T20:00:00',
          ),
        );
        expect(await txRepo.getPublicWalletBalance(), equals(1500));
        expect(await txRepo.getPersonalWalletBalance(), equals(5960));

        final monthTotals = await txRepo.getMonthTotals('2026-12');
        expect(monthTotals.personalIncome, equals(6000));
        expect(monthTotals.personalExpense, equals(40));
        expect(monthTotals.publicExpense, equals(500));

        final dailyMap = await txRepo.getDailySummariesForMonth('2026-12');
        final dec01 = dailyMap['2026-12-01']!;
        expect(dec01.personalExpense, equals(40));
        expect(dec01.personalIncome, equals(6000));
        expect(dec01.publicExpense, equals(500));
        expect(dec01.hasPublicExpense, isTrue);
      },
    );

    test('supports optional event_id binding and ON DELETE SET NULL', () async {
      final categories = await categoryRepo.getAllCategories();
      final foodCat = categories.firstWhere((c) => c.name == '飲食');

      final eventId = await eventRepo.insertEvent(
        const EventModel(
          date: '2026-12-05',
          title: '期末聚餐備忘',
          createdAt: '2026-12-05T10:00:00',
        ),
      );

      await txRepo.insertTransaction(
        TransactionModel(
          amount: 280,
          type: TransactionType.expense,
          scope: ExpenseScope.personal,
          categoryId: foodCat.id!,
          eventId: eventId,
          itemNote: '吃火鍋',
          date: '2026-12-05',
          createdAt: '2026-12-05T19:30:00',
        ),
      );

      final boundList = await txRepo.getTransactionsByEventId(eventId);
      expect(boundList.length, equals(1));
      expect(boundList.first.event?.title, equals('期末聚餐備忘'));

      // 測試待辦打勾完成與取消打勾
      await eventRepo.toggleEventCompleted(eventId, true);
      final checkedEvents = await eventRepo.getEventsByDate('2026-12-05');
      expect(checkedEvents.single.isCompleted, isTrue);

      // 刪除備忘後，帳目本身保留且 eventId 自動變為 null
      await eventRepo.deleteEvent(eventId);
      final dayList = await txRepo.getTransactionsByDate('2026-12-05');
      expect(dayList.length, equals(1));
      expect(dayList.first.transaction.amount, equals(280));
      expect(dayList.first.transaction.eventId, isNull);
    });

    test(
      'blocks deleting a category in use and round-trips JSON backup',
      () async {
        final categories = await categoryRepo.getAllCategories();
        final busCat = categories.firstWhere((c) => c.name == '交通');

        await txRepo.insertTransaction(
          TransactionModel(
            amount: 20,
            type: TransactionType.expense,
            categoryId: busCat.id!,
            itemNote: '搭公車',
            date: '2026-12-02',
            createdAt: '2026-12-02T08:00:00',
          ),
        );

        await expectLater(
          categoryRepo.deleteCategory(busCat.id!),
          throwsA(isA<CategoryInUseException>()),
        );

        // 匯出 JSON 備份 -> 重置 -> 驗證並還原
        final exportedJson = await backupRepo.exportToJsonString();
        await backupRepo.resetAllData();
        expect(await txRepo.getPersonalWalletBalance(), equals(0));

        final preview = backupRepo.validateAndParseJson(exportedJson);
        expect(preview.transactions.length, equals(1));

        await backupRepo.restoreFromPreview(preview);
        expect(await txRepo.getPersonalWalletBalance(), equals(-20));
      },
    );

    test(
      'tracks daily water cups and preserves water_logs in JSON backup',
      () async {
        expect(await waterRepo.getCupsByDate('2026-12-02'), equals(0));

        await waterRepo.adjustCups('2026-12-02', 3);
        expect(await waterRepo.getCupsByDate('2026-12-02'), equals(3));

        await waterRepo.adjustCups('2026-12-02', -1);
        expect(await waterRepo.getCupsByDate('2026-12-02'), equals(2));

        final summaries = await txRepo.getDailySummariesForMonth('2026-12');
        expect(summaries['2026-12-02']?.waterCups, equals(2));
        expect(summaries['2026-12-02']?.hasWater, isTrue);

        final jsonStr = await backupRepo.exportToJsonString();
        await backupRepo.resetAllData();
        expect(await waterRepo.getCupsByDate('2026-12-02'), equals(0));

        final preview = backupRepo.validateAndParseJson(jsonStr);
        expect(preview.waterLogs.length, equals(1));
        await backupRepo.restoreFromPreview(preview);
        expect(await waterRepo.getCupsByDate('2026-12-02'), equals(2));
      },
    );

    test('contains all 26 BanG Dream! Our Notes character birthdays', () {
      expect(CharacterBirthdays.all.length, equals(26));

      final dec10 = CharacterBirthdays.forDate(DateTime(2026, 12, 10));
      expect(dec10.single.name, equals('琴平凪'));

      final dec15 = CharacterBirthdays.forDate(DateTime(2027, 12, 15));
      expect(dec15.single.name, equals('澤海奏多'));

      final upcoming = CharacterBirthdays.nextUpcoming(DateTime(2026, 12, 20));
      expect(upcoming.character.name, equals('若葉睦'));
      expect(upcoming.daysUntil, equals(25));
    });

    test(
      'evaluates +/- quick math, searches keywords, and rolls over overdue tasks',
      () async {
        // 1. 驗證數字鍵盤 + / - 順手算
        expect(QuickMathEvaluator.evaluate('39+25'), equals(64));
        expect(QuickMathEvaluator.evaluate('150-30+15'), equals(135));
        expect(QuickMathEvaluator.evaluate('39+'), equals(39));

        // 2. 驗證關鍵字搜尋帳目
        final categories = await categoryRepo.getAllCategories();
        final transportCat = categories.firstWhere((c) => c.name == '交通');
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 25,
            type: TransactionType.expense,
            categoryId: transportCat.id!,
            itemNote: '搭捷運去學校',
            date: '2026-12-01',
            createdAt: '2026-12-01T08:00:00',
          ),
        );
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 25,
            type: TransactionType.expense,
            categoryId: transportCat.id!,
            itemNote: '搭捷運回家',
            date: '2026-12-02',
            createdAt: '2026-12-02T18:00:00',
          ),
        );
        final searchHits = await txRepo.searchTransactions('捷運');
        expect(searchHits.length, equals(2));

        // 3. 驗證昨天未完成待辦一鍵順延至今天
        final overdueId = await eventRepo.insertEvent(
          const EventModel(
            date: '2026-12-01',
            title: '繳交社團企劃書',
            isCompleted: false,
            createdAt: '2026-12-01T10:00:00',
          ),
        );
        final doneId = await eventRepo.insertEvent(
          const EventModel(
            date: '2026-12-01',
            title: '已完成事項不順延',
            isCompleted: true,
            createdAt: '2026-12-01T11:00:00',
          ),
        );
        expect(doneId, greaterThan(0));

        final overdueList = await eventRepo.getOverdueUncompletedEvents(
          '2026-12-02',
        );
        expect(overdueList.length, equals(1));
        expect(overdueList.single.id, equals(overdueId));

        await eventRepo.rolloverEventsToDate([overdueId], '2026-12-02');
        expect(
          await eventRepo.getOverdueUncompletedEvents('2026-12-02'),
          isEmpty,
        );
        final todayTasks = await eventRepo.getEventsByDate('2026-12-02');
        expect(todayTasks.single.title, equals('繳交社團企劃書'));
      },
    );

    test(
      'evaluates +/- quick math, searches keywords, and rolls over overdue tasks',
      () async {
        // 1. 驗證數字鍵盤 + / - 順手算
        expect(QuickMathEvaluator.evaluate('39+25'), equals(64));
        expect(QuickMathEvaluator.evaluate('150-30+15'), equals(135));
        expect(QuickMathEvaluator.evaluate('39+'), equals(39));

        // 2. 驗證關鍵字搜尋帳目
        final categories = await categoryRepo.getAllCategories();
        final transportCat = categories.firstWhere((c) => c.name == '交通');
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 25,
            type: TransactionType.expense,
            categoryId: transportCat.id!,
            itemNote: '搭捷運去學校',
            date: '2026-12-01',
            createdAt: '2026-12-01T08:00:00',
          ),
        );
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 25,
            type: TransactionType.expense,
            categoryId: transportCat.id!,
            itemNote: '搭捷運回家',
            date: '2026-12-02',
            createdAt: '2026-12-02T18:00:00',
          ),
        );
        final searchHits = await txRepo.searchTransactions('捷運');
        expect(searchHits.length, equals(2));

        // 3. 驗證昨天未完成待辦一鍵順延至今天
        final overdueId = await eventRepo.insertEvent(
          const EventModel(
            date: '2026-12-01',
            title: '繳交社團企劃書',
            isCompleted: false,
            createdAt: '2026-12-01T10:00:00',
          ),
        );
        final doneId = await eventRepo.insertEvent(
          const EventModel(
            date: '2026-12-01',
            title: '已完成事項不順延',
            isCompleted: true,
            createdAt: '2026-12-01T11:00:00',
          ),
        );
        expect(doneId, greaterThan(0));

        final overdueList = await eventRepo.getOverdueUncompletedEvents(
          '2026-12-02',
        );
        expect(overdueList.length, equals(1));
        expect(overdueList.single.id, equals(overdueId));

        await eventRepo.rolloverEventsToDate([overdueId], '2026-12-02');
        expect(
          await eventRepo.getOverdueUncompletedEvents('2026-12-02'),
          isEmpty,
        );
        final todayTasks = await eventRepo.getEventsByDate('2026-12-02');
        expect(todayTasks.single.title, equals('繳交社團企劃書'));
      },
    );

    test(
      'supports v2.0 piggy banks, debts, weekly courses, and JSON backup',
      () async {
        final extraRepo = ExtraFeaturesRepository(appDb);
        final categories = await categoryRepo.getAllCategories();
        final allowanceCat = categories.firstWhere((c) => c.name == '生活費');

        // 存入個人錢包 6000
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 6000,
            type: TransactionType.income,
            scope: ExpenseScope.personal,
            categoryId: allowanceCat.id!,
            itemNote: '上學生活費',
            receiptPath: 'data:image/jpeg;base64,AA==',
            date: '2026-12-03',
            createdAt: '2026-12-03T08:00:00',
          ),
        );
        expect(await txRepo.getPersonalWalletBalance(), equals(6000));

        // 建立夢想撲滿並投入 1500 -> 日常可用個人錢包自動變為 4500！
        final goalId = await extraRepo.insertSavingsGoal(
          const SavingsGoalModel(
            title: '買演唱會門票',
            targetAmount: 2500,
            createdAt: '2026-12-03T09:00:00',
          ),
        );
        await extraRepo.adjustSavingsGoalAmount(goalId, 1500);
        expect(await extraRepo.getTotalLockedInPiggyBanks(), equals(1500));
        expect(await txRepo.getPersonalWalletBalance(), equals(4500));

        // 新增幫朋友代墊紀錄與每週固定課表
        final debtId = await extraRepo.insertDebt(
          const DebtRecordModel(
            personName: '阿明',
            itemNote: '代買飲料',
            amount: 60,
            direction: DebtDirection.owedToMe,
            date: '2026-12-03',
            createdAt: '2026-12-03T12:00:00',
          ),
        );
        await extraRepo.setDebtSettled(debtId, true);
        await extraRepo.setWeekdayCourses(1, '早八微積分、下午程式設計');

        // 驗證 JSON 完整備份與還原
        final jsonStr = await backupRepo.exportToJsonString();
        await backupRepo.resetAllData();
        expect(await extraRepo.getTotalLockedInPiggyBanks(), equals(0));

        final preview = backupRepo.validateAndParseJson(jsonStr);
        expect(preview.savingsGoals.length, equals(1));
        expect(preview.debts.length, equals(1));
        expect(preview.weeklyCourses[1], equals('早八微積分、下午程式設計'));

        await backupRepo.restoreFromPreview(preview);
        expect(await txRepo.getPersonalWalletBalance(), equals(4500));
        final txDay = await txRepo.getTransactionsByDate('2026-12-03');
        expect(txDay.single.transaction.hasReceipt, isTrue);
      },
    );

    test(
      'supports v2.0 piggy banks, debts, weekly courses, and JSON backup',
      () async {
        final extraRepo = ExtraFeaturesRepository(appDb);
        final categories = await categoryRepo.getAllCategories();
        final allowanceCat = categories.firstWhere((c) => c.name == '生活費');

        // 存入個人錢包 6000
        await txRepo.insertTransaction(
          TransactionModel(
            amount: 6000,
            type: TransactionType.income,
            scope: ExpenseScope.personal,
            categoryId: allowanceCat.id!,
            itemNote: '上學生活費',
            receiptPath: 'data:image/jpeg;base64,AA==',
            date: '2026-12-03',
            createdAt: '2026-12-03T08:00:00',
          ),
        );
        expect(await txRepo.getPersonalWalletBalance(), equals(6000));

        // 建立夢想撲滿並投入 1500 -> 日常可用個人錢包自動變為 4500！
        final goalId = await extraRepo.insertSavingsGoal(
          const SavingsGoalModel(
            title: '買演唱會門票',
            targetAmount: 2500,
            createdAt: '2026-12-03T09:00:00',
          ),
        );
        await extraRepo.adjustSavingsGoalAmount(goalId, 1500);
        expect(await extraRepo.getTotalLockedInPiggyBanks(), equals(1500));
        expect(await txRepo.getPersonalWalletBalance(), equals(4500));

        // 新增幫朋友代墊紀錄與每週固定課表
        final debtId = await extraRepo.insertDebt(
          const DebtRecordModel(
            personName: '阿明',
            itemNote: '代買飲料',
            amount: 60,
            direction: DebtDirection.owedToMe,
            date: '2026-12-03',
            createdAt: '2026-12-03T12:00:00',
          ),
        );
        await extraRepo.setDebtSettled(debtId, true);
        await extraRepo.setWeekdayCourses(1, '早八微積分、下午程式設計');

        // 驗證 JSON 完整備份與還原
        final jsonStr = await backupRepo.exportToJsonString();
        await backupRepo.resetAllData();
        expect(await extraRepo.getTotalLockedInPiggyBanks(), equals(0));

        final preview = backupRepo.validateAndParseJson(jsonStr);
        expect(preview.savingsGoals.length, equals(1));
        expect(preview.debts.length, equals(1));
        expect(preview.weeklyCourses[1], equals('早八微積分、下午程式設計'));

        await backupRepo.restoreFromPreview(preview);
        expect(await txRepo.getPersonalWalletBalance(), equals(4500));
        final txDay = await txRepo.getTransactionsByDate('2026-12-03');
        expect(txDay.single.transaction.hasReceipt, isTrue);
      },
    );

    test(
      'isolates foreign ledger from TWD balances, limits fortune to 1 draw/day, and round-trips v5 backup',
      () async {
        final foreignRepo = ForeignLedgerRepository(appDb);
        final fortuneRepo = FortuneRepository(appDb);

        // 1. 外幣入金 +10,000 JPY 與外幣支出 -2,500 JPY，台幣錢包維持 0 完全不受影響
        await foreignRepo.insertTransaction(
          const ForeignTransactionModel(
            amount: 10000,
            type: TransactionType.income,
            currencyCode: 'JPY',
            exchangeRate: 0.215,
            twdEquivalent: 2150,
            itemNote: '銀行換匯日幣',
            categoryTag: '換匯',
            date: '2026-12-03',
            createdAt: '2026-12-03T08:00:00',
          ),
        );
        await foreignRepo.insertTransaction(
          const ForeignTransactionModel(
            amount: 2500,
            type: TransactionType.expense,
            currencyCode: 'JPY',
            exchangeRate: 0.215,
            twdEquivalent: 538,
            itemNote: '買推角壓克力立牌',
            categoryTag: '買周邊',
            date: '2026-12-03',
            createdAt: '2026-12-03T14:00:00',
          ),
        );

        expect(await foreignRepo.getForeignWalletBalance('JPY'), equals(7500));
        expect(
          await foreignRepo.getMonthExpenseTotal('2026-12', 'JPY'),
          equals(2500),
        );
        expect(
          await foreignRepo.getMonthTwdExpenseTotal('2026-12', 'JPY'),
          equals(538),
        );
        expect(await txRepo.getPersonalWalletBalance(), equals(0));
        expect(await txRepo.getPublicWalletBalance(), equals(0));

        final monthMap = await foreignRepo.getDailySummariesForMonth(
          '2026-12',
          'JPY',
        );
        expect(monthMap['2026-12-03']?.income, equals(10000));
        expect(monthMap['2026-12-03']?.expense, equals(2500));

        // 2. 每日御神籤同一天重複抽取必回傳同一支籤
        final firstDraw = await fortuneRepo.drawAndSaveFortune('2026-12-03');
        final secondDraw = await fortuneRepo.drawAndSaveFortune('2026-12-03');
        expect(firstDraw.rank, isNotEmpty);
        expect(firstDraw.wealthStars, inInclusiveRange(1, 5));
        expect(secondDraw.rank, equals(firstDraw.rank));
        expect(secondDraw.luckyCharacter, equals(firstDraw.luckyCharacter));
        expect(secondDraw.wealthAdvice, equals(firstDraw.wealthAdvice));
        expect(secondDraw.drawnAt, equals(firstDraw.drawnAt));

        // 3. v5 JSON 備份還原完整保留外幣帳目與每日運勢
        final exportedJson = await backupRepo.exportToJsonString();
        await backupRepo.resetAllData();
        expect(await foreignRepo.getForeignWalletBalance('JPY'), equals(0));
        expect(await fortuneRepo.getFortuneByDate('2026-12-03'), isNull);

        final preview = backupRepo.validateAndParseJson(exportedJson);
        expect(preview.foreignTransactions.length, equals(2));
        expect(preview.dailyFortunes.length, equals(1));

        await backupRepo.restoreFromPreview(preview);
        expect(await foreignRepo.getForeignWalletBalance('JPY'), equals(7500));
        final restoredFortune = await fortuneRepo.getFortuneByDate(
          '2026-12-03',
        );
        expect(
          restoredFortune?.luckyCharacter,
          equals(firstDraw.luckyCharacter),
        );
      },
    );

    test(
      'fetches daily TWD exchange rates from Open ER-API and falls back cleanly',
      () async {
        // 1. 測試主站 Open ER-API 正常解析
        final primaryClient = MockClient((request) async {
          expect(request.url.host, equals('open.er-api.com'));
          return http.Response(
            '{"result":"success","rates":{"TWD":1,"JPY":4.72,"USD":0.0308,"KRW":43.2,"EUR":0.0289,"HKD":0.24}}',
            200,
          );
        });
        final primaryService = ExchangeRateService(client: primaryClient);
        final primaryResult = await primaryService.fetchDailyRatesToTwd();
        expect(primaryResult.sourceName, equals('Open ER-API'));
        expect(primaryResult.ratesToTwd['JPY'], equals(0.2119));
        expect(primaryResult.ratesToTwd['USD'], equals(32.47));
        expect(primaryResult.ratesToTwd['HKD'], equals(4.17));

        // 2. 測試主站異常時自動切換備援 Currency API
        final fallbackClient = MockClient((request) async {
          if (request.url.host == 'open.er-api.com') {
            return http.Response('Internal Server Error', 500);
          }
          expect(request.url.host, equals('cdn.jsdelivr.net'));
          return http.Response(
            '{"date":"2026-12-06","twd":{"jpy":4.8,"usd":0.031,"krw":42.5,"eur":0.029,"hkd":0.242}}',
            200,
          );
        });
        final fallbackService = ExchangeRateService(client: fallbackClient);
        final fallbackResult = await fallbackService.fetchDailyRatesToTwd();
        expect(fallbackResult.sourceName, equals('Currency API'));
        expect(fallbackResult.updatedDate, equals('2026-12-06'));
        expect(fallbackResult.ratesToTwd['JPY'], equals(0.2083));
        expect(fallbackResult.ratesToTwd['USD'], equals(32.26));
      },
    );

    test(
      'creates, updates, computes days remaining, and backs up countdown events',
      () async {
        final extraRepo = ExtraFeaturesRepository(appDb);
        final id = await extraRepo.insertCountdown(
          const CountdownEventModel(
            title: '日本行',
            targetDate: '2026-12-20',
            colorHex: '#F59E0B',
            iconKey: 'flight',
            createdAt: '2026-12-06T20:00:00',
          ),
        );
        expect(id, greaterThan(0));

        final list = await extraRepo.getAllCountdowns();
        expect(list.length, equals(1));
        expect(list.single.title, equals('日本行'));
        expect(
          list.single.daysRemainingFrom(DateTime(2026, 12, 6)),
          equals(14),
        );
        expect(
          list.single.statusLabel(DateTime(2026, 12, 6)),
          equals('還有 14 天'),
        );
        expect(
          list.single.statusLabel(DateTime(2026, 12, 20)),
          equals('就是今天！'),
        );
        expect(
          list.single.statusLabel(DateTime(2026, 12, 22)),
          equals('已過 2 天'),
        );

        await extraRepo.updateCountdown(
          list.single.copyWith(title: '東京自由行', iconKey: 'star'),
        );
        final updated = await extraRepo.getAllCountdowns();
        expect(updated.single.title, equals('東京自由行'));

        final jsonStr = await backupRepo.exportToJsonString();
        await backupRepo.resetAllData();
        expect(await extraRepo.getAllCountdowns(), isEmpty);

        final preview = backupRepo.validateAndParseJson(jsonStr);
        expect(preview.countdowns.length, equals(1));
        await backupRepo.restoreFromPreview(preview);

        final restored = await extraRepo.getAllCountdowns();
        expect(restored.single.title, equals('東京自由行'));
        expect(restored.single.iconKey, equals('star'));
      },
    );

    test(
      'computes consecutive streak days and unlocks achievement badges accurately',
      () async {
        final extraRepo = ExtraFeaturesRepository(appDb);
        final categories = await categoryRepo.getAllCategories();
        final foodCat = categories.firstWhere(
          (c) => c.type == TransactionType.expense,
        );

        // 連續 3 天記帳（12/05, 12/06, 12/07）
        for (final date in ['2026-12-05', '2026-12-06', '2026-12-07']) {
          await txRepo.insertTransaction(
            TransactionModel(
              amount: 100,
              type: TransactionType.expense,
              categoryId: foodCat.id!,
              itemNote: '午餐',
              date: date,
              createdAt: '${date}T12:00:00',
            ),
          );
        }

        // 3 天喝水達標（>= 4 杯）
        for (final date in ['2026-12-05', '2026-12-06', '2026-12-07']) {
          await waterRepo.adjustCups(date, 4);
        }

        // 達成 1 個夢想撲滿
        final goalId = await extraRepo.insertSavingsGoal(
          const SavingsGoalModel(
            title: '買耳機',
            targetAmount: 1000,
            createdAt: '2026-12-07T08:00:00',
          ),
        );
        await extraRepo.adjustSavingsGoalAmount(goalId, 1000);

        final stats = await extraRepo.getAchievementStats(
          waterGoal: 4,
          nowOverride: DateTime(2026, 12, 7),
        );
        expect(stats.currentStreak, equals(3));
        expect(stats.longestStreak, equals(3));
        expect(stats.totalRecordedDays, equals(3));
        expect(stats.totalTransactions, equals(3));
        expect(stats.waterGoalDays, equals(3));
        expect(stats.completedPiggyBanks, equals(1));
        expect(stats.unlockedCount, equals(4));
      },
    );

    test(
      'checks GitHub Releases API for newer versions and extracts APK asset URL',
      () async {
        expect(AppUpdateService.isNewerVersion('v2.7.0', '2.6.0'), isTrue);
        expect(AppUpdateService.isNewerVersion('2.6.1', '2.6.0'), isTrue);
        expect(AppUpdateService.isNewerVersion('v2.6.0', '2.6.0'), isFalse);
        expect(AppUpdateService.isNewerVersion('2.5.9', '2.6.0'), isFalse);

        final client = MockClient((request) async {
          expect(request.url.host, equals('api.github.com'));
          return http.Response(
            '{"tag_name":"v2.7.0","body":"修正與優化","html_url":"https://github.com/smartkuo2006/budget_calendar/releases/tag/v2.7.0","assets":[{"name":"budget_v2.7.apk","size":60000000,"browser_download_url":"https://github.com/smartkuo2006/budget_calendar/releases/download/v2.7.0/budget_v2.7.apk"}]}',
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        });

        final service = AppUpdateService(client: client);
        final update = await service.checkForUpdate(installedVersion: '2.6.0');
        expect(update, isNotNull);
        expect(update!.version, equals('2.7.0'));
        expect(update.apkDownloadUrl, endsWith('budget_v2.7.apk'));
        expect(update.apkSizeBytes, equals(60000000));

        final noUpdate = await service.checkForUpdate(
          installedVersion: '2.7.0',
        );
        expect(noUpdate, isNull);
      },
    );

    test('enforces GitHub HTTPS update domain allowlist', () {
      expect(
        AppUpdateService.isTrustedUpdateUrl(
          'https://github.com/smartkuo2006/budget_calendar/releases/download/v2.7.0/app.apk',
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isTrustedUpdateUrl(
          'https://objects.githubusercontent.com/github-production-release-asset/app.apk',
        ),
        isTrue,
      );
      expect(
        AppUpdateService.isTrustedUpdateUrl(
          'http://github.com/smartkuo2006/budget_calendar/releases/download/v2.7.0/app.apk',
        ),
        isFalse,
      );
      expect(
        AppUpdateService.isTrustedUpdateUrl(
          'https://github.com.evil.example/app.apk',
        ),
        isFalse,
      );
    });

    test('round-trips user preferences inside JSON backup', () async {
      SharedPreferences.setMockInitialValues({
        'invoice_carrier_barcode': '/MYCODE9',
        'monthly_personal_budget': 5500,
        'water_daily_goal_v2': 6,
        'selected_character_theme': '琴平凪',
      });

      final exported = await backupRepo.exportToJsonString();
      final preview = backupRepo.validateAndParseJson(exported);
      expect(
        preview.preferences['invoice_carrier_barcode'],
        equals('/MYCODE9'),
      );
      expect(preview.preferences['monthly_personal_budget'], equals(5500));

      // 清空偏好後透過備份還原
      SharedPreferences.setMockInitialValues({});
      await backupRepo.restoreFromPreview(preview);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('invoice_carrier_barcode'), equals('/MYCODE9'));
      expect(prefs.getInt('monthly_personal_budget'), equals(5500));
      expect(prefs.getInt('water_daily_goal_v2'), equals(6));
      expect(prefs.getString('selected_character_theme'), equals('琴平凪'));
    });
  });
}
