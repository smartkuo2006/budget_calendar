import 'dart:convert';
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/category_icons.dart';

/// 收支類型：花費 (`expense`) 或 加錢收入 (`income`)
enum TransactionType {
  expense('expense', '花費'),
  income('income', '加錢');

  const TransactionType(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static TransactionType fromDb(String value) {
    return TransactionType.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => TransactionType.expense,
    );
  }
}

/// 帳目歸屬範圍：個人消費 (`personal`) 或 公費開銷 (`public`)
enum ExpenseScope {
  personal('personal', '個人'),
  public('public', '公費');

  const ExpenseScope(this.dbValue, this.label);
  final String dbValue;
  final String label;

  static ExpenseScope fromDb(String value) {
    return ExpenseScope.values.firstWhere(
      (e) => e.dbValue == value,
      orElse: () => ExpenseScope.personal,
    );
  }
}

/// 分類與對應常用詞資料模型（對應 `categories` 資料表）
class CategoryModel {
  const CategoryModel({
    this.id,
    required this.name,
    required this.type,
    required this.iconCode,
    required this.colorHex,
    this.quickNotes = const [],
    this.sortOrder = 0,
  });

  final int? id;
  final String name;
  final TransactionType type;
  final int iconCode;
  final String colorHex;
  final List<String> quickNotes;
  final int sortOrder;

  Color get color => AppColors.fromHex(colorHex);
  IconData get iconData => CategoryIcons.fromCode(iconCode);

  CategoryModel copyWith({
    int? id,
    String? name,
    TransactionType? type,
    int? iconCode,
    String? colorHex,
    List<String>? quickNotes,
    int? sortOrder,
  }) {
    return CategoryModel(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      iconCode: iconCode ?? this.iconCode,
      colorHex: colorHex ?? this.colorHex,
      quickNotes: quickNotes ?? this.quickNotes,
      sortOrder: sortOrder ?? this.sortOrder,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'name': name,
      'type': type.dbValue,
      'icon_code': iconCode,
      'color_hex': colorHex,
      'quick_notes': jsonEncode(quickNotes),
      'sort_order': sortOrder,
    };
  }

  factory CategoryModel.fromMap(Map<String, Object?> map) {
    List<String> parsedNotes = const [];
    final rawNotes = map['quick_notes'];
    if (rawNotes is String && rawNotes.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawNotes);
        if (decoded is List) {
          parsedNotes = decoded
              .map((e) => e.toString())
              .toList(growable: false);
        }
      } catch (_) {
        parsedNotes = const [];
      }
    } else if (rawNotes is List) {
      parsedNotes = rawNotes.map((e) => e.toString()).toList(growable: false);
    }

    return CategoryModel(
      id: map['id'] as int?,
      name: map['name'] as String? ?? '未命名',
      type: TransactionType.fromDb(map['type'] as String? ?? 'expense'),
      iconCode: map['icon_code'] as int? ?? CategoryIcons.more,
      colorHex: map['color_hex'] as String? ?? '#4A90E2',
      quickNotes: parsedNotes,
      sortOrder: map['sort_order'] as int? ?? 0,
    );
  }
}
