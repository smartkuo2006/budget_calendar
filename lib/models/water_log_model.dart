/// 每日喝水杯數紀錄資料模型（對應 `water_logs` 資料表）
class WaterLogModel {
  const WaterLogModel({
    required this.date,
    required this.cups,
    required this.updatedAt,
  });

  final String date; // YYYY-MM-DD (Primary Key)
  final int cups; // >= 0
  final String updatedAt; // ISO-8601

  Map<String, Object?> toMap() {
    return {'date': date, 'cups': cups, 'updated_at': updatedAt};
  }

  factory WaterLogModel.fromMap(Map<String, Object?> map) {
    return WaterLogModel(
      date: map['date'] as String,
      cups: (map['cups'] as num?)?.toInt() ?? 0,
      updatedAt:
          map['updated_at'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}
