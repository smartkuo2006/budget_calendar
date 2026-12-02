/// 支援記帳數字鍵盤「+ / - 順手算」的輕量整數算式解析器（例如 `39+25` -> `64`、`150-30+15` -> `135`）
class QuickMathEvaluator {
  QuickMathEvaluator._();

  /// 是否包含運算子（代表使用者正在進行加減計算）
  static bool hasOperator(String expr) {
    if (expr.isEmpty) return false;
    final body = expr.startsWith('-') ? expr.substring(1) : expr;
    return body.contains('+') || body.contains('-');
  }

  /// 即時計算算式結果；若結尾剛好停在 `+` 或 `-`（例如 `39+`），自動忽略尾端運算子算出目前小計 `39`
  static int evaluate(String rawExpr) {
    var cleaned = rawExpr.replaceAll(' ', '');
    if (cleaned.isEmpty) return 0;

    while (cleaned.isNotEmpty &&
        (cleaned.endsWith('+') || cleaned.endsWith('-'))) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    if (cleaned.isEmpty) return 0;

    var total = 0;
    var currentNumber = 0;
    var sign = 1;

    for (var i = 0; i < cleaned.length; i++) {
      final ch = cleaned[i];
      if (ch == '+') {
        total += sign * currentNumber;
        currentNumber = 0;
        sign = 1;
      } else if (ch == '-') {
        total += sign * currentNumber;
        currentNumber = 0;
        sign = -1;
      } else {
        final digit = int.tryParse(ch);
        if (digit != null) {
          currentNumber = currentNumber * 10 + digit;
        }
      }
    }
    total += sign * currentNumber;
    return total;
  }

  /// 格式化算式供畫面顯示（例如 `39+25` -> `39 + 25`）
  static String formatExpression(String expr) {
    return expr.replaceAll('+', ' + ').replaceAll('-', ' - ').trim();
  }
}
