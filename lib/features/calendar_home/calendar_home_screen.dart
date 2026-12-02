import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/character_birthdays.dart';
import '../../providers/app_providers.dart';
import 'widgets/birthday_overview_sheet.dart';
import 'widgets/daily_memo_card.dart';
import 'widgets/daily_transactions_card.dart';
import 'widgets/overdue_rollover_banner.dart';
import 'widgets/spending_calendar_card.dart';
import 'widgets/top_up_sheet.dart';
import 'widgets/transaction_entry_sheet.dart';
import 'widgets/transaction_search_sheet.dart';
import 'widgets/wallet_summary_card.dart';
import 'widgets/water_tracker_card.dart';

/// 頁籤 1：月曆首頁（v1.1：整合搜尋、深色模式快切、僅限當天記帳、未完成待辦順延、4杯喝水目標與角色生日）
class CalendarHomeScreen extends ConsumerWidget {
  const CalendarHomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final dayBirthdays = ref.watch(selectedDateBirthdaysProvider);
    final dateTitle = DateFormat('M月d日（E）', 'zh_TW').format(selectedDate);
    final now = DateTime.now();
    final isToday = isSameDay(selectedDate, now);

    return Scaffold(
      appBar: AppBar(
        title: const Text('記帳行事曆'),
        actions: [
          IconButton(
            tooltip: '搜尋歷史帳目',
            onPressed: () => showTransactionSearchSheet(context),
            icon: const Icon(Icons.search_rounded),
          ),
          IconButton(
            tooltip: 'Our Notes 角色生日一覽',
            onPressed: () => showBirthdayOverviewSheet(context),
            icon: const Icon(Icons.cake_rounded, color: Color(0xFFEC407A)),
          ),
          IconButton(
            tooltip: context.isDark ? '切換淺色模式' : '切換深色模式',
            onPressed: () {
              ref
                  .read(appThemeModeProvider.notifier)
                  .toggleLightDark(Theme.of(context).brightness);
            },
            icon: Icon(
              context.isDark
                  ? Icons.light_mode_rounded
                  : Icons.dark_mode_outlined,
            ),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 92),
        children: [
          // 1. 頂部個人錢包 ＆ 公費帳戶雙餘額卡片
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
            child: Row(
              children: [
                Text(
                  dateTitle,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                if (isToday) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      '今天',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 8),
          // 4. 若過去（如昨天）有未完成待辦事項，貼心提示一鍵順延到今天
          const OverdueRolloverBanner(),
          // 5. 若所選日期有角色過生日，顯示專屬角色慶生橫幅卡
          for (final char in dayBirthdays) ...[
            _BirthdayCelebrationCard(birthday: char),
            const SizedBox(height: 10),
          ],
          // 6. 當日喝水紀錄卡片（預設目標一天 4 杯）
          const WaterTrackerCard(),
          const SizedBox(height: 10),
          // 7. 今日待辦事項打勾卡片
          const DailyMemoCard(),
          const SizedBox(height: 10),
          // 8. 當日收支明細卡片（支援左滑／長按複製與刪除）
          const DailyTransactionsCard(),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (!isToday) {
            final today = DateTime.now();
            ref.read(focusedMonthProvider.notifier).setMonth(today);
            ref.read(selectedDateProvider.notifier).selectDate(today);
          }
          showTransactionEntrySheet(context);
        },
        icon: Icon(isToday ? Icons.edit_note_rounded : Icons.today_rounded),
        label: Text(
          isToday ? '記一筆' : '回今天記帳',
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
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
        color: context.cardBg,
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
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                Text(
                  'BanG Dream! Our Notes ｜ ${birthday.band}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: context.textSecondaryColor,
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
