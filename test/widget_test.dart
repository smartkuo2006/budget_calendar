import 'package:budget_calendar/app.dart';
import 'package:budget_calendar/core/database/app_database.dart';
import 'package:budget_calendar/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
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
        overrides: [appDatabaseProvider.overrideWithValue(testDb)],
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
      await tester.drag(find.byType(ListView).first, const Offset(0, -320));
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

      await tester.tap(find.text('設定'));
      await tester.pumpAndSettle();
      expect(find.text('《Our Notes》推角應援主題色'), findsOneWidget);
      expect(find.text('每週固定課表設定'), findsOneWidget);
      await tester.drag(find.byType(ListView).last, const Offset(0, -350));
      await tester.pumpAndSettle();
      expect(find.text('JSON 本地備份與還原（純離線）'), findsOneWidget);
    },
  );
}
