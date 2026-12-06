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

/// 單一成就徽章定義（全常數 Material Icons，支援 Release APK Tree-Shaking）
class AchievementBadge {
  const AchievementBadge({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.unlocked,
    required this.progressText,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final bool unlocked;
  final String progressText;
}

/// 記帳連續天數（Streak）與成就統計資料
class UserAchievementStats {
  const UserAchievementStats({
    required this.currentStreak,
    required this.longestStreak,
    required this.totalRecordedDays,
    required this.totalTransactions,
    required this.waterGoalDays,
    required this.daikichiCount,
    required this.completedPiggyBanks,
  });

  final int currentStreak;
  final int longestStreak;
  final int totalRecordedDays;
  final int totalTransactions;
  final int waterGoalDays;
  final int daikichiCount;
  final int completedPiggyBanks;

  List<AchievementBadge> get badges => [
    AchievementBadge(
      id: 'first_tx',
      title: '記帳新手上路',
      description: '完成第 1 筆記帳紀錄',
      icon: Icons.edit_note_rounded,
      color: const Color(0xFF4A90E2),
      unlocked: totalTransactions >= 1,
      progressText: '${totalTransactions.clamp(0, 1)} / 1 筆',
    ),
    AchievementBadge(
      id: 'streak_3',
      title: '連記 3 天達人',
      description: '連續 3 天以上都有記帳',
      icon: Icons.local_fire_department_rounded,
      color: const Color(0xFFF97316),
      unlocked: longestStreak >= 3,
      progressText: '${longestStreak.clamp(0, 3)} / 3 天',
    ),
    AchievementBadge(
      id: 'streak_7',
      title: '一週不間斷',
      description: '連續 7 天以上持續記帳',
      icon: Icons.workspace_premium_rounded,
      color: const Color(0xFF8B5CF6),
      unlocked: longestStreak >= 7,
      progressText: '${longestStreak.clamp(0, 7)} / 7 天',
    ),
    AchievementBadge(
      id: 'streak_30',
      title: '記帳鐵人傳說',
      description: '連續 30 天記帳不斷更',
      icon: Icons.military_tech_rounded,
      color: const Color(0xFFEF4444),
      unlocked: longestStreak >= 30,
      progressText: '${longestStreak.clamp(0, 30)} / 30 天',
    ),
    AchievementBadge(
      id: 'water_3',
      title: '補水小天才',
      description: '累計 3 天達成每日喝水目標',
      icon: Icons.water_drop_rounded,
      color: const Color(0xFF0EA5E9),
      unlocked: waterGoalDays >= 3,
      progressText: '${waterGoalDays.clamp(0, 3)} / 3 天',
    ),
    AchievementBadge(
      id: 'water_14',
      title: '水嫩養生王',
      description: '累計 14 天達成每日喝水目標',
      icon: Icons.spa_rounded,
      color: const Color(0xFF10B981),
      unlocked: waterGoalDays >= 14,
      progressText: '${waterGoalDays.clamp(0, 14)} / 14 天',
    ),
    AchievementBadge(
      id: 'daikichi_1',
      title: '神社大吉歐皇',
      description: '在每日御神籤抽到「大吉」',
      icon: Icons.temple_buddhist_rounded,
      color: const Color(0xFFF59E0B),
      unlocked: daikichiCount >= 1,
      progressText: '${daikichiCount.clamp(0, 1)} / 1 次',
    ),
    AchievementBadge(
      id: 'piggy_1',
      title: '夢想撲滿圓夢',
      description: '達成 1 個存錢撲滿目標金額',
      icon: Icons.savings_rounded,
      color: const Color(0xFFEC407A),
      unlocked: completedPiggyBanks >= 1,
      progressText: '${completedPiggyBanks.clamp(0, 1)} / 1 個',
    ),
  ];

  int get unlockedCount => badges.where((b) => b.unlocked).length;
}
