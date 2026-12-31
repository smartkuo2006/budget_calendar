import 'package:budget_calendar/app.dart';
import 'package:budget_calendar/core/database/app_database.dart';
import 'package:budget_calendar/core/services/app_update_service.dart';
import 'package:budget_calendar/core/services/exchange_rate_service.dart';
import 'package:budget_calendar/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();

  setUpAll(() async {
    await initializeDateFormatting('zh_TW');
  });

  testWidgets(
    'renders Phase 2 calendar home, water tracker, and character birthdays',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customDbPath: inMemoryDatabasePath,
      );
      addTearDown(() => tester.runAsync(testDb.close));

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          appUpdateServiceProvider.overrideWithValue(
            AppUpdateService(
              client: MockClient((_) async => http.Response('{}', 404)),
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      // 切到 12/10（琴平凪生日）測試壽星卡片與喝水計數
      container
          .read(focusedMonthProvider.notifier)
          .setMonth(DateTime(2026, 12, 1));
      container
          .read(selectedDateProvider.notifier)
          .selectDate(DateTime(2026, 12, 10));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BudgetCalendarApp(),
        ),
      );

      await tester.runAsync(() async {
        await testDb.database;
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pumpAndSettle();

      expect(find.text('個人錢包剩餘'), findsOneWidget);
      expect(find.text('公費目前剩餘'), findsOneWidget);
      expect(find.text('個人加錢'), findsOneWidget);
      expect(find.text('公費加錢'), findsOneWidget);

      // 測試點擊個人錢包旁「👁️ 小眼睛」防偷看隱藏功能（個人變 ••••，公費維持顯示）
      await tester.tap(find.byIcon(Icons.visibility_outlined));
      await tester.pumpAndSettle();
      expect(find.text('\$ ••••'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.visibility_off_rounded));
      await tester.pumpAndSettle();
      expect(find.text('\$ ••••'), findsNothing);

      // 向下捲動檢視壽星卡片與喝水紀錄卡片（觸發底部卡片非同步查詢後透過 runAsync 等待真實 Isolate 回傳）
      await tester.drag(find.byType(ListView).first, const Offset(0, -640));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('琴平凪 生日快樂'), findsOneWidget);
      expect(find.text('當日喝水紀錄'), findsOneWidget);
      expect(find.text('已喝 0 / 4 杯'), findsOneWidget);

      // 切換底部頁籤驗證「統計報表」與「設定與備份」
      await tester.tap(find.text('統計報表'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      expect(find.text('個人帳本統計'), findsOneWidget);
      expect(find.text('公費帳本統計'), findsOneWidget);
      expect(find.byIcon(Icons.table_view_rounded), findsOneWidget);

      await tester.tap(find.text('設定'));
      await tester.pumpAndSettle();
      expect(find.text('《Our Notes》推角應援主題色'), findsOneWidget);
      expect(find.text('每週固定課表設定'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();
      expect(find.text('JSON 本地備份與還原（純離線）'), findsOneWidget);
      expect(find.text('版本與自動更新'), findsOneWidget);
    },
  );

  testWidgets(
    'switches between TWD and independent Foreign Currency mode and draws today fortune',
    (tester) async {
      SharedPreferences.setMockInitialValues({
        'invoice_carrier_barcode': '/TEST123',
      });
      final testDb = AppDatabase(
        databaseFactory: databaseFactoryFfi,
        customDbPath: inMemoryDatabasePath,
      );
      addTearDown(() => tester.runAsync(testDb.close));

      final mockRateService = ExchangeRateService(
        client: MockClient((request) async {
          return http.Response(
            '{"result":"success","rates":{"TWD":1,"JPY":4.72,"USD":0.0308,"KRW":43.2,"EUR":0.0289,"HKD":0.24}}',
            200,
          );
        }),
      );

      final mockUpdateService = AppUpdateService(
        client: MockClient((_) async => http.Response('{}', 404)),
      );

      final container = ProviderContainer(
        overrides: [
          appDatabaseProvider.overrideWithValue(testDb),
          exchangeRateServiceProvider.overrideWithValue(mockRateService),
          appUpdateServiceProvider.overrideWithValue(mockUpdateService),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const BudgetCalendarApp(),
        ),
      );

      await tester.runAsync(() async {
        await testDb.database;
        await Future<void>.delayed(const Duration(milliseconds: 120));
      });
      await tester.pumpAndSettle();

      // 0. 點擊頂部載具條碼按鈕 -> 開啟完全獨立的全螢幕掃描專頁（不顯示首頁錢包餘額）
      await tester.tap(find.byIcon(Icons.qr_code_scanner_rounded));
      await tester.pumpAndSettle();
      expect(find.text('電子發票載具'), findsOneWidget);
      expect(find.text('/TEST123'), findsOneWidget);
      expect(find.text('請將條碼出示給店員掃描'), findsOneWidget);
      expect(find.text('個人錢包剩餘'), findsNothing);
      await tester.tap(find.byIcon(Icons.close_rounded));
      await tester.pumpAndSettle();

      // 1. 一鍵切換到外幣 (JPY) 模式並自動套用每日公開匯率 (0.2119)
      expect(find.text('個人錢包剩餘'), findsOneWidget);
      await tester.tap(find.text('外幣 (JPY)'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      expect(find.text('外幣錢包剩餘（日幣 (JPY)）'), findsOneWidget);
      expect(find.text('JPY 匯率 0.2119'), findsOneWidget);
      expect(find.text('外幣加錢 / 換匯'), findsOneWidget);

      // 一鍵切回台幣帳本
      await tester.tap(find.text('台幣帳本'));
      await tester.pumpAndSettle();
      expect(find.text('個人錢包剩餘'), findsOneWidget);

      // 2. 驗證每月預算、成就徽章牆與今天吃什麼入口
      expect(find.text('設定本月個人預算'), findsOneWidget);
      await tester.tap(find.text('今天吃什麼？抽籤'));
      await tester.pumpAndSettle();
      expect(find.text('今天吃什麼？隨機抽籤'), findsOneWidget);
      await tester.tap(find.text('幫我決定吃什麼！'));
      await tester.pump(const Duration(milliseconds: 1100));
      await tester.pumpAndSettle();
      expect(find.text('記這餐'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('成就徽章'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 120)),
      );
      await tester.pumpAndSettle();
      expect(find.text('記帳連續天數 ＆ 成就徽章牆'), findsOneWidget);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      // 3. 向下捲動查看每日御神籤並抽出今日運勢（捲足距離避開右下角懸浮按鈕）
      await tester.drag(find.byType(ListView).first, const Offset(0, -760));
      await tester.pump();
      for (var i = 0; i < 40; i++) {
        if (find.byType(CircularProgressIndicator).evaluate().isEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();

      expect(find.text('每日御神籤・今日運勢'), findsOneWidget);
      await tester.tap(find.text('抽今日運勢'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('搖動籤筒祈願中...'), findsOneWidget);
      await tester.pumpAndSettle();
      for (var i = 0; i < 20; i++) {
        if (find.text('收下今日神籤').evaluate().isNotEmpty) break;
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump();
      }
      // 等待 notifyChanged() 觸發的首頁其餘卡片非同步查詢結束，避免旋轉載入圖示卡住 pumpAndSettle
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 150)),
      );
      await tester.pumpAndSettle();

      expect(find.text('收下今日神籤'), findsOneWidget);
      await tester.tap(find.text('收下今日神籤'));
      await tester.pumpAndSettle();
      expect(find.text('今日運勢御神籤'), findsOneWidget);

      // 3. 驗證重要事件倒數日卡片可開啟管理面板
      expect(find.text('重要事件倒數日'), findsOneWidget);
      await tester.tap(find.text('重要事件倒數日'));
      await tester.pumpAndSettle();
      expect(find.text('新增倒數'), findsOneWidget);
    },
  );
}
