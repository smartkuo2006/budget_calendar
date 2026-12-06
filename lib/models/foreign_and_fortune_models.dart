import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import 'category_model.dart';

/// 外幣設定與匯率對照表（支援每日自動 API 同步與離線快取／手動覆寫）
class ForeignCurrencyConfig {
  const ForeignCurrencyConfig({
    required this.code,
    required this.symbol,
    required this.label,
    required this.rateToTwd,
    this.lastSyncedDate,
    this.rateSource,
  });

  final String code;
  final String symbol;
  final String label;
  final double rateToTwd;
  final String? lastSyncedDate;
  final String? rateSource;

  /// 將外幣整數金額四捨五入換算為約當台幣金額
  int toTwd(int foreignAmount) => (foreignAmount * rateToTwd).round();

  static const ForeignCurrencyConfig defaultJpy = ForeignCurrencyConfig(
    code: 'JPY',
    symbol: '¥',
    label: '日幣 (JPY)',
    rateToTwd: 0.215,
  );

  static const List<ForeignCurrencyConfig> presets = [
    defaultJpy,
    ForeignCurrencyConfig(
      code: 'USD',
      symbol: 'US\$',
      label: '美金 (USD)',
      rateToTwd: 32.5,
    ),
    ForeignCurrencyConfig(
      code: 'KRW',
      symbol: '₩',
      label: '韓元 (KRW)',
      rateToTwd: 0.024,
    ),
    ForeignCurrencyConfig(
      code: 'EUR',
      symbol: '€',
      label: '歐元 (EUR)',
      rateToTwd: 35.0,
    ),
    ForeignCurrencyConfig(
      code: 'HKD',
      symbol: 'HK\$',
      label: '港幣 (HKD)',
      rateToTwd: 4.18,
    ),
  ];

  /// 依幣別代碼取得設定，若有快取／自訂匯率則覆蓋預設值
  static ForeignCurrencyConfig byCode(
    String code, {
    double? customRate,
    String? lastSyncedDate,
    String? rateSource,
  }) {
    final normalized = code.trim().toUpperCase();
    final base = presets.firstWhere(
      (item) => item.code == normalized,
      orElse: () => defaultJpy,
    );
    return ForeignCurrencyConfig(
      code: base.code,
      symbol: base.symbol,
      label: base.label,
      rateToTwd: (customRate != null && customRate > 0)
          ? customRate
          : base.rateToTwd,
      lastSyncedDate: lastSyncedDate,
      rateSource: rateSource,
    );
  }
}

/// 獨立外幣帳本的單筆收支紀錄（與台幣帳戶完全隔離）
class ForeignTransactionModel {
  const ForeignTransactionModel({
    this.id,
    required this.amount,
    required this.type,
    required this.currencyCode,
    required this.exchangeRate,
    required this.twdEquivalent,
    this.itemNote = '',
    this.categoryTag = '購物',
    required this.date,
    required this.createdAt,
  });

  final int? id;
  final int amount;
  final TransactionType type;
  final String currencyCode;
  final double exchangeRate;
  final int twdEquivalent;
  final String itemNote;
  final String categoryTag;
  final String date;
  final String createdAt;

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'amount': amount,
      'type': type.dbValue,
      'currency_code': currencyCode,
      'exchange_rate': exchangeRate,
      'twd_equivalent': twdEquivalent,
      'item_note': itemNote,
      'category_tag': categoryTag,
      'date': date,
      'created_at': createdAt,
    };
  }

  factory ForeignTransactionModel.fromMap(Map<String, Object?> map) {
    return ForeignTransactionModel(
      id: (map['id'] as num?)?.toInt(),
      amount: (map['amount'] as num).toInt(),
      type: TransactionType.fromDb(map['type']?.toString() ?? 'expense'),
      currencyCode: map['currency_code']?.toString() ?? 'JPY',
      exchangeRate: (map['exchange_rate'] as num?)?.toDouble() ?? 0.215,
      twdEquivalent: (map['twd_equivalent'] as num?)?.toInt() ?? 0,
      itemNote: map['item_note']?.toString() ?? '',
      categoryTag: map['category_tag']?.toString() ?? '購物',
      date: map['date'].toString(),
      createdAt: map['created_at'].toString(),
    );
  }

  ForeignTransactionModel copyWith({
    int? id,
    int? amount,
    TransactionType? type,
    String? currencyCode,
    double? exchangeRate,
    int? twdEquivalent,
    String? itemNote,
    String? categoryTag,
    String? date,
    String? createdAt,
  }) {
    return ForeignTransactionModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      currencyCode: currencyCode ?? this.currencyCode,
      exchangeRate: exchangeRate ?? this.exchangeRate,
      twdEquivalent: twdEquivalent ?? this.twdEquivalent,
      itemNote: itemNote ?? this.itemNote,
      categoryTag: categoryTag ?? this.categoryTag,
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}

/// 月曆外幣模式單日加總摘要
class ForeignDailySummary {
  const ForeignDailySummary({
    required this.date,
    this.expense = 0,
    this.income = 0,
  });

  final String date;
  final int expense;
  final int income;
}

/// 每日日式御神籤（Omikuji）運勢紀錄
class DailyFortuneModel {
  const DailyFortuneModel({
    required this.date,
    required this.rank,
    required this.wealthStars,
    required this.wealthAdvice,
    required this.generalAdvice,
    required this.luckyCharacter,
    required this.luckyColorHex,
    required this.luckyItem,
    required this.drawnAt,
  });

  final String date;
  final String rank;
  final int wealthStars;
  final String wealthAdvice;
  final String generalAdvice;
  final String luckyCharacter;
  final String luckyColorHex;
  final String luckyItem;
  final String drawnAt;

  Color get luckyColor => AppColors.fromHex(luckyColorHex);

  Color get rankColor {
    switch (rank) {
      case '大吉':
        return const Color(0xFFEF4444);
      case '中吉':
        return const Color(0xFFF97316);
      case '小吉':
        return const Color(0xFFF59E0B);
      case '吉':
        return const Color(0xFF10B981);
      case '末吉':
        return const Color(0xFF6366F1);
      default:
        return const Color(0xFF64748B);
    }
  }

  Map<String, Object?> toMap() {
    return {
      'date': date,
      'rank': rank,
      'wealth_stars': wealthStars,
      'wealth_advice': wealthAdvice,
      'general_advice': generalAdvice,
      'lucky_character': luckyCharacter,
      'lucky_color_hex': luckyColorHex,
      'lucky_item': luckyItem,
      'drawn_at': drawnAt,
    };
  }

  factory DailyFortuneModel.fromMap(Map<String, Object?> map) {
    return DailyFortuneModel(
      date: map['date'].toString(),
      rank: map['rank'].toString(),
      wealthStars: (map['wealth_stars'] as num).toInt(),
      wealthAdvice: map['wealth_advice'].toString(),
      generalAdvice: map['general_advice'].toString(),
      luckyCharacter: map['lucky_character'].toString(),
      luckyColorHex: map['lucky_color_hex']?.toString() ?? '#EC407A',
      luckyItem: map['lucky_item'].toString(),
      drawnAt: map['drawn_at'].toString(),
    );
  }
}
