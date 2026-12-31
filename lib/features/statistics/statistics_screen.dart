import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/backup/backup_file_helper.dart';
import '../../core/constants/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../models/category_model.dart';
import '../../models/event_model.dart';
import '../../models/transaction_model.dart';
import '../../providers/app_providers.dart';
import 'monthly_wrapped_sheet.dart';

/// 頁籤 2：統計報表（支援「個人消費／公費開銷」獨立報表、月份／全部期間切換、互動圓餅圖、分類細項展開、待辦活動統計與喝水統計）
class StatisticsScreen extends ConsumerStatefulWidget {
  const StatisticsScreen({super.key});

  @override
  ConsumerState<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends ConsumerState<StatisticsScreen> {
  int? _touchedCategoryId;
  final Set<int> _expandedCategoryIds = <int>{};
  bool _exportingCsv = false;

  static String _escapeCsvCell(String raw) {
    // 防止 Excel CSV 公式注入（以 =, +, -, @ 開頭的文字前加單引號保護）
    var safe = raw;
    if (safe.isNotEmpty &&
        (safe.startsWith('=') ||
            safe.startsWith('+') ||
            safe.startsWith('-') ||
            safe.startsWith('@'))) {
      safe = "'$safe";
    }
    final escaped = safe.replaceAll('"', '""');
    return '"$escaped"';
  }

  Future<void> _exportCurrentReportCsv({
    required List<TransactionWithDetails> items,
    required ExpenseScope scope,
    required bool isAllTime,
    required DateTime reportMonth,
  }) async {
    if (_exportingCsv) return;
    if (items.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('目前區間沒有可匯出的明細')));
      return;
    }
    setState(() => _exportingCsv = true);
    try {
      final buffer = StringBuffer();
      buffer.writeln('日期,帳本,收支,分類,金額(NT\$),品項備註,關聯待辦');
      for (final item in items) {
        final tx = item.transaction;
        final row = [
          _escapeCsvCell(tx.date),
          _escapeCsvCell(tx.scope.label),
          _escapeCsvCell(tx.type.label),
          _escapeCsvCell(item.category.name),
          tx.amount.toString(),
          _escapeCsvCell(tx.itemNote),
          _escapeCsvCell(item.event?.title ?? ''),
        ].join(',');
        buffer.writeln(row);
      }
      final scopeTag = scope == ExpenseScope.personal ? 'personal' : 'public';
      final periodTag = isAllTime
          ? 'all'
          : '${reportMonth.year}${reportMonth.month.toString().padLeft(2, '0')}';
      final saved = await saveCsvToDevice(
        fileName: 'budget_${scopeTag}_$periodTag.csv',
        csvContent: buffer.toString(),
      );
      if (mounted && saved) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('已匯出 ${items.length} 筆 CSV 明細表')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('匯出 CSV 失敗：$e')));
      }
    } finally {
      if (mounted) setState(() => _exportingCsv = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(reportScopeProvider);
    final isAllTime = ref.watch(reportAllTimeProvider);
    final reportMonth = ref.watch(reportMonthProvider);
    final txAsync = ref.watch(reportTransactionsProvider);
    final waterMapAsync = ref.watch(reportMonthWaterMapProvider);
    final waterGoal = ref.watch(waterDailyGoalProvider).value ?? 4;

    return Scaffold(
      appBar: AppBar(
        title: const Text('統計報表'),
        actions: [
          IconButton(
            tooltip: '匯出 CSV 對帳表',
            onPressed: _exportingCsv
                ? null
                : () => _exportCurrentReportCsv(
                    items: txAsync.value ?? const <TransactionWithDetails>[],
                    scope: scope,
                    isAllTime: isAllTime,
                    reportMonth: reportMonth,
                  ),
            icon: _exportingCsv
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.table_view_rounded),
          ),
          TextButton.icon(
            onPressed: () => showMonthlyWrappedSheet(context, reportMonth),
            icon: const Icon(
              Icons.auto_awesome_rounded,
              size: 17,
              color: Color(0xFFF59E0B),
            ),
            label: const Text(
              '本月回顧卡',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilterChip(
              label: Text(
                isAllTime ? '全部期間' : '單月統計',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              selected: isAllTime,
              onSelected: (v) {
                ref.read(reportAllTimeProvider.notifier).setAllTime(v);
              },
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 6, 14, 32),
        children: [
          // 1. 個人消費 vs 公費開銷 雙帳本切換器
          SegmentedButton<ExpenseScope>(
            segments: const [
              ButtonSegment(
                value: ExpenseScope.personal,
                icon: Icon(Icons.person_rounded, size: 18),
                label: Text('個人帳本統計'),
              ),
              ButtonSegment(
                value: ExpenseScope.public,
                icon: Icon(Icons.groups_rounded, size: 18),
                label: Text('公費帳本統計'),
              ),
            ],
            selected: {scope},
            onSelectionChanged: (s) {
              setState(() {
                _touchedCategoryId = null;
                _expandedCategoryIds.clear();
              });
              ref.read(reportScopeProvider.notifier).setScope(s.first);
            },
          ),
          const SizedBox(height: 10),
          // 2. 月份切換器（當非「全部期間」時顯示）
          if (!isAllTime)
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left_rounded),
                      onPressed: () {
                        ref
                            .read(reportMonthProvider.notifier)
                            .setMonth(
                              DateTime(
                                reportMonth.year,
                                reportMonth.month - 1,
                                1,
                              ),
                            );
                      },
                    ),
                    Expanded(
                      child: Center(
                        child: Text(
                          '${reportMonth.year} 年 ${reportMonth.month} 月',
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimaryColor,
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.chevron_right_rounded),
                      onPressed: () {
                        ref
                            .read(reportMonthProvider.notifier)
                            .setMonth(
                              DateTime(
                                reportMonth.year,
                                reportMonth.month + 1,
                                1,
                              ),
                            );
                      },
                    ),
                  ],
                ),
              ),
            ),
          if (!isAllTime) const SizedBox(height: 12),
          // 3. 報表主體內容
          txAsync.when(
            data: (items) => _buildReportBody(
              items: items,
              scope: scope,
              isAllTime: isAllTime,
              reportMonth: reportMonth,
              waterMap: waterMapAsync.value ?? const <String, int>{},
              waterGoal: waterGoal,
            ),
            loading: () => const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (err, _) => Text('統計載入失敗：$err'),
          ),
        ],
      ),
    );
  }

  Widget _buildReportBody({
    required List<TransactionWithDetails> items,
    required ExpenseScope scope,
    required bool isAllTime,
    required DateTime reportMonth,
    required Map<String, int> waterMap,
    required int waterGoal,
  }) {
    final expenses = items
        .where((e) => e.transaction.type == TransactionType.expense)
        .toList(growable: false);
    final incomes = items
        .where((e) => e.transaction.type == TransactionType.income)
        .toList(growable: false);

    final totalExpense = expenses.fold<int>(
      0,
      (s, e) => s + e.transaction.amount,
    );
    final totalIncome = incomes.fold<int>(
      0,
      (s, e) => s + e.transaction.amount,
    );
    final netBalance = totalIncome - totalExpense;

    // 依分類彙總支出
    final byCategory = <int, _CategoryStatGroup>{};
    for (final item in expenses) {
      final catId = item.category.id!;
      final existing = byCategory[catId];
      if (existing == null) {
        byCategory[catId] = _CategoryStatGroup(
          category: item.category,
          totalAmount: item.transaction.amount,
          items: [item],
        );
      } else {
        existing.totalAmount += item.transaction.amount;
        existing.items.add(item);
      }
    }
    final categoryGroups = byCategory.values.toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    // 依待辦活動 (event_id) 彙總支出
    final byEvent = <int, _EventStatGroup>{};
    for (final item in expenses) {
      final ev = item.event;
      if (ev?.id == null) continue;
      final existing = byEvent[ev!.id!];
      if (existing == null) {
        byEvent[ev.id!] = _EventStatGroup(
          event: ev,
          totalAmount: item.transaction.amount,
          count: 1,
        );
      } else {
        existing.totalAmount += item.transaction.amount;
        existing.count += 1;
      }
    }
    final eventGroups = byEvent.values.toList()
      ..sort((a, b) => b.totalAmount.compareTo(a.totalAmount));

    // 計算喝水統計（單月模式）
    final totalWaterCups = waterMap.values.fold<int>(0, (s, c) => s + c);
    final goalReachedDays = waterMap.values.where((c) => c >= waterGoal).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // A. 總花費 / 總加錢 / 淨結餘 總覽卡
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: _MetricColumn(
                    label: scope == ExpenseScope.public ? '公費總支出' : '個人總花費',
                    value: Formatters.currency(totalExpense),
                    color: scope == ExpenseScope.public
                        ? AppColors.publicBadge
                        : AppColors.expense,
                  ),
                ),
                Container(width: 1, height: 36, color: AppColors.cardBorder),
                Expanded(
                  child: _MetricColumn(
                    label: scope == ExpenseScope.public ? '公費總入帳' : '個人總加錢',
                    value: Formatters.currency(totalIncome),
                    color: AppColors.income,
                  ),
                ),
                Container(width: 1, height: 36, color: AppColors.cardBorder),
                Expanded(
                  child: _MetricColumn(
                    label: '期間結餘',
                    value: Formatters.currency(netBalance),
                    color: netBalance < 0
                        ? AppColors.expense
                        : context.textPrimaryColor,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        // B. 分類圓餅圖與排行榜卡片
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: categoryGroups.isEmpty
                ? Padding(
                    padding: const EdgeInsets.symmetric(vertical: 28),
                    child: Column(
                      children: [
                        Icon(
                          Icons.pie_chart_outline_rounded,
                          size: 40,
                          color: AppColors.textHint.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '此期間尚無${scope.label}花費紀錄',
                          style: const TextStyle(
                            color: AppColors.textHint,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${scope.label}分類花費佔比',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        height: 190,
                        child: PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 42,
                            pieTouchData: PieTouchData(
                              touchCallback: (event, pieTouchResponse) {
                                setState(() {
                                  if (!event.isInterestedForInteractions ||
                                      pieTouchResponse?.touchedSection ==
                                          null) {
                                    _touchedCategoryId = null;
                                    return;
                                  }
                                  final idx = pieTouchResponse!
                                      .touchedSection!
                                      .touchedSectionIndex;
                                  if (idx >= 0 && idx < categoryGroups.length) {
                                    _touchedCategoryId =
                                        categoryGroups[idx].category.id;
                                  }
                                });
                              },
                            ),
                            sections: categoryGroups.map((group) {
                              final pct = totalExpense > 0
                                  ? (group.totalAmount / totalExpense * 100)
                                  : 0.0;
                              final isTouched =
                                  group.category.id == _touchedCategoryId;
                              return PieChartSectionData(
                                color: group.category.color,
                                value: group.totalAmount.toDouble(),
                                radius: isTouched ? 58 : 48,
                                title: pct >= 7
                                    ? '${pct.toStringAsFixed(0)}%'
                                    : '',
                                titleStyle: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        '點擊分類可展開查看每一筆消費細項（如搭公車、搭捷運）：',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textHint,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ...categoryGroups.map((group) {
                        final catId = group.category.id!;
                        final ratio = totalExpense > 0
                            ? group.totalAmount / totalExpense
                            : 0.0;
                        final expanded = _expandedCategoryIds.contains(catId);

                        return Column(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () {
                                setState(() {
                                  if (expanded) {
                                    _expandedCategoryIds.remove(catId);
                                  } else {
                                    _expandedCategoryIds.add(catId);
                                  }
                                });
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                  horizontal: 4,
                                ),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor: group.category.color
                                              .withValues(alpha: 0.16),
                                          child: Icon(
                                            group.category.iconData,
                                            size: 17,
                                            color: group.category.color,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            '${group.category.name}（${group.items.length}筆）',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        Text(
                                          '${(ratio * 100).toStringAsFixed(1)}%',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Text(
                                          Formatters.currency(
                                            group.totalAmount,
                                          ),
                                          style: const TextStyle(
                                            fontSize: 14.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        Icon(
                                          expanded
                                              ? Icons.expand_less_rounded
                                              : Icons.expand_more_rounded,
                                          size: 20,
                                          color: AppColors.textHint,
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(4),
                                      child: LinearProgressIndicator(
                                        value: ratio,
                                        minHeight: 6,
                                        backgroundColor: context.subtleBg,
                                        color: group.category.color,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (expanded)
                              Container(
                                margin: const EdgeInsets.only(
                                  bottom: 8,
                                  top: 2,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: context.subtleBg,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Column(
                                  children: group.items.map((txItem) {
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              txItem.displayTitle,
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                          Text(
                                            txItem.transaction.date,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Text(
                                            '-${Formatters.currency(txItem.transaction.amount)}',
                                            style: const TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                              ),
                          ],
                        );
                      }),
                    ],
                  ),
          ),
        ),
        // C. 待辦活動關聯花費排行（若有綁定待辦的花費則呈現）
        if (eventGroups.isNotEmpty) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '待辦／活動關聯花費彙總',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  ...eventGroups.map((eg) {
                    return ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 14,
                        backgroundColor: eg.event.color.withValues(alpha: 0.16),
                        child: Icon(
                          Icons.link_rounded,
                          size: 16,
                          color: eg.event.color,
                        ),
                      ),
                      title: Text(
                        eg.event.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text('${eg.event.date} · 共 ${eg.count} 筆'),
                      trailing: Text(
                        Formatters.currency(eg.totalAmount),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
        ],
        // D. 單月喝水統計卡（在個人帳本且單月檢視時呈現）
        if (!isAllTime && scope == ExpenseScope.personal) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0EA5E9).withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.water_drop_rounded,
                      color: Color(0xFF0EA5E9),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${reportMonth.month} 月喝水紀錄統計',
                          style: TextStyle(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w800,
                            color: context.textPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '累計共喝 $totalWaterCups 杯 ｜ 達標（≥$waterGoal杯）共 $goalReachedDays 天',
                          style: TextStyle(
                            fontSize: 12.5,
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
          ),
        ],
      ],
    );
  }
}

class _MetricColumn extends StatelessWidget {
  const _MetricColumn({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

class _CategoryStatGroup {
  _CategoryStatGroup({
    required this.category,
    required this.totalAmount,
    required this.items,
  });

  final CategoryModel category;
  int totalAmount;
  final List<TransactionWithDetails> items;
}

class _EventStatGroup {
  _EventStatGroup({
    required this.event,
    required this.totalAmount,
    required this.count,
  });

  final EventModel event;
  int totalAmount;
  int count;
}
