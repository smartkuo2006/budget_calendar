import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/character_birthdays.dart';
import '../core/database/app_database.dart';
import '../core/services/app_update_service.dart';
import '../core/services/exchange_rate_service.dart';
import '../core/utils/formatters.dart';
import '../models/category_model.dart';
import '../models/event_model.dart';
import '../models/extra_feature_models.dart';
import '../models/foreign_and_fortune_models.dart';
import '../models/transaction_model.dart';
import '../repositories/backup_repository.dart';
import '../repositories/category_repository.dart';
import '../repositories/event_repository.dart';
import '../repositories/extra_features_repository.dart';
import '../repositories/foreign_and_fortune_repository.dart';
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

final extraFeaturesRepositoryProvider = Provider<ExtraFeaturesRepository>((
  ref,
) {
  return ExtraFeaturesRepository(ref.watch(appDatabaseProvider));
});

final foreignLedgerRepositoryProvider = Provider<ForeignLedgerRepository>((
  ref,
) {
  return ForeignLedgerRepository(ref.watch(appDatabaseProvider));
});

final fortuneRepositoryProvider = Provider<FortuneRepository>((ref) {
  return FortuneRepository(ref.watch(appDatabaseProvider));
});

final exchangeRateServiceProvider = Provider<ExchangeRateService>((ref) {
  return ExchangeRateService();
});

final appUpdateServiceProvider = Provider<AppUpdateService>((ref) {
  return AppUpdateService();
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

/// 每日喝水建議目標杯數（預設改為一天 4 杯，可於設定調整）
class WaterDailyGoalNotifier extends AsyncNotifier<int> {
  static const String _prefsKey = 'water_daily_goal_v2';
  static const int defaultGoal = 4;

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

/// 外觀主題模式（支援淺色模式 ／ 深色模式 ／ 跟隨系統）
class AppThemeModeNotifier extends AsyncNotifier<ThemeMode> {
  static const String _prefsKey = 'app_theme_mode';

  @override
  Future<ThemeMode> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    return switch (raw) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    final value = switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    };
    await prefs.setString(_prefsKey, value);
    state = AsyncData(mode);
  }

  Future<void> toggleLightDark(Brightness currentBrightness) async {
    final next = currentBrightness == Brightness.dark
        ? ThemeMode.light
        : ThemeMode.dark;
    await setThemeMode(next);
  }
}

final appThemeModeProvider =
    AsyncNotifierProvider<AppThemeModeNotifier, ThemeMode>(
      AppThemeModeNotifier.new,
    );

/// 查詢今天以前（如昨天）尚未打勾完成的待辦事項清單
final overdueEventsProvider = FutureProvider<List<EventModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  final todayKey = Formatters.toDateKey(DateTime.now());
  return ref
      .watch(eventRepositoryProvider)
      .getOverdueUncompletedEvents(todayKey);
});

/// 本次開啟是否暫時關閉「未完成待辦順延提示」
class DismissedOverdueBannerNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void dismiss() => state = true;
}

final dismissedOverdueBannerProvider =
    NotifierProvider<DismissedOverdueBannerNotifier, bool>(
      DismissedOverdueBannerNotifier.new,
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

/// 《Our Notes》推角應援主題色選擇（null = 預設清爽藍；否則儲存角色姓名）
class SelectedCharacterThemeNotifier extends AsyncNotifier<String?> {
  static const String _prefsKey = 'selected_character_theme';

  @override
  Future<String?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_prefsKey);
    if (name == null || name.isEmpty) return null;
    return name;
  }

  Future<void> selectCharacter(String? characterName) async {
    final prefs = await SharedPreferences.getInstance();
    if (characterName == null || characterName.isEmpty) {
      await prefs.remove(_prefsKey);
      state = const AsyncData(null);
    } else {
      await prefs.setString(_prefsKey, characterName);
      state = AsyncData(characterName);
    }
  }
}

final selectedCharacterThemeProvider =
    AsyncNotifierProvider<SelectedCharacterThemeNotifier, String?>(
      SelectedCharacterThemeNotifier.new,
    );

/// 根據目前選取的推角自動解析主題代表色
final themeSeedColorProvider = Provider<Color>((ref) {
  final charName = ref.watch(selectedCharacterThemeProvider).value;
  if (charName == null) return AppColors.primary;
  for (final c in CharacterBirthdays.all) {
    if (c.name == charName) return c.color;
  }
  return AppColors.primary;
});

/// 手機發票載具條碼儲存（如 `/ABC1234`）
class CarrierBarcodeNotifier extends AsyncNotifier<String> {
  static const String _prefsKey = 'invoice_carrier_barcode';

  @override
  Future<String> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_prefsKey) ?? '';
  }

  Future<void> setBarcode(String rawCode) async {
    final normalized = rawCode.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, normalized);
    state = AsyncData(normalized);
  }
}

final carrierBarcodeProvider =
    AsyncNotifierProvider<CarrierBarcodeNotifier, String>(
      CarrierBarcodeNotifier.new,
    );

/// 夢想存錢撲滿清單與鎖定總金額
final savingsGoalsProvider = FutureProvider<List<SavingsGoalModel>>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(extraFeaturesRepositoryProvider).getAllSavingsGoals();
});

final totalPiggyLockedProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref
      .watch(extraFeaturesRepositoryProvider)
      .getTotalLockedInPiggyBanks();
});

/// 幫朋友代墊／待收待還紀錄清單
final debtsProvider = FutureProvider<List<DebtRecordModel>>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(extraFeaturesRepositoryProvider).getAllDebts();
});

/// 每週固定課表（1 = 週一 ... 7 = 週日）
final weeklyCoursesProvider = FutureProvider<Map<int, String>>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(extraFeaturesRepositoryProvider).getWeeklyCoursesMap();
});

/// 重要事件倒數日清單（依目標日期排序：未來最近在前，已過期在後）
final countdownEventsProvider = FutureProvider<List<CountdownEventModel>>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  final raw = await ref
      .watch(extraFeaturesRepositoryProvider)
      .getAllCountdowns();
  final now = DateTime.now();
  final upcoming = raw.where((c) => c.daysRemainingFrom(now) >= 0).toList()
    ..sort((a, b) => a.targetDate.compareTo(b.targetDate));
  final past = raw.where((c) => c.daysRemainingFrom(now) < 0).toList()
    ..sort((a, b) => b.targetDate.compareTo(a.targetDate));
  return [...upcoming, ...past];
});

/// 最早開始使用 App 的活動日期（供零消費日星星徽章起算）
final earliestActivityDateProvider = FutureProvider<String?>((ref) async {
  ref.watch(dataRevisionProvider);
  return ref.watch(transactionRepositoryProvider).getEarliestActivityDate();
});

/// 👁️ 個人金額防偷看隱藏開關（開啟時將個人錢包、個人花費與撲滿金額隱藏為 `••••`，公費維持顯示方便對帳）
class HidePersonalAmountsNotifier extends AsyncNotifier<bool> {
  static const String _prefsKey = 'hide_personal_amounts';

  @override
  Future<bool> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsKey) ?? false;
  }

  Future<void> toggle() async {
    final current = state.value ?? false;
    final next = !current;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, next);
    state = AsyncData(next);
  }
}

final hidePersonalAmountsProvider =
    AsyncNotifierProvider<HidePersonalAmountsNotifier, bool>(
      HidePersonalAmountsNotifier.new,
    );

/// 一鍵切換「台幣模式」與「獨立外幣模式」
class IsForeignModeNotifier extends AsyncNotifier<bool> {
  static const String _prefsKey = 'is_foreign_mode';

  @override
  Future<bool> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_prefsKey) ?? false;
  }

  Future<void> setForeignMode(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, value);
    state = AsyncData(value);
  }

  Future<void> toggle() async {
    final current = state.value ?? false;
    await setForeignMode(!current);
  }
}

final isForeignModeProvider =
    AsyncNotifierProvider<IsForeignModeNotifier, bool>(
      IsForeignModeNotifier.new,
    );

/// 外幣幣別與匯率設定（支援每日公開 API 自動同步，無網路時自動使用快取並支援手動覆寫）
class ForeignCurrencyConfigNotifier
    extends AsyncNotifier<ForeignCurrencyConfig> {
  static const String _codeKey = 'foreign_currency_code';
  static const String _lastSyncDateKey = 'foreign_rates_last_sync_date';
  static const String _sourceKey = 'foreign_rates_source';
  static String _rateKey(String code) => 'foreign_rate_${code.toUpperCase()}';

  @override
  Future<ForeignCurrencyConfig> build() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_codeKey) ?? 'JPY';
    final customRate = prefs.getDouble(_rateKey(code));
    final lastSyncedDate = prefs.getString(_lastSyncDateKey);
    final rateSource = prefs.getString(_sourceKey);
    return ForeignCurrencyConfig.byCode(
      code,
      customRate: customRate,
      lastSyncedDate: lastSyncedDate,
      rateSource: rateSource,
    );
  }

  /// 取得指定幣別目前儲存的最新匯率（若尚未快取則回傳內建預設匯率）
  Future<double> getSavedRateForCode(String code) async {
    final normalized = code.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getDouble(_rateKey(normalized));
    return ForeignCurrencyConfig.byCode(
      normalized,
      customRate: saved,
    ).rateToTwd;
  }

  /// 向免費公開匯率 API（非 Google）抓取今日最新匯率並快取於本機
  /// 若 [force] 為 false 且今天已更新過，則直接略過網路請求回傳 null
  Future<DailyExchangeRateResult?> syncDailyRates({bool force = false}) async {
    final prefs = await SharedPreferences.getInstance();
    final todayKey = Formatters.toDateKey(DateTime.now());
    final lastSync = prefs.getString(_lastSyncDateKey);
    if (!force && lastSync == todayKey) {
      return null;
    }

    final result = await ref
        .read(exchangeRateServiceProvider)
        .fetchDailyRatesToTwd();

    for (final entry in result.ratesToTwd.entries) {
      await prefs.setDouble(_rateKey(entry.key), entry.value);
    }
    await prefs.setString(_lastSyncDateKey, todayKey);
    await prefs.setString(_sourceKey, result.sourceName);

    final activeCode = prefs.getString(_codeKey) ?? 'JPY';
    final activeRate = prefs.getDouble(_rateKey(activeCode));
    state = AsyncData(
      ForeignCurrencyConfig.byCode(
        activeCode,
        customRate: activeRate,
        lastSyncedDate: todayKey,
        rateSource: result.sourceName,
      ),
    );
    return result;
  }

  Future<void> setCurrencyAndRate(String code, double rate) async {
    final normalized = code.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_codeKey, normalized);
    if (rate > 0) {
      await prefs.setDouble(_rateKey(normalized), rate);
      await prefs.setString(_sourceKey, '手動設定');
    }
    final lastSyncedDate = prefs.getString(_lastSyncDateKey);
    final rateSource = prefs.getString(_sourceKey);
    state = AsyncData(
      ForeignCurrencyConfig.byCode(
        normalized,
        customRate: rate > 0 ? rate : null,
        lastSyncedDate: lastSyncedDate,
        rateSource: rateSource,
      ),
    );
  }

  Future<void> selectPreset(String code) async {
    final normalized = code.trim().toUpperCase();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_codeKey, normalized);
    final savedRate = prefs.getDouble(_rateKey(normalized));
    final lastSyncedDate = prefs.getString(_lastSyncDateKey);
    final rateSource = prefs.getString(_sourceKey);
    state = AsyncData(
      ForeignCurrencyConfig.byCode(
        normalized,
        customRate: savedRate,
        lastSyncedDate: lastSyncedDate,
        rateSource: rateSource,
      ),
    );
  }
}

final foreignCurrencyConfigProvider =
    AsyncNotifierProvider<ForeignCurrencyConfigNotifier, ForeignCurrencyConfig>(
      ForeignCurrencyConfigNotifier.new,
    );

/// 外幣模式：目前所選幣別的外幣錢包餘額
final foreignWalletBalanceProvider = FutureProvider<int>((ref) async {
  ref.watch(dataRevisionProvider);
  final config =
      ref.watch(foreignCurrencyConfigProvider).value ??
      ForeignCurrencyConfig.defaultJpy;
  return ref
      .watch(foreignLedgerRepositoryProvider)
      .getForeignWalletBalance(config.code);
});

/// 外幣模式：目前聚焦月份的外幣總花費與當時折算台幣總額
final foreignMonthExpenseProvider =
    FutureProvider<({int foreignTotal, int twdTotal})>((ref) async {
      ref.watch(dataRevisionProvider);
      final monthKey = Formatters.toMonthKey(ref.watch(focusedMonthProvider));
      final config =
          ref.watch(foreignCurrencyConfigProvider).value ??
          ForeignCurrencyConfig.defaultJpy;
      final repo = ref.watch(foreignLedgerRepositoryProvider);
      final foreignTotal = await repo.getMonthExpenseTotal(
        monthKey,
        config.code,
      );
      final twdTotal = await repo.getMonthTwdExpenseTotal(
        monthKey,
        config.code,
      );
      return (foreignTotal: foreignTotal, twdTotal: twdTotal);
    });

/// 外幣模式：月曆單日花費／入金摘要
final foreignMonthDailySummariesProvider =
    FutureProvider<Map<String, ForeignDailySummary>>((ref) async {
      ref.watch(dataRevisionProvider);
      final monthKey = Formatters.toMonthKey(ref.watch(focusedMonthProvider));
      final config =
          ref.watch(foreignCurrencyConfigProvider).value ??
          ForeignCurrencyConfig.defaultJpy;
      return ref
          .watch(foreignLedgerRepositoryProvider)
          .getDailySummariesForMonth(monthKey, config.code);
    });

/// 外幣模式：所選日期的外幣帳目明細
final selectedDateForeignTransactionsProvider =
    FutureProvider<List<ForeignTransactionModel>>((ref) async {
      ref.watch(dataRevisionProvider);
      final dateKey = Formatters.toDateKey(ref.watch(selectedDateProvider));
      final config =
          ref.watch(foreignCurrencyConfigProvider).value ??
          ForeignCurrencyConfig.defaultJpy;
      return ref
          .watch(foreignLedgerRepositoryProvider)
          .getTransactionsByDate(dateKey, currencyCode: config.code);
    });

/// 每日運勢御神籤：所選日期已抽出的運勢結果（未抽則為 null）
final selectedDateFortuneProvider = FutureProvider<DailyFortuneModel?>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  final dateKey = Formatters.toDateKey(ref.watch(selectedDateProvider));
  return ref.watch(fortuneRepositoryProvider).getFortuneByDate(dateKey);
});

/// 每月個人預算設定（0 代表尚未設定預算上限）
class MonthlyBudgetNotifier extends AsyncNotifier<int> {
  static const String _prefsKey = 'monthly_personal_budget';

  @override
  Future<int> build() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt(_prefsKey) ?? 0;
  }

  Future<void> setBudget(int amount) async {
    final normalized = amount < 0 ? 0 : amount;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_prefsKey, normalized);
    state = AsyncData(normalized);
  }
}

final monthlyBudgetProvider = AsyncNotifierProvider<MonthlyBudgetNotifier, int>(
  MonthlyBudgetNotifier.new,
);

/// 今天吃什麼？離線美食抽籤清單
class WhatToEatOptionsNotifier extends AsyncNotifier<List<String>> {
  static const String _prefsKey = 'what_to_eat_options';
  static const List<String> defaultOptions = [
    '便當',
    '拉麵',
    '滷味',
    '水餃／鍋貼',
    '學餐自助餐',
    '麥當勞／速食',
    '咖哩飯',
    '義大利麵',
    '超商微波',
    '乾麵＋湯',
    '丼飯',
    '小火鍋',
  ];

  @override
  Future<List<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getStringList(_prefsKey);
    if (saved == null || saved.isEmpty) return defaultOptions;
    return saved;
  }

  Future<void> addOption(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final current = List<String>.from(state.value ?? defaultOptions);
    if (!current.contains(trimmed)) {
      current.add(trimmed);
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList(_prefsKey, current);
      state = AsyncData(current);
    }
  }

  Future<void> removeOption(String name) async {
    final current = List<String>.from(state.value ?? defaultOptions);
    if (current.length <= 2) return;
    current.remove(name);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_prefsKey, current);
    state = AsyncData(current);
  }

  Future<void> resetDefaults() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    state = const AsyncData(defaultOptions);
  }
}

final whatToEatOptionsProvider =
    AsyncNotifierProvider<WhatToEatOptionsNotifier, List<String>>(
      WhatToEatOptionsNotifier.new,
    );

/// 記帳連續天數（Streak）與成就徽章統計 Provider
final achievementStatsProvider = FutureProvider<UserAchievementStats>((
  ref,
) async {
  ref.watch(dataRevisionProvider);
  final waterGoal = ref.watch(waterDailyGoalProvider).value ?? 4;
  return ref
      .watch(extraFeaturesRepositoryProvider)
      .getAchievementStats(waterGoal: waterGoal);
});

/// 自動更新偏好設定狀態
class AutoUpdateSettings {
  const AutoUpdateSettings({
    this.autoCheckEnabled = true,
    this.lastCheckedDate,
    this.skippedVersion,
  });

  final bool autoCheckEnabled;
  final String? lastCheckedDate;
  final String? skippedVersion;
}

class AutoUpdateSettingsNotifier extends AsyncNotifier<AutoUpdateSettings> {
  static const String _enabledKey = 'auto_update_enabled';
  static const String _lastCheckKey = 'auto_update_last_checked_date';
  static const String _skippedKey = 'auto_update_skipped_version';

  @override
  Future<AutoUpdateSettings> build() async {
    final prefs = await SharedPreferences.getInstance();
    return AutoUpdateSettings(
      autoCheckEnabled: prefs.getBool(_enabledKey) ?? true,
      lastCheckedDate: prefs.getString(_lastCheckKey),
      skippedVersion: prefs.getString(_skippedKey),
    );
  }

  Future<void> setAutoCheckEnabled(bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    final current = state.value ?? const AutoUpdateSettings();
    state = AsyncData(
      AutoUpdateSettings(
        autoCheckEnabled: enabled,
        lastCheckedDate: current.lastCheckedDate,
        skippedVersion: current.skippedVersion,
      ),
    );
  }

  Future<void> markCheckedToday() async {
    final today = Formatters.toDateKey(DateTime.now());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastCheckKey, today);
    final current = state.value ?? const AutoUpdateSettings();
    state = AsyncData(
      AutoUpdateSettings(
        autoCheckEnabled: current.autoCheckEnabled,
        lastCheckedDate: today,
        skippedVersion: current.skippedVersion,
      ),
    );
  }

  Future<void> skipVersion(String version) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_skippedKey, version);
    final current = state.value ?? const AutoUpdateSettings();
    state = AsyncData(
      AutoUpdateSettings(
        autoCheckEnabled: current.autoCheckEnabled,
        lastCheckedDate: current.lastCheckedDate,
        skippedVersion: version,
      ),
    );
  }
}

final autoUpdateSettingsProvider =
    AsyncNotifierProvider<AutoUpdateSettingsNotifier, AutoUpdateSettings>(
      AutoUpdateSettingsNotifier.new,
    );
