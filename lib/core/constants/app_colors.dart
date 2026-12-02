import 'package:flutter/material.dart';

/// 清爽帳本卡片風配色定義與 HEX 轉換工具
class AppColors {
  AppColors._();

  // 背景與卡片底色（清爽淺灰底＋純白圓角卡片）
  static const Color background = Color(0xFFF5F7FA);
  static const Color surface = Colors.white;
  static const Color cardBorder = Color(0xFFE8ECF2);

  // 主視覺與文字色
  static const Color primary = Color(0xFF3B82F6);
  static const Color textPrimary = Color(0xFF1E293B);
  static const Color textSecondary = Color(0xFF64748B);
  static const Color textHint = Color(0xFF94A3B8);

  // 收支與公私分流代表色
  static const Color personalBadge = Color(0xFF3B82F6); // 個人：清爽藍
  static const Color publicBadge = Color(0xFF8B5CF6); // 公費：柔和紫
  static const Color income = Color(0xFF10B981); // 加錢：翠綠
  static const Color expense = Color(0xFFEF4444); // 花費：珊瑚紅
  static const Color memoDot = Color(0xFFF59E0B); // 備忘：暖琥珀

  // 預設可選分類調色盤
  static const List<String> categoryPaletteHex = [
    '#4A90E2', // 交通藍
    '#FF8A65', // 飲食暖橘
    '#7E57C2', // 學業紫
    '#26A69A', // 日常青綠
    '#EC407A', // 社團粉紅
    '#FFCA28', // 娛樂琥珀黃
    '#78909C', // 其他藍灰
    '#43A047', // 生活費綠
    '#00ACC1', // 收入青藍
    '#EF5350', // 珊瑚紅
  ];

  /// 將 `#RRGGBB` 或 `RRGGBB` 轉為 [Color]
  static Color fromHex(String hexString) {
    final cleaned = hexString.replaceFirst('#', '').trim();
    if (cleaned.length == 6) {
      final value = int.tryParse('FF$cleaned', radix: 16);
      if (value != null) return Color(value);
    } else if (cleaned.length == 8) {
      final value = int.tryParse(cleaned, radix: 16);
      if (value != null) return Color(value);
    }
    return primary;
  }

  /// 將 [Color] 轉為 `#RRGGBB`
  static String toHex(Color color) {
    final r = (color.r * 255.0)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    final g = (color.g * 255.0)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    final b = (color.b * 255.0)
        .round()
        .clamp(0, 255)
        .toRadixString(16)
        .padLeft(2, '0');
    return '#${r.toUpperCase()}${g.toUpperCase()}${b.toUpperCase()}';
  }
}

/// 深淺色主題動態配色輔助 Extension
extension AppThemeContext on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;

  Color get cardBg => isDark ? const Color(0xFF1E293B) : Colors.white;
  Color get subtleBg =>
      isDark ? const Color(0xFF0F172A) : const Color(0xFFF5F7FA);
  Color get borderColor =>
      isDark ? const Color(0xFF334155) : const Color(0xFFE8ECF2);
  Color get textPrimaryColor =>
      isDark ? const Color(0xFFF1F5F9) : const Color(0xFF1E293B);
  Color get textSecondaryColor =>
      isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);
  Color get textHintColor =>
      isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8);
}
