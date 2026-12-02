import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/character_birthdays.dart';
import '../../providers/app_providers.dart';
import 'widgets/birthday_overview_sheet.dart';
import 'widgets/daily_memo_card.dart';
import 'widgets/daily_transactions_card.dart';
import 'widgets/spending_calendar_card.dart';
import 'widgets/top_up_sheet.dart';
import 'widgets/transaction_entry_sheet.dart';
import 'widgets/wallet_summary_card.dart';
import 'widgets/water_tracker_card.dart';

/// 頁籤 1：月曆首頁（整合錢包總餘額、看得到花費與角色生日的月曆、每日喝水紀錄、當日備忘與極簡快記）
class CalendarHomeScreen extends ConsumerWidget {
  const CalendarHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final dayBirthdays = ref.watch(selectedDateBirthdaysProvider);
    final dateTitle = DateFormat('M月d日（E）', 'zh_TW').format(selectedDate);

    return Scaffold(
      appBar: AppBar(
        title: const Text('記帳行事曆'),
        actions: [
          IconButton(
            tooltip: 'Our Notes 角色生日一覽',
            onPressed: () => showBirthdayOverviewSheet(context),
            icon: const Icon(Icons.cake_rounded, color: Color(0xFFEC407A)),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 92),
        children: [
          // 1. 頂部個人錢包 ＆ 公費帳戶雙餘額卡片（各自具備加錢按鈕）
          WalletSummaryCard(
            onTapAddMoney: (scope) =>
                showTopUpSheet(context, initialScope: scope),
          ),
          const SizedBox(height: 12),
          // 2. 直看每日花費、加錢與角色生日的互動月曆
          const SpendingCalendarCard(),
          const SizedBox(height: 14),
          // 3. 所選日期標題列
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              dateTitle,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          // 4. 若所選日期有角色過生日，顯示專屬角色慶生橫幅卡
          for (final char in dayBirthdays) ...[
            _BirthdayCelebrationCard(birthday: char),
            const SizedBox(height: 10),
          ],
          // 5. 當日喝水紀錄卡片（一鍵 +1 杯 / 水滴進度）
          const WaterTrackerCard(),
          const SizedBox(height: 10),
          // 6. 當日極簡備忘卡片
          const DailyMemoCard(),
          const SizedBox(height: 10),
          // 7. 當日收支明細卡片
          const DailyTransactionsCard(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showTransactionEntrySheet(context),
        icon: const Icon(Icons.edit_note_rounded),
        label: const Text(
          '記一筆',
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
      ),
    );
  }
}

class _BirthdayCelebrationCard extends StatelessWidget {
  const _BirthdayCelebrationCard({required this.birthday});
  final CharacterBirthday birthday;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: birthday.color.withValues(alpha: 0.45),
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: birthday.color.withValues(alpha: 0.16),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.cake_rounded, size: 20, color: birthday.color),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '🎂 ${birthday.monthDayLabel} ${birthday.name} 生日快樂！',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                Text(
                  'BanG Dream! Our Notes ｜ ${birthday.band}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
