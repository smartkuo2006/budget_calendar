import 'package:flutter/material.dart';

/// 集中管理分類圖示常數對照表，確保 Release APK 編譯時支援 Icon Tree-Shaking
class CategoryIcons {
  CategoryIcons._();

  static const int bus = 101;
  static const int food = 102;
  static const int study = 103;
  static const int shopping = 104;
  static const int group = 105;
  static const int game = 106;
  static const int medical = 107;
  static const int more = 108;
  static const int allowance = 201;
  static const int gift = 202;
  static const int drink = 109;
  static const int home = 110;
  static const int train = 111;
  static const int work = 203;

  static const Map<int, IconData> _iconMap = {
    bus: Icons.directions_bus_rounded,
    food: Icons.restaurant_rounded,
    study: Icons.menu_book_rounded,
    shopping: Icons.shopping_bag_rounded,
    group: Icons.groups_rounded,
    game: Icons.sports_esports_rounded,
    medical: Icons.medical_services_rounded,
    more: Icons.category_rounded,
    drink: Icons.local_cafe_rounded,
    home: Icons.home_rounded,
    train: Icons.subway_rounded,
    allowance: Icons.account_balance_wallet_rounded,
    gift: Icons.card_giftcard_rounded,
    work: Icons.payments_rounded,
  };

  /// 依資料庫儲存的 `icon_code` 取得對應 [IconData]
  static IconData fromCode(int code) {
    return _iconMap[code] ?? Icons.category_rounded;
  }

  /// 提供自訂分類挑選使用的所有圖示代碼清單
  static List<int> get availableCodes => _iconMap.keys.toList(growable: false);
}
