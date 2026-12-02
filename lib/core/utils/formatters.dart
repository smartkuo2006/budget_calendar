import 'package:intl/intl.dart';

/// 日期鍵（`YYYY-MM-DD`）與新台幣整數金額格式化工具
class Formatters {
  Formatters._();

  static final NumberFormat _numberFormat = NumberFormat('#,###', 'zh_TW');

  /// 將 [DateTime] 轉為不受時區偏移影響的 `YYYY-MM-DD` 字串
  static String toDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  /// 將 `YYYY-MM-DD` 轉回本地 [DateTime]（午夜零時）
  static DateTime parseDateKey(String dateKey) {
    final parts = dateKey.split('-');
    if (parts.length == 3) {
      final y = int.tryParse(parts[0]);
      final m = int.tryParse(parts[1]);
      final d = int.tryParse(parts[2]);
      if (y != null && m != null && d != null) {
        return DateTime(y, m, d);
      }
    }
    return DateTime.now();
  }

  /// 將 [DateTime] 轉為月份鍵 `YYYY-MM`
  static String toMonthKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    return '$y-$m';
  }

  /// 格式化金額（例如：`6000` -> `$6,000`，`-120` -> `-$120`）
  static String currency(int amount) {
    if (amount < 0) {
      return '-\$${_numberFormat.format(amount.abs())}';
    }
    return '\$${_numberFormat.format(amount)}';
  }

  /// 格式化不帶 `$` 的千分位數字（例如：`6,000`）
  static String compactNumber(int amount) {
    return _numberFormat.format(amount);
  }
}
