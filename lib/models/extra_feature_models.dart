import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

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
