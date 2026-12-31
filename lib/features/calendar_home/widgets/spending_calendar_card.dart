import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/character_birthdays.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/foreign_and_fortune_models.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';

/// 清爽白底互動月曆卡片：每格直接顯示當日個人花費（`-120`）、加錢（`+6,000`）、角色生日與備忘／公費／喝水色點
class SpendingCalendarCard extends ConsumerWidget {
  const SpendingCalendarCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focusedMonth = ref.watch(focusedMonthProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final summariesAsync = ref.watch(monthDailySummariesProvider);
    final earliestDate = ref.watch(earliestActivityDateProvider).value;
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;
    final isForeignMode = ref.watch(isForeignModeProvider).value ?? false;
    final foreignConfig =
        ref.watch(foreignCurrencyConfigProvider).value ??
        ForeignCurrencyConfig.defaultJpy;
    final foreignSummaries =
        ref.watch(foreignMonthDailySummariesProvider).value ??
        const <String, ForeignDailySummary>{};
    final summaries =
        summariesAsync.value ?? const <String, DailyCalendarSummary>{};

    final now = DateTime.now();
    final todayMidnight = DateTime(now.year, now.month, now.day);
    final isTodaySelected =
        isSameDay(selectedDate, now) &&
        focusedMonth.year == now.year &&
        focusedMonth.month == now.month;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
        child: Column(
          children: [
            // 自訂清爽月份標題列
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_left_rounded),
                    onPressed: () {
                      final prev = DateTime(
                        focusedMonth.year,
                        focusedMonth.month - 1,
                        1,
                      );
                      ref.read(focusedMonthProvider.notifier).setMonth(prev);
                    },
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '${focusedMonth.year} 年 ${focusedMonth.month} 月',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ),
                  ),
                  if (!isTodaySelected)
                    TextButton(
                      onPressed: () {
                        final today = DateTime.now();
                        ref.read(focusedMonthProvider.notifier).setMonth(today);
                        ref
                            .read(selectedDateProvider.notifier)
                            .selectDate(today);
                      },
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                      child: const Text(
                        '今天',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_right_rounded),
                    onPressed: () {
                      final next = DateTime(
                        focusedMonth.year,
                        focusedMonth.month + 1,
                        1,
                      );
                      ref.read(focusedMonthProvider.notifier).setMonth(next);
                    },
                  ),
                ],
              ),
            ),
            // 迷你圖例說明列
            const Padding(
              padding: EdgeInsets.only(bottom: 8, top: 2),
              child: Wrap(
                spacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  _LegendItem(color: AppColors.memoDot, label: '待辦'),
                  _LegendItem(color: AppColors.publicBadge, label: '公費'),
                  _LegendItem(color: Color(0xFF0EA5E9), label: '喝水'),
                  _LegendStarItem(),
                  _LegendCakeItem(),
                ],
              ),
            ),
            TableCalendar<void>(
              locale: 'zh_TW',
              firstDay: DateTime(2020, 1, 1),
              lastDay: DateTime(2035, 12, 31),
              focusedDay: focusedMonth,
              headerVisible: false,
              sixWeekMonthsEnforced: false,
              startingDayOfWeek: StartingDayOfWeek.monday,
              rowHeight: 62,
              daysOfWeekHeight: 24,
              availableGestures: AvailableGestures.horizontalSwipe,
              selectedDayPredicate: (day) => isSameDay(day, selectedDate),
              onDaySelected: (selected, focused) {
                HapticFeedback.selectionClick();
                ref.read(selectedDateProvider.notifier).selectDate(selected);
                if (selected.month != focusedMonth.month ||
                    selected.year != focusedMonth.year) {
                  ref.read(focusedMonthProvider.notifier).setMonth(selected);
                }
              },
              onPageChanged: (focused) {
                ref.read(focusedMonthProvider.notifier).setMonth(focused);
              },
              daysOfWeekStyle: const DaysOfWeekStyle(
                weekdayStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
                weekendStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFFEF4444),
                ),
              ),
              calendarBuilders: CalendarBuilders(
                defaultBuilder: (context, day, focusedDay) {
                  final key = Formatters.toDateKey(day);
                  return _DayCell(
                    day: day,
                    summary: summaries[key],
                    foreignSummary: foreignSummaries[key],
                    isForeignMode: isForeignMode,
                    foreignSymbol: foreignConfig.symbol,
                    earliestDate: earliestDate,
                    todayMidnight: todayMidnight,
                    hidePersonal: hidePersonal,
                    isSelected: false,
                    isToday: false,
                    isOutside: false,
                  );
                },
                todayBuilder: (context, day, focusedDay) {
                  final key = Formatters.toDateKey(day);
                  return _DayCell(
                    day: day,
                    summary: summaries[key],
                    foreignSummary: foreignSummaries[key],
                    isForeignMode: isForeignMode,
                    foreignSymbol: foreignConfig.symbol,
                    earliestDate: earliestDate,
                    todayMidnight: todayMidnight,
                    hidePersonal: hidePersonal,
                    isSelected: false,
                    isToday: true,
                    isOutside: false,
                  );
                },
                selectedBuilder: (context, day, focusedDay) {
                  final key = Formatters.toDateKey(day);
                  return _DayCell(
                    day: day,
                    summary: summaries[key],
                    foreignSummary: foreignSummaries[key],
                    isForeignMode: isForeignMode,
                    foreignSymbol: foreignConfig.symbol,
                    earliestDate: earliestDate,
                    todayMidnight: todayMidnight,
                    hidePersonal: hidePersonal,
                    isSelected: true,
                    isToday: isSameDay(day, now),
                    isOutside: false,
                  );
                },
                outsideBuilder: (context, day, focusedDay) => _DayCell(
                  day: day,
                  summary: null,
                  foreignSummary: null,
                  isForeignMode: isForeignMode,
                  foreignSymbol: foreignConfig.symbol,
                  earliestDate: null,
                  todayMidnight: todayMidnight,
                  hidePersonal: hidePersonal,
                  isSelected: false,
                  isToday: false,
                  isOutside: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.summary,
    required this.foreignSummary,
    required this.isForeignMode,
    required this.foreignSymbol,
    required this.earliestDate,
    required this.todayMidnight,
    required this.hidePersonal,
    required this.isSelected,
    required this.isToday,
    required this.isOutside,
  });

  final DateTime day;
  final DailyCalendarSummary? summary;
  final ForeignDailySummary? foreignSummary;
  final bool isForeignMode;
  final String foreignSymbol;
  final String? earliestDate;
  final DateTime todayMidnight;
  final bool hidePersonal;
  final bool isSelected;
  final bool isToday;
  final bool isOutside;

  @override
  Widget build(BuildContext context) {
    final accentColor = Theme.of(context).colorScheme.primary;
    final birthdays = isOutside
        ? const <CharacterBirthday>[]
        : CharacterBirthdays.forDate(day);
    final hasBirthday = birthdays.isNotEmpty;
    final personalExpense = summary?.personalExpense ?? 0;
    final personalIncome = summary?.personalIncome ?? 0;
    final foreignExpense = foreignSummary?.expense ?? 0;
    final foreignIncome = foreignSummary?.income ?? 0;

    final dayMidnight = DateTime(day.year, day.month, day.day);
    final dayKey = Formatters.toDateKey(dayMidnight);
    final isNoSpendDay =
        !isForeignMode &&
        !isOutside &&
        earliestDate != null &&
        dayMidnight.isBefore(todayMidnight) &&
        dayKey.compareTo(earliestDate!) >= 0 &&
        personalExpense == 0;

    // 決定中間那行要顯示什麼：優先顯示個人花費 -> 個人加錢 -> 壽星名字
    String? middleLabel;
    Color middleColor = AppColors.textSecondary;

    if (isForeignMode) {
      if (foreignExpense > 0) {
        middleLabel = hidePersonal
            ? '•••'
            : '-$foreignSymbol${Formatters.compactNumber(foreignExpense)}';
        middleColor = isSelected ? Colors.white : AppColors.expense;
      } else if (foreignIncome > 0) {
        middleLabel = hidePersonal
            ? '•••'
            : '+$foreignSymbol${Formatters.compactNumber(foreignIncome)}';
        middleColor = isSelected ? const Color(0xFFA7F3D0) : AppColors.income;
      } else if (hasBirthday) {
        middleLabel = birthdays.first.name;
        middleColor = isSelected ? Colors.white : birthdays.first.color;
      }
    } else if (personalExpense > 0) {
      middleLabel = hidePersonal
          ? '•••'
          : '-${Formatters.compactNumber(personalExpense)}';
      middleColor = isSelected ? Colors.white : AppColors.expense;
    } else if (personalIncome > 0) {
      middleLabel = hidePersonal
          ? '•••'
          : '+${Formatters.compactNumber(personalIncome)}';
      middleColor = isSelected ? const Color(0xFFA7F3D0) : AppColors.income;
    } else if (hasBirthday) {
      middleLabel = birthdays.first.name;
      middleColor = isSelected ? Colors.white : birthdays.first.color;
    }

    final bgColor = isSelected
        ? accentColor
        : isToday
        ? accentColor.withValues(alpha: 0.10)
        : (hasBirthday
              ? birthdays.first.color.withValues(alpha: 0.07)
              : Colors.transparent);

    final borderColor = isSelected
        ? accentColor
        : isToday
        ? accentColor.withValues(alpha: 0.50)
        : (hasBirthday
              ? birthdays.first.color.withValues(alpha: 0.35)
              : Colors.transparent);

    final dayTextColor = isOutside
        ? context.textHintColor.withValues(alpha: 0.45)
        : isSelected
        ? Colors.white
        : context.textPrimaryColor;

    return Container(
      margin: const EdgeInsets.all(2),
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: borderColor, width: 1),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // 第一列：日期數字 ＋ 角色生日小蛋糕圖示
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${day.day}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: isSelected || isToday
                      ? FontWeight.w800
                      : FontWeight.w600,
                  color: dayTextColor,
                  height: 1.1,
                ),
              ),
              if (hasBirthday) ...[
                const SizedBox(width: 2),
                Icon(
                  Icons.cake_rounded,
                  size: 10.5,
                  color: isSelected
                      ? Colors.amberAccent
                      : birthdays.first.color,
                ),
              ] else if (isNoSpendDay) ...[
                const SizedBox(width: 1.5),
                Icon(
                  Icons.star_rounded,
                  size: 10.5,
                  color: isSelected
                      ? Colors.amberAccent
                      : const Color(0xFFF59E0B),
                ),
              ],
            ],
          ),
          // 第二列：當日花費 (-120) / 加錢 (+6,000) / 壽星名稱
          SizedBox(
            height: 15,
            child: middleLabel == null
                ? null
                : FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      middleLabel,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: middleColor,
                      ),
                    ),
                  ),
          ),
          // 第三列：備忘、公費、喝水狀態小色點
          SizedBox(
            height: 6,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (summary?.hasMemo ?? false)
                  _Dot(
                    color: isSelected ? Colors.amberAccent : AppColors.memoDot,
                  ),
                if (summary?.hasPublicExpense ?? false)
                  _Dot(
                    color: isSelected
                        ? const Color(0xFFDDD6FE)
                        : AppColors.publicBadge,
                  ),
                if (summary?.hasWater ?? false)
                  _Dot(
                    color: isSelected
                        ? const Color(0xFFBAE6FD)
                        : const Color(0xFF0EA5E9),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 4.8,
      height: 4.8,
      margin: const EdgeInsets.symmetric(horizontal: 1.2),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _LegendCakeItem extends StatelessWidget {
  const _LegendCakeItem();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.cake_rounded, size: 11, color: Color(0xFFEC407A)),
        SizedBox(width: 3),
        Text(
          '角色生日',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _LegendStarItem extends StatelessWidget {
  const _LegendStarItem();

  @override
  Widget build(BuildContext context) {
    return const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.star_rounded, size: 12, color: Color(0xFFF59E0B)),
        SizedBox(width: 2),
        Text(
          '零消費日',
          style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
        ),
      ],
    );
  }
}
