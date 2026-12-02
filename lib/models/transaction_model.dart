import 'category_model.dart';
import 'event_model.dart';

/// 記帳明細資料模型（對應 `transactions` 資料表，可選填綁定 `event_id`）
class TransactionModel {
  const TransactionModel({
    this.id,
    required this.amount,
    required this.type,
    this.scope = ExpenseScope.personal,
    required this.categoryId,
    this.eventId,
    this.itemNote = '',
    this.receiptPath,
    required this.date,
    required this.createdAt,
  });

  final int? id;
  final int amount; // 新台幣整數金額 (> 0)
  final TransactionType type;
  final ExpenseScope scope;
  final int categoryId;
  final int? eventId; // 可選填綁定當日備忘／活動
  final String itemNote; // 做什麼事的消費（例如：搭公車、搭捷運）
  final String? receiptPath; // 選填收據／發票本機圖片路徑或 Data URI
  final String date; // YYYY-MM-DD
  final String createdAt; // ISO-8601

  bool get hasReceipt => receiptPath != null && receiptPath!.trim().isNotEmpty;

  TransactionModel copyWith({
    int? id,
    int? amount,
    TransactionType? type,
    ExpenseScope? scope,
    int? categoryId,
    int? eventId,
    bool clearEventId = false,
    String? itemNote,
    String? receiptPath,
    bool clearReceiptPath = false,
    String? date,
    String? createdAt,
  }) {
    return TransactionModel(
      id: id ?? this.id,
      amount: amount ?? this.amount,
      type: type ?? this.type,
      scope: scope ?? this.scope,
      categoryId: categoryId ?? this.categoryId,
      eventId: clearEventId ? null : (eventId ?? this.eventId),
      itemNote: itemNote ?? this.itemNote,
      receiptPath: clearReceiptPath ? null : (receiptPath ?? this.receiptPath),
      date: date ?? this.date,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap() {
    return {
      if (id != null) 'id': id,
      'amount': amount,
      'type': type.dbValue,
      'scope': scope.dbValue,
      'category_id': categoryId,
      'event_id': eventId,
      'item_note': itemNote,
      'receipt_path': receiptPath,
      'date': date,
      'created_at': createdAt,
    };
  }

  factory TransactionModel.fromMap(Map<String, Object?> map) {
    final rawAmount = map['amount'];
    final parsedAmount = rawAmount is int
        ? rawAmount
        : (rawAmount is num
              ? rawAmount.round()
              : int.parse(rawAmount.toString()));

    return TransactionModel(
      id: map['id'] as int?,
      amount: parsedAmount,
      type: TransactionType.fromDb(map['type'] as String? ?? 'expense'),
      scope: ExpenseScope.fromDb(map['scope'] as String? ?? 'personal'),
      categoryId: map['category_id'] as int,
      eventId: map['event_id'] as int?,
      itemNote: map['item_note'] as String? ?? '',
      receiptPath: map['receipt_path'] as String?,
      date: map['date'] as String,
      createdAt:
          map['created_at'] as String? ?? DateTime.now().toIso8601String(),
    );
  }
}

/// 附帶分類與備忘詳情的複合檢視模型，供清單與報表直接渲染
class TransactionWithDetails {
  const TransactionWithDetails({
    required this.transaction,
    required this.category,
    this.event,
  });

  final TransactionModel transaction;
  final CategoryModel category;
  final EventModel? event;

  /// 優先顯示使用者填寫的「做什麼事」，若空白則退回顯示分類名稱
  String get displayTitle => transaction.itemNote.trim().isNotEmpty
      ? transaction.itemNote
      : category.name;
}

/// 單日花費與標記摘要，供月曆每一格快速顯示金額與彩色小圓點
class DailyCalendarSummary {
  const DailyCalendarSummary({
    required this.date,
    this.personalExpense = 0,
    this.personalIncome = 0,
    this.publicExpense = 0,
    this.memoCount = 0,
    this.waterCups = 0,
  });

  final String date;
  final int personalExpense;
  final int personalIncome;
  final int publicExpense;
  final int memoCount;
  final int waterCups;

  bool get hasPublicExpense => publicExpense > 0;
  bool get hasMemo => memoCount > 0;
  bool get hasWater => waterCups > 0;
}
