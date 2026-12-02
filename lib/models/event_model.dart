import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// 當日待辦／備忘資料模型（對應 `events` 資料表，支援打勾完成消掉）
class EventModel {
  const EventModel({
    this.id,
    required this.date,
    required this.title,
    this.note,
    this.colorHex = '#F59E0B',
    this.isCompleted = false,
    required this.createdAt,
  });

  final int? id;
  final String date; // YYYY-MM-DD
  final String title;
  final String? note;
  final String colorHex;
  final bool isCompleted;
  final String createdAt; // ISO-8601

  Color get color => AppColors.fromHex(colorHex);

  EventModel copyWith({
    int? id,
    String? date,
    String? title,
    String? note,
    bool clearNote = false,
    String? colorHex,
    bool? isCompleted,
    String? createdAt,
  }) {
    return EventModel(
      id: id ?? this.id,
      date: date ?? this.date,
      title: title ?? this.title,
      note: clearNote ? null : (note ?? this.note),
      colorHex: colorHex ?? this.colorHex,
      isCompleted: isCompleted ?? this.isCompleted,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'date': date,
      'title': title,
      'note': note,
      'color_hex': colorHex,
      'is_completed': isCompleted ? 1 : 0,
      'created_at': createdAt,
    };
  }

  factory EventModel.fromMap(Map<String, Object?> map) {
    final rawCompleted = map['is_completed'];
    final completed = rawCompleted == 1 || rawCompleted == true;

    return EventModel(
      id: map['id'] as int?,
      date: map['date'] as String,
      title: map['title'] as String,
      note: map['note'] as String?,
      colorHex: map['color_hex'] as String? ?? '#F59E0B',
      isCompleted: completed,
      createdAt:
          map['created_at'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}
