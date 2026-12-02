import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/character_birthdays.dart';
import '../core/database/app_database.dart';
import '../core/utils/formatters.dart';
import '../models/category_model.dart';
import '../models/event_model.dart';
import '../models/transaction_model.dart';
import '../repositories/backup_repository.dart';
import '../repositories/category_repository.dart';
import '../repositories/event_repository.dart';
import '../repositories/transaction_repository.dart';
import '../repositories/water_repository.dart';

/// 核心資料庫實例 Provider（測試時可透過 `overrideWithValue` 注入記憶體資料庫）
final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final categoryRepositoryProvider = Provider<CategoryRepository>((ref) {
  return CategoryRepository(ref.watch(appDatabaseProvider));
});

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepository(ref.watch(appDatabaseProvider));
});

final transactionRepositoryProvider = Provider<TransactionRepository>((ref) {
  return TransactionRepository(ref.watch(appDatabaseProvider));
});

final backupRepositoryProvider = Provider<BackupRepository>((ref) {
  return BackupRepository(ref.watch(appDatabaseProvider));
});

final waterRepositoryProvider = Provider<WaterRepository>((ref) {
  return WaterRepository(ref.watch(appDatabaseProvider));
});

/// 資料變動版本計數器：每當新增/修改/刪除帳目、備忘或分類時遞增，觸發相關畫面自動刷新
class DataRevisionNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void notifyChanged() => state++;
}

final dataRevisionProvider = NotifierProvider<DataRevisionNotifier, int>(
  DataRevisionNotifier.new,
);

/// 目前選取的底部頁籤索引（0: 月曆首頁, 1: 統計報表, 2: 設定）
class SelectedTabNotifier extends Notifier<int> {
  @override
  int build() => 0;

  void selectTab(int index) => state = index;
}

final selectedTabProvider = NotifierProvider<SelectedTabNotifier, int>(
  SelectedTabNotifier.new,
);

/// 月曆目前聚焦月份（預設為今天所在月份第一天）
class FocusedMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  void setMonth(DateTime date) {
    state = DateTime(date.year, date.month, 1);
  }
}

final focusedMonthProvider = NotifierProvider<FocusedMonthNotifier, DateTime>(
  FocusedMonthNotifier.new,
);

/// 月曆目前點選的日期（預設為今天）
class SelectedDateNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day);
  }

  void selectDate(DateTime date) {
    state = DateTime(date.year, date.month, date.day);
  }
}

final selectedDateProvider = NotifierProvider<SelectedDateNotifier, DateTime>(
  SelectedDateNotifier.new,
);

/// 一鍵入帳生活費預設金額（預設為上學固定的 6,000 元，可於設定頁自訂並儲存至本機）
class QuickTopUpAmountNotifier extends AsyncNotifier<int> {
  static const String _prefsKey = 'quick_top_up_amount';
  static const int defaultAmount = 6000;

  @override
  Future<int> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_prefsKey) ?? defaultAmount;
  }

  Future<void> updateAmount(int newAmount) async {
    if (newAmount <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, newAmount);
    state = AsyncData(newAmount);
  }
}

final quickTopUpAmountProvider =
    AsyncNotifierProvider<QuickTopUpAmountNotifier, int>(
      QuickTopUpAmountNotifier.new,
    );

/// 所有分類與常用詞清單
final allCategoriesProvider = FutureProvider<List<CategoryModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(categoryRepositoryProvider).getAllCategories();
});

/// 目前個人錢包剩餘總額（個人累計加錢 － 個人累計花費；公費不扣個人錢包）
final personalWalletBalanceProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(transactionRepositoryProvider).getPersonalWalletBalance();
});

/// 目前公費帳戶剩餘總額（公費累計加錢 － 公費累計花費）
final publicWalletBalanceProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(transactionRepositoryProvider).getPublicWalletBalance();
});

/// 聚焦月份的收支與公費總覽
final focusedMonthTotalsProvider = FutureProvider<MonthTotals>((ref) async {
  ref.watch(dataRevisionProvider);
  final month = ref.watch(focusedMonthProvider);
  return ref
      .watch(transactionRepositoryProvider)
      .getMonthTotals(Formatters.toMonthKey(month));
});

/// 聚焦月份每日的收支數字與備忘/公費色點摘要（供月曆每格直接顯示）
final monthDailySummariesProvider =
    FutureProvider<Map<String, DailyCalendarSummary>>((ref) async {
      ref.watch(dataRevisionProvider);
      final month = ref.watch(focusedMonthProvider);
      return ref
          .watch(transactionRepositoryProvider)
          .getDailySummariesForMonth(Formatters.toMonthKey(month));
    });

/// 所選日期當天的備忘清單
final selectedDateEventsProvider = FutureProvider<List<EventModel>>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  final date = ref.watch(selectedDateProvider);
  return ref
      .watch(eventRepositoryProvider)
      .getEventsByDate(Formatters.toDateKey(date));
});

/// 所選日期當天的記帳明細清單（含分類圖示與綁定備忘）
final selectedDateTransactionsProvider =
    FutureProvider<List<TransactionWithDetails>>((ref) async {
      ref.watch(dataRevisionProvider);
      final date = ref.watch(selectedDateProvider);
      return ref
          .watch(transactionRepositoryProvider)
          .getTransactionsByDate(Formatters.toDateKey(date));
    });

/// 所選日期當天的喝水杯數
final selectedDateWaterCupsProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  final date = ref.watch(selectedDateProvider);
  return ref
      .watch(waterRepositoryProvider)
      .getCupsByDate(Formatters.toDateKey(date));
});

/// 每日喝水建議目標杯數（預設 8 杯，可於設定調整）
class WaterDailyGoalNotifier extends AsyncNotifier<int> {
  static const String _prefsKey = 'water_daily_goal';
  static const int defaultGoal = 8;

  @override
  Future<int> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_prefsKey) ?? defaultGoal;
  }

  Future<void> updateGoal(int newGoal) async {
    if (newGoal <= 0) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, newGoal);
    state = AsyncData(newGoal);
  }
}

final waterDailyGoalProvider =
    AsyncNotifierProvider<WaterDailyGoalNotifier, int>(
      WaterDailyGoalNotifier.new,
    );

/// 所選日期當天過生日的角色清單
final selectedDateBirthdaysProvider = Provider<List<CharacterBirthday>>((ref) {
  final date = ref.watch(selectedDateProvider);
  return CharacterBirthdays.forDate(date);
});

/// 統計報表目前檢視的帳本範圍（預設：個人消費）
class ReportScopeNotifier extends Notifier<ExpenseScope> {
  @override
  ExpenseScope build() => ExpenseScope.personal;

  void setScope(ExpenseScope scope) => state = scope;
}

final reportScopeProvider = NotifierProvider<ReportScopeNotifier, ExpenseScope>(
  ReportScopeNotifier.new,
);

/// 統計報表是否檢視「全部期間」（false = 依 `reportMonthProvider` 單月篩選）
class ReportAllTimeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setAllTime(bool value) => state = value;
}

final reportAllTimeProvider = NotifierProvider<ReportAllTimeNotifier, bool>(
  ReportAllTimeNotifier.new,
);

/// 統計報表目前選擇的月份
class ReportMonthNotifier extends Notifier<DateTime> {
  @override
  DateTime build() {
    final now = DateTime.now();
    return DateTime(now.year, now.month, 1);
  }

  void setMonth(DateTime date) => state = DateTime(date.year, date.month, 1);
}

final reportMonthProvider = NotifierProvider<ReportMonthNotifier, DateTime>(
  ReportMonthNotifier.new,
);

/// 統計報表帳目明細查詢結果
final reportTransactionsProvider = FutureProvider<List<TransactionWithDetails>>(
  (ref) async {
    ref.watch(dataRevisionProvider);
    final scope = ref.watch(reportScopeProvider);
    final isAllTime = ref.watch(reportAllTimeProvider);
    final month = ref.watch(reportMonthProvider);

    return ref
        .watch(transactionRepositoryProvider)
        .getTransactionsForReport(
          yearMonth: isAllTime ? null : Formatters.toMonthKey(month),
          scope: scope,
        );
  },
);

/// 統計報表單月喝水紀錄對照表
final reportMonthWaterMapProvider = FutureProvider<Map<String, int>>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  final month = ref.watch(reportMonthProvider);
  return ref
      .watch(waterRepositoryProvider)
      .getMonthWaterMap(Formatters.toMonthKey(month));
});
