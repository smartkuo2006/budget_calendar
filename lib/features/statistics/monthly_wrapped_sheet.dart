import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/category_model.dart';
import '../../providers/app_providers.dart';

/// 🏆 Spotify 風格「本月生活小回顧卡」：彙總最常消費項目、零消費日天數、喝水總杯數與完成待辦數！
Future<void> showMonthlyWrappedSheet(BuildContext context, DateTime month) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _MonthlyWrappedContent(month: month),
  );
}

class _MonthlyWrappedContent extends ConsumerWidget {
  const _MonthlyWrappedContent({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final monthKey = Formatters.toMonthKey(month);
    final accent = Theme.of(context).colorScheme.primary;

    return FutureBuilder<_WrappedStats>(
      future: _loadStats(ref, month, monthKey),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return Container(
            height: 300,
            decoration: BoxDecoration(
              color: context.cardBg,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
            ),
            child: const Center(child: CircularProgressIndicator()),
          );
        }

        final stats = snapshot.data!;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    accent,
                    HSLColor.fromColor(accent)
                        .withHue((HSLColor.fromColor(accent).hue + 38) % 360)
                        .withLightness(0.42)
                        .toColor(),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.amberAccent,
                        size: 24,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${month.year} 年 ${month.month} 月 · 生活小回顧',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close_rounded,
                          color: Colors.white70,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _WrappedTile(
                    emoji: '🏆',
                    label: '本月最常出現的消費',
                    value: stats.topItemTitle == null
                        ? '尚無消費紀錄'
                        : '${stats.topItemTitle}（共 ${stats.topItemCount} 次 · ${Formatters.currency(stats.topItemSum)}）',
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _WrappedTile(
                          emoji: '⭐',
                          label: '零消費省錢日',
                          value: '${stats.noSpendDays} 天',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _WrappedTile(
                          emoji: '💧',
                          label: '本月累計喝水',
                          value: '${stats.totalWaterCups} 杯',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _WrappedTile(
                          emoji: '✅',
                          label: '已完成待辦事項',
                          value: '${stats.completedTasks} 件',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _WrappedTile(
                          emoji: '💰',
                          label: '本月個人淨結餘',
                          value: Formatters.currency(stats.netSaved),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      stats.comment,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<_WrappedStats> _loadStats(
    WidgetRef ref,
    DateTime month,
    String monthKey,
  ) async {
    final txRepo = ref.read(transactionRepositoryProvider);
    final evRepo = ref.read(eventRepositoryProvider);
    final waterRepo = ref.read(waterRepositoryProvider);

    final personalTxs = await txRepo.getTransactionsForReport(
      yearMonth: monthKey,
      scope: ExpenseScope.personal,
    );
    final events = await evRepo.getEventsByMonth(monthKey);
    final waterMap = await waterRepo.getMonthWaterMap(monthKey);
    final earliestDate = await txRepo.getEarliestActivityDate();

    int totalExpense = 0;
    int totalIncome = 0;
    final itemCountMap = <String, int>{};
    final itemSumMap = <String, int>{};
    final spendDays = <String>{};

    for (final item in personalTxs) {
      if (item.transaction.type == TransactionType.expense) {
        totalExpense += item.transaction.amount;
        spendDays.add(item.transaction.date);
        final key = item.displayTitle;
        itemCountMap[key] = (itemCountMap[key] ?? 0) + 1;
        itemSumMap[key] = (itemSumMap[key] ?? 0) + item.transaction.amount;
      } else {
        totalIncome += item.transaction.amount;
      }
    }

    String? topTitle;
    int topCount = 0;
    itemCountMap.forEach((k, cnt) {
      if (cnt > topCount) {
        topCount = cnt;
        topTitle = k;
      }
    });

    // 計算零消費省錢日（從最早使用日起算至昨天為止）
    int noSpendDays = 0;
    if (earliestDate != null) {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
      for (var d = 1; d <= daysInMonth; d++) {
        final date = DateTime(month.year, month.month, d);
        if (!date.isBefore(today)) break;
        final dKey = Formatters.toDateKey(date);
        if (dKey.compareTo(earliestDate) >= 0 && !spendDays.contains(dKey)) {
          noSpendDays++;
        }
      }
    }

    final waterCups = waterMap.values.fold<int>(0, (s, c) => s + c);
    final doneTasks = events.where((e) => e.isCompleted).length;
    final net = totalIncome - totalExpense;

    final String comment;
    if (net > 1000) {
      comment = '✨ 太強了！這個月把生活費控管得超穩，可以投一點進夢想撲滿囉！';
    } else if (noSpendDays >= 3) {
      comment = '🌟 累積了 $noSpendDays 個零消費省錢日，自律滿分！';
    } else if (waterCups >= 30) {
      comment = '💧 健康喝水小達人！繼續保持每天喝水與隨手記帳的好習慣！';
    } else {
      comment = '📅 每一筆紀錄都是生活的足跡，下個月也一起加油！';
    }

    return _WrappedStats(
      topItemTitle: topTitle,
      topItemCount: topCount,
      topItemSum: topTitle != null ? (itemSumMap[topTitle] ?? 0) : 0,
      noSpendDays: noSpendDays,
      totalWaterCups: waterCups,
      completedTasks: doneTasks,
      netSaved: net,
      comment: comment,
    );
  }
}

class _WrappedTile extends StatelessWidget {
  const _WrappedTile({
    required this.emoji,
    required this.label,
    required this.value,
  });

  final String emoji;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$emoji $label',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _WrappedStats {
  const _WrappedStats({
    required this.topItemTitle,
    required this.topItemCount,
    required this.topItemSum,
    required this.noSpendDays,
    required this.totalWaterCups,
    required this.completedTasks,
    required this.netSaved,
    required this.comment,
  });

  final String? topItemTitle;
  final int topItemCount;
  final int topItemSum;
  final int noSpendDays;
  final int totalWaterCups;
  final int completedTasks;
  final int netSaved;
  final String comment;
}
