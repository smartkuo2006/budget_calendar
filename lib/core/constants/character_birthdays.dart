import 'package:flutter/material.dart';
import 'app_colors.dart';

/// 《BanG Dream! Our Notes（交織的樂章）》角色生日資料模型
class CharacterBirthday {
  const CharacterBirthday({
    required this.month,
    required this.day,
    required this.name,
    required this.band,
    required this.colorHex,
  });

  final int month;
  final int day;
  final String name;
  final String band;
  final String colorHex;

  Color get color => AppColors.fromHex(colorHex);

  String get monthDayLabel => '$month/$day';
}

/// 完整收錄圖片中 1～12 月共 26 位角色生日一覽
class CharacterBirthdays {
  CharacterBirthdays._();

  static const List<CharacterBirthday> all = [
    // 1月
    CharacterBirthday(
      month: 1,
      day: 14,
      name: '若葉睦',
      band: 'Ave Mujica',
      colorHex: '#799978',
    ),
    // 2月
    CharacterBirthday(
      month: 2,
      day: 7,
      name: '峰月律',
      band: '夢限大MewType',
      colorHex: '#4BA6DE',
    ),
    CharacterBirthday(
      month: 2,
      day: 14,
      name: '豐川祥子',
      band: 'Ave Mujica',
      colorHex: '#7799CC',
    ),
    CharacterBirthday(
      month: 2,
      day: 22,
      name: '要樂奈',
      band: 'MyGO!!!!!',
      colorHex: '#66CC55',
    ),
    // 3月
    CharacterBirthday(
      month: 3,
      day: 5,
      name: '四宮寧月',
      band: '一家Dumb Rock!',
      colorHex: '#D9A78B',
    ),
    CharacterBirthday(
      month: 3,
      day: 12,
      name: '汐見螢',
      band: 'millsage',
      colorHex: '#44D644',
    ),
    CharacterBirthday(
      month: 3,
      day: 30,
      name: '伊澤棗',
      band: 'millsage',
      colorHex: '#E53935',
    ),
    // 4月
    CharacterBirthday(
      month: 4,
      day: 2,
      name: '梅里千櫻梨',
      band: '一家Dumb Rock!',
      colorHex: '#EE6B74',
    ),
    CharacterBirthday(
      month: 4,
      day: 7,
      name: '八幡海鈴',
      band: 'Ave Mujica',
      colorHex: '#38575B',
    ),
    CharacterBirthday(
      month: 4,
      day: 17,
      name: '宮永野乃花',
      band: '夢限大MewType',
      colorHex: '#DF95C8',
    ),
    // 5月
    CharacterBirthday(
      month: 5,
      day: 6,
      name: '矢倉蓬咲',
      band: '一家Dumb Rock!',
      colorHex: '#5C8D7A',
    ),
    CharacterBirthday(
      month: 5,
      day: 27,
      name: '長崎爽世',
      band: 'MyGO!!!!!',
      colorHex: '#DEC05B',
    ),
    // 6月
    CharacterBirthday(
      month: 6,
      day: 1,
      name: '祐天寺若麥',
      band: 'Ave Mujica',
      colorHex: '#995BA3',
    ),
    CharacterBirthday(
      month: 6,
      day: 26,
      name: '三角初華',
      band: 'Ave Mujica',
      colorHex: '#A88B3A',
    ),
    // 7月
    CharacterBirthday(
      month: 7,
      day: 16,
      name: '濱崎茉帆',
      band: 'millsage',
      colorHex: '#26C6DA',
    ),
    CharacterBirthday(
      month: 7,
      day: 28,
      name: '須賀蕾葉',
      band: '一家Dumb Rock!',
      colorHex: '#F57C00',
    ),
    // 8月
    CharacterBirthday(
      month: 8,
      day: 9,
      name: '椎名立希',
      band: 'MyGO!!!!!',
      colorHex: '#69669A',
    ),
    CharacterBirthday(
      month: 8,
      day: 16,
      name: '仲町阿拉蕾',
      band: '夢限大MewType',
      colorHex: '#FBC02D',
    ),
    // 9月
    CharacterBirthday(
      month: 9,
      day: 8,
      name: '千早愛音',
      band: 'MyGO!!!!!',
      colorHex: '#F06292',
    ),
    CharacterBirthday(
      month: 9,
      day: 19,
      name: '藤都子',
      band: '夢限大MewType',
      colorHex: '#8E6BC5',
    ),
    // 10月
    CharacterBirthday(
      month: 10,
      day: 4,
      name: '馬橋心玖',
      band: '一家Dumb Rock!',
      colorHex: '#1EB5EE',
    ),
    CharacterBirthday(
      month: 10,
      day: 24,
      name: '和泉朋花',
      band: 'millsage',
      colorHex: '#EC7ECE',
    ),
    // 11月
    CharacterBirthday(
      month: 11,
      day: 4,
      name: '千石由乃',
      band: '夢限大MewType',
      colorHex: '#E86688',
    ),
    CharacterBirthday(
      month: 11,
      day: 22,
      name: '高松燈',
      band: 'MyGO!!!!!',
      colorHex: '#6CA8D1',
    ),
    // 12月
    CharacterBirthday(
      month: 12,
      day: 10,
      name: '琴平凪',
      band: 'millsage',
      colorHex: '#4954C4',
    ),
    CharacterBirthday(
      month: 12,
      day: 15,
      name: '澤海奏多',
      band: 'millsage',
      colorHex: '#6CC2A5',
    ),
  ];

  /// 查詢指定日期當天過生日的角色清單（每年自動適用）
  static List<CharacterBirthday> forDate(DateTime date) {
    return all
        .where((c) => c.month == date.month && c.day == date.day)
        .toList(growable: false);
  }

  /// 查詢指定月份過生日的角色清單
  static List<CharacterBirthday> forMonth(int month) {
    return all.where((c) => c.month == month).toList(growable: false);
  }

  /// 計算距離指定基準日（如今天）最近即將到來的角色生日與剩餘天數
  static ({CharacterBirthday character, int daysUntil}) nextUpcoming(
    DateTime fromDate,
  ) {
    final base = DateTime(fromDate.year, fromDate.month, fromDate.day);
    CharacterBirthday best = all.first;
    int minDays = 9999;

    for (final c in all) {
      var candidate = DateTime(base.year, c.month, c.day);
      if (candidate.isBefore(base)) {
        candidate = DateTime(base.year + 1, c.month, c.day);
      }
      final diff = candidate.difference(base).inDays;
      if (diff < minDays) {
        minDays = diff;
        best = c;
      }
    }
    return (character: best, daysUntil: minDays);
  }
}
