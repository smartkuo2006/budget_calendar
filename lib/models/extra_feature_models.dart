import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/formatters.dart';

/// 夢想存錢撲滿資料模型（對應 `savings_goals` 資料表）
class SavingsGoalModel {
  const SavingsGoalModel({
    this.id,
    required this.title,
    required this.targetAmount,
    this.savedAmount = 0,
    this.colorHex = '#EC407A',
    required this.createdAt,
  });

  final int? id;
  final String title;
  final int targetAmount;
  final int savedAmount;
  final String colorHex;
  final String createdAt;

  Color get color => AppColors.fromHex(colorHex);

  double get progress =>
      targetAmount > 0 ? (savedAmount / targetAmount).clamp(0.0, 1.0) : 0.0;

  bool get isCompleted => savedAmount >= targetAmount;

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'target_amount': targetAmount,
      'saved_amount': savedAmount,
      'color_hex': colorHex,
      'created_at': createdAt,
    };
  }

  factory SavingsGoalModel.fromMap(Map<String, Object?> map) {
    return SavingsGoalModel(
      id: map['id'] as int?,
      title: map['title'] as String? ?? '',
      targetAmount: (map['target_amount'] as num?)?.toInt() ?? 1,
      savedAmount: (map['saved_amount'] as num?)?.toInt() ?? 0,
      colorHex: map['color_hex'] as String? ?? '#EC407A',
      createdAt:
          map['created_at'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

/// 代墊／欠款方向：`owedToMe`（別人欠我／我先代墊）或 `iOwe`（我欠別人）
enum DebtDirection {
  owedToMe('owed_to_me', '別人欠我'),
  iOwe('i_owe', '我欠別人');

  const DebtDirection(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static DebtDirection fromDb(String value) {
    return DebtDirection.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => DebtDirection.owedToMe,
    );
  }
}

/// 幫朋友代墊／誰欠我錢紀錄模型（對應 `debts` 資料表）
class DebtRecordModel {
  const DebtRecordModel({
    this.id,
    required this.personName,
    required this.itemNote,
    required this.amount,
    required this.direction,
    this.isSettled = false,
    required this.date,
    required this.createdAt,
  });

  final int? id;
  final String personName;
  final String itemNote;
  final int amount;
  final DebtDirection direction;
  final bool isSettled;
  final String date;
  final String createdAt;

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'person_name': personName,
      'item_note': itemNote,
      'amount': amount,
      'direction': direction.dbValue,
      'is_settled': isSettled ? 1 : 0,
      'date': date,
      'created_at': createdAt,
    };
  }

  factory DebtRecordModel.fromMap(Map<String, Object?> map) {
    final rawSettled = map['is_settled'];
    return DebtRecordModel(
      id: map['id'] as int?,
      personName: map['person_name'] as String? ?? '',
      itemNote: map['item_note'] as String? ?? '',
      amount: (map['amount'] as num?)?.toInt() ?? 0,
      direction: DebtDirection.fromDb(
        map['direction'] as String? ?? 'owed_to_me',
      ),
      isSettled: rawSettled == 1 || rawSettled == true,
      date: map['date'] as String? ?? '',
      createdAt:
          map['created_at'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

/// 重要事件倒數日資料模型（對應 `countdown_events` 資料表，例如：期末考、演唱會、日本行、搶票日）
class CountdownEventModel {
  const CountdownEventModel({
    this.id,
    required this.title,
    required this.targetDate,
    this.colorHex = '#4A90E2',
    this.iconKey = 'event',
    required this.createdAt,
  });

  final int? id;
  final String title;
  final String targetDate; // YYYY-MM-DD
  final String colorHex;
  final String iconKey;
  final String createdAt;

  Color get color => AppColors.fromHex(colorHex);

  /// 使用純常數 Material Icons，確保 Release APK Icon Tree-Shaking 正常生效
  IconData get icon => iconForKey(iconKey);

  static IconData iconForKey(String key) {
    switch (key) {
      case 'school':
        return Icons.school_rounded;
      case 'music':
        return Icons.music_note_rounded;
      case 'flight':
        return Icons.flight_takeoff_rounded;
      case 'ticket':
        return Icons.confirmation_number_rounded;
      case 'cake':
        return Icons.cake_rounded;
      case 'star':
        return Icons.star_rounded;
      case 'favorite':
        return Icons.favorite_rounded;
      default:
        return Icons.event_rounded;
    }
  }

  static const List<({String key, String label, IconData icon})> iconOptions = [
    (key: 'event', label: '重要日子', icon: Icons.event_rounded),
    (key: 'school', label: '考試課業', icon: Icons.school_rounded),
    (key: 'music', label: '演唱會', icon: Icons.music_note_rounded),
    (key: 'ticket', label: '搶票活動', icon: Icons.confirmation_number_rounded),
    (key: 'flight', label: '出國旅遊', icon: Icons.flight_takeoff_rounded),
    (key: 'cake', label: '紀念慶祝', icon: Icons.cake_rounded),
    (key: 'star', label: '目標挑戰', icon: Icons.star_rounded),
    (key: 'favorite', label: '推活應援', icon: Icons.favorite_rounded),
  ];

  static const List<String> colorPresets = [
    '#4A90E2',
    '#EC407A',
    '#8B5CF6',
    '#F59E0B',
    '#10B981',
    '#EF4444',
    '#06B6D4',
    '#F97316',
  ];

  /// 計算距離目標日期的天數（> 0 還有幾天、0 今天、< 0 已過幾天）
  int daysRemainingFrom(DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    final target = Formatters.parseDateKey(targetDate);
    final targetDay = DateTime(target.year, target.month, target.day);
    return targetDay.difference(today).inDays;
  }

  String statusLabel(DateTime now) {
    final days = daysRemainingFrom(now);
    if (days == 0) return '就是今天！';
    if (days > 0) return '還有 $days 天';
    return '已過 ${days.abs()} 天';
  }

  CountdownEventModel copyWith({
    int? id,
    String? title,
    String? targetDate,
    String? colorHex,
    String? iconKey,
    String? createdAt,
  }) {
    return CountdownEventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      targetDate: targetDate ?? this.targetDate,
      colorHex: colorHex ?? this.colorHex,
      iconKey: iconKey ?? this.iconKey,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'title': title,
      'target_date': targetDate,
      'color_hex': colorHex,
      'icon_key': iconKey,
      'created_at': createdAt,
    };
  }

  factory CountdownEventModel.fromMap(Map<String, Object?> map) {
    return CountdownEventModel(
      id: (map['id'] as num?)?.toInt(),
      title: map['title']?.toString() ?? '',
      targetDate: map['target_date']?.toString() ?? '',
      colorHex: map['color_hex']?.toString() ?? '#4A90E2',
      iconKey: map['icon_key']?.toString() ?? 'event',
      createdAt:
          map['created_at']?.toString() ?? DateTime.now().toIso8601String(),
    );
  }
}
