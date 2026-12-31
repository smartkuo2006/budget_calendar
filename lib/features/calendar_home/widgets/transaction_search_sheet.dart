import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';
import 'transaction_entry_sheet.dart';

/// 帳目關鍵字搜尋面板：輸入「捷運」、「剪頭髮」等關鍵字，即時列出所有歷史紀錄與累計花費
Future<void> showTransactionSearchSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _TransactionSearchSheetContent(),
  );
}

class _TransactionSearchSheetContent extends ConsumerStatefulWidget {
  const _TransactionSearchSheetContent();

  @override
  ConsumerState<_TransactionSearchSheetContent> createState() =>
      _TransactionSearchSheetContentState();
}

class _TransactionSearchSheetContentState
    extends ConsumerState<_TransactionSearchSheetContent> {
  final TextEditingController _searchCtrl = TextEditingController();
  ExpenseScope? _scopeFilter; // null = 全部
  List<TransactionWithDetails> _results = const [];
  bool _searching = false;
  Timer? _debounceTimer;
  int _searchToken = 0;

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _scheduleSearch() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 180), _runSearch);
  }

  Future<void> _runSearch() async {
    final kw = _searchCtrl.text.trim();
    final token = ++_searchToken;
    if (kw.isEmpty) {
      setState(() {
        _results = const [];
        _searching = false;
      });
      return;
    }
    setState(() => _searching = true);
    try {
      final rows = await ref
          .read(transactionRepositoryProvider)
          .searchTransactions(kw, scope: _scopeFilter);
      if (mounted && token == _searchToken) {
        setState(() => _results = rows);
      }
    } finally {
      if (mounted && token == _searchToken) setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // 當帳目有異動時自動重跑一次搜尋以更新列表
    ref.listen<int>(dataRevisionProvider, (_, _) => _runSearch());

    final totalSpent = _results
        .where((e) => e.transaction.type == TransactionType.expense)
        .fold<int>(0, (s, e) => s + e.transaction.amount);
    final totalIncome = _results
        .where((e) => e.transaction.type == TransactionType.income)
        .fold<int>(0, (s, e) => s + e.transaction.amount);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: Column(
            children: [
              const SizedBox(height: 12),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: TextField(
                  controller: _searchCtrl,
                  autofocus: true,
                  textInputAction: TextInputAction.search,
                  onChanged: (_) => _scheduleSearch(),
                  onSubmitted: (_) => _runSearch(),
                  style: TextStyle(color: context.textPrimaryColor),
                  decoration: InputDecoration(
                    hintText: '輸入關鍵字搜尋（如：捷運、公車、剪頭髮）',
                    hintStyle: TextStyle(
                      fontSize: 13.5,
                      color: context.textHintColor,
                    ),
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _searchCtrl.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              _runSearch();
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: context.subtleBg,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
              // 範圍篩選 Chips（全部 ／ 個人 ／ 公費）
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('全部', style: TextStyle(fontSize: 12)),
                      selected: _scopeFilter == null,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        setState(() => _scopeFilter = null);
                        _runSearch();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('僅看個人', style: TextStyle(fontSize: 12)),
                      selected: _scopeFilter == ExpenseScope.personal,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        setState(() => _scopeFilter = ExpenseScope.personal);
                        _runSearch();
                      },
                    ),
                    const SizedBox(width: 8),
                    ChoiceChip(
                      label: const Text('僅看公費', style: TextStyle(fontSize: 12)),
                      selected: _scopeFilter == ExpenseScope.public,
                      visualDensity: VisualDensity.compact,
                      onSelected: (_) {
                        setState(() => _scopeFilter = ExpenseScope.public);
                        _runSearch();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              if (_searchCtrl.text.trim().isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: context.subtleBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Wrap(
                      spacing: 14,
                      runSpacing: 4,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        Text(
                          '找到 ${_results.length} 筆相關紀錄',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: context.textSecondaryColor,
                          ),
                        ),
                        Text(
                          totalIncome > 0 && totalSpent == 0
                              ? '累計加錢 +${Formatters.currency(totalIncome)}'
                              : '累計花費 ${Formatters.currency(totalSpent)}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: totalIncome > 0 && totalSpent == 0
                                ? AppColors.income
                                : AppColors.expense,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: 8),
              Expanded(
                child: _searching
                    ? const Center(child: CircularProgressIndicator())
                    : _searchCtrl.text.trim().isEmpty
                    ? Center(
                        child: Text(
                          '輸入消費名稱、分類或待辦關鍵字即可查詢歷史花費',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.textHintColor,
                          ),
                        ),
                      )
                    : _results.isEmpty
                    ? Center(
                        child: Text(
                          '找不到包含「${_searchCtrl.text.trim()}」的紀錄',
                          style: TextStyle(
                            fontSize: 13,
                            color: context.textHintColor,
                          ),
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                        itemCount: _results.length,
                        separatorBuilder: (_, _) =>
                            Divider(height: 12, color: context.borderColor),
                        itemBuilder: (context, index) {
                          final item = _results[index];
                          final tx = item.transaction;
                          final isIncome = tx.type == TransactionType.income;
                          final isPublic = tx.scope == ExpenseScope.public;

                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: CircleAvatar(
                              backgroundColor: item.category.color.withValues(
                                alpha: 0.16,
                              ),
                              child: Icon(
                                item.category.iconData,
                                size: 19,
                                color: item.category.color,
                              ),
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.displayTitle,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: context.textPrimaryColor,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isPublic) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.publicBadge.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      '公費',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.publicBadge,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              '${tx.date} · ${item.category.name}',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondaryColor,
                              ),
                            ),
                            trailing: Text(
                              '${isIncome ? '+' : '-'}${Formatters.currency(tx.amount)}',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: isIncome
                                    ? AppColors.income
                                    : (isPublic
                                          ? AppColors.publicBadge
                                          : context.textPrimaryColor),
                              ),
                            ),
                            onTap: () {
                              Navigator.of(context).pop();
                              final targetDate = Formatters.parseDateKey(
                                tx.date,
                              );
                              ref
                                  .read(focusedMonthProvider.notifier)
                                  .setMonth(targetDate);
                              ref
                                  .read(selectedDateProvider.notifier)
                                  .selectDate(targetDate);
                              showTransactionEntrySheet(context, existing: tx);
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
