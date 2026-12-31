import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/character_birthdays.dart';
import '../../core/utils/formatters.dart';
import '../../models/extra_feature_models.dart';
import '../../models/foreign_and_fortune_models.dart';
import '../../providers/app_providers.dart';
import 'widgets/birthday_confetti_overlay.dart';
import 'widgets/birthday_overview_sheet.dart';
import 'widgets/carrier_barcode_sheet.dart';
import 'widgets/countdown_events_card.dart';
import 'widgets/daily_fortune_card.dart';
import 'widgets/daily_memo_card.dart';
import 'widgets/daily_transactions_card.dart';
import 'widgets/debts_tracker_sheet.dart';
import 'widgets/foreign_transaction_sheet.dart';
import 'widgets/foreign_transactions_card.dart';
import 'widgets/foreign_wallet_card.dart';
import 'widgets/monthly_budget_card.dart';
import 'widgets/overdue_rollover_banner.dart';
import 'widgets/savings_goals_sheet.dart';
import 'widgets/spending_calendar_card.dart';
import 'widgets/streak_and_badges_sheet.dart';
import 'widgets/top_up_sheet.dart';
import 'widgets/transaction_entry_sheet.dart';
import 'widgets/transaction_search_sheet.dart';
import 'widgets/wallet_summary_card.dart';
import 'widgets/water_tracker_card.dart';
import 'widgets/what_to_eat_sheet.dart';

/// 頁籤 1：月曆首頁（v2.0 完全體：整合載具條碼、撲滿、代墊待收、今日課表提示、慶生彩帶特效與零消費日徽章）
class CalendarHomeScreen extends ConsumerStatefulWidget {
  const CalendarHomeScreen({super.key});

  @override
  ConsumerState<CalendarHomeScreen> createState() => _CalendarHomeScreenState();
}

class _CalendarHomeScreenState extends ConsumerState<CalendarHomeScreen> {
  int _confettiTrigger = 0;
  bool _checkedInitialTodayBirthday = false;

  @override
  Widget build(BuildContext context) {
    final selectedDate = ref.watch(selectedDateProvider);
    final dayBirthdays = ref.watch(selectedDateBirthdaysProvider);
    final weeklyCourses = ref.watch(weeklyCoursesProvider).value ?? const {};
    final lockedPiggy = ref.watch(totalPiggyLockedProvider).value ?? 0;
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;
    final isForeignMode = ref.watch(isForeignModeProvider).value ?? false;
    final foreignConfig =
        ref.watch(foreignCurrencyConfigProvider).value ??
        ForeignCurrencyConfig.defaultJpy;
    final achievementStats = ref.watch(achievementStatsProvider).value;
    final debts = ref.watch(debtsProvider).value ?? const <DebtRecordModel>[];
    final pendingOwedToMe = debts
        .where((d) => !d.isSettled && d.direction == DebtDirection.owedToMe)
        .fold<int>(0, (s, d) => s + d.amount);

    final dateTitle = DateFormat('M月d日（E）', 'zh_TW').format(selectedDate);
    final now = DateTime.now();
    final isToday = isSameDay(selectedDate, now);
    final todayBirthdays = CharacterBirthdays.forDate(now);
    final dayCourseText = weeklyCourses[selectedDate.weekday] ?? '';

    // 若今天剛好是某位角色生日，首次開啟首頁自動飄一波慶生彩帶！
    if (!_checkedInitialTodayBirthday) {
      _checkedInitialTodayBirthday = true;
      if (todayBirthdays.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() => _confettiTrigger++);
        });
      }
    }

    final confettiColor = dayBirthdays.isNotEmpty
        ? dayBirthdays.first.color
        : (todayBirthdays.isNotEmpty
              ? todayBirthdays.first.color
              : Theme.of(context).colorScheme.primary);

    return BirthdayConfettiOverlay(
      triggerCount: _confettiTrigger,
      primaryColor: confettiColor,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('記帳行事曆'),
          actions: [
            IconButton(
              tooltip: '手機發票載具條碼',
              onPressed: () => showCarrierBarcodeSheet(context),
              icon: const Icon(Icons.qr_code_scanner_rounded),
            ),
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
            const SizedBox(width: 2),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(14, 6, 14, 92),
          children: [
            // 0. 一鍵切換「台幣帳本 ⇄ 外幣帳本」切換列
            _CurrencyModeToggleBar(
              isForeignMode: isForeignMode,
              foreignCode: foreignConfig.code,
              onSelectMode: (foreign) {
                HapticFeedback.selectionClick();
                ref
                    .read(isForeignModeProvider.notifier)
                    .setForeignMode(foreign);
              },
            ),
            const SizedBox(height: 10),
            if (isForeignMode) ...[
              const ForeignWalletCard(),
              const SizedBox(height: 10),
            ] else ...[
              // 1. 頂部個人錢包 ＆ 公費帳戶雙餘額卡片
              WalletSummaryCard(
                onTapAddMoney: (scope) =>
                    showTopUpSheet(context, initialScope: scope),
              ),
              const SizedBox(height: 8),
              // 1b. 單列清爽橫向快捷工具條（整合夢想撲滿、代墊、成就徽章、今天吃什麼，節省首頁高度）
              SizedBox(
                height: 40,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _QuickToolChip(
                      icon: Icons.savings_rounded,
                      iconColor: const Color(0xFFEC407A),
                      label: lockedPiggy > 0
                          ? (hidePersonal
                                ? '夢想撲滿 \$ ••••'
                                : '夢想撲滿 ${Formatters.currency(lockedPiggy)}')
                          : '夢想存錢撲滿',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showSavingsGoalsSheet(context);
                      },
                    ),
                    const SizedBox(width: 8),
                    _QuickToolChip(
                      icon: Icons.handshake_rounded,
                      iconColor: Theme.of(context).colorScheme.primary,
                      label: pendingOwedToMe > 0
                          ? '待收代墊 ${Formatters.currency(pendingOwedToMe)}'
                          : '代墊／誰欠我錢',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showDebtsTrackerSheet(context);
                      },
                    ),
                    const SizedBox(width: 8),
                    _QuickToolChip(
                      icon: Icons.local_fire_department_rounded,
                      iconColor: const Color(0xFFF97316),
                      label:
                          '連續 ${achievementStats?.currentStreak ?? 0} 天 · 成就徽章',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showStreakAndBadgesSheet(context);
                      },
                    ),
                    const SizedBox(width: 8),
                    _QuickToolChip(
                      icon: Icons.restaurant_menu_rounded,
                      iconColor: const Color(0xFF10B981),
                      label: '今天吃什麼？抽籤',
                      onTap: () {
                        HapticFeedback.selectionClick();
                        showWhatToEatSheet(context);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              // 1c. 每月個人預算進度條 ＋ 每日建議花費額度
              const MonthlyBudgetCard(),
              const SizedBox(height: 10),
            ],
            // 2. 直看每日花費（自動依台幣/外幣模式切換）、零消費星星與角色生日的互動月曆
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
                        color: Theme.of(
                          context,
                        ).colorScheme.primary.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '今天',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // 3b. 若該星期幾有設定固定課表，貼心顯示單行課程提醒！
            if (dayCourseText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '今日課程：$dayCourseText',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 8),
            // 4. 若過去有未完成待辦事項，貼心提示一鍵順延到今天
            const OverdueRolloverBanner(),
            // 5. 若所選日期有角色過生日，顯示慶生卡片（點一下可再次噴發慶生彩帶！）
            for (final char in dayBirthdays) ...[
              _BirthdayCelebrationCard(
                birthday: char,
                onTapCelebrate: () => setState(() => _confettiTrigger++),
              ),
              const SizedBox(height: 10),
            ],
            // 5. 每日御神籤・今日運勢卡片（每天限抽一次）
            const DailyFortuneCard(),
            const SizedBox(height: 10),
            if (!isForeignMode) ...[
              // 6. 當日喝水紀錄卡片（預設目標一天 4 杯）
              const WaterTrackerCard(),
              const SizedBox(height: 10),
            ],
            // 6b. 重要事件倒數日卡片（考試／演唱會／搶票／出國）
            const CountdownEventsCard(),
            const SizedBox(height: 10),
            // 7. 今日待辦事項打勾卡片
            const DailyMemoCard(),
            const SizedBox(height: 10),
            // 8. 當日收支明細卡片（依模式顯示外幣明細或台幣明細）
            if (isForeignMode)
              const ForeignTransactionsCard()
            else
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
            if (isForeignMode) {
              showForeignTransactionSheet(context);
            } else {
              showTransactionEntrySheet(context);
            }
          },
          icon: Icon(
            isToday
                ? (isForeignMode
                      ? Icons.currency_exchange_rounded
                      : Icons.edit_note_rounded)
                : Icons.today_rounded,
          ),
          label: Text(
            isForeignMode
                ? (isToday ? '記外幣帳 (${foreignConfig.symbol})' : '回今天記外幣')
                : (isToday ? '記一筆' : '回今天記帳'),
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
          ),
        ),
      ),
    );
  }
}

class _CurrencyModeToggleBar extends StatelessWidget {
  const _CurrencyModeToggleBar({
    required this.isForeignMode,
    required this.foreignCode,
    required this.onSelectMode,
  });

  final bool isForeignMode;
  final String foreignCode;
  final ValueChanged<bool> onSelectMode;

  @override
  Widget build(BuildContext context) {
    final accentColor = Theme.of(context).colorScheme.primary;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: context.cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: context.borderColor),
      ),
      child: Row(
        children: [
          Expanded(
            child: _ModePill(
              selected: !isForeignMode,
              accentColor: accentColor,
              icon: Icons.payments_rounded,
              label: '台幣帳本',
              onTap: () => onSelectMode(false),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: _ModePill(
              selected: isForeignMode,
              accentColor: accentColor,
              icon: Icons.flight_takeoff_rounded,
              label: '外幣 ($foreignCode)',
              onTap: () => onSelectMode(true),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePill extends StatelessWidget {
  const _ModePill({
    required this.selected,
    required this.accentColor,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final Color accentColor;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? accentColor : Colors.transparent,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.white : context.textSecondaryColor,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: selected ? Colors.white : context.textSecondaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickToolChip extends StatelessWidget {
  const _QuickToolChip({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.cardBg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: context.textPrimaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BirthdayCelebrationCard extends StatelessWidget {
  const _BirthdayCelebrationCard({
    required this.birthday,
    required this.onTapCelebrate,
  });

  final CharacterBirthday birthday;
  final VoidCallback onTapCelebrate;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTapCelebrate,
      child: Container(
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
                    '${birthday.monthDayLabel} ${birthday.name} 生日快樂',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  Text(
                    '${birthday.band} · 點擊可再次播放慶生特效',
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
      ),
    );
  }
}
