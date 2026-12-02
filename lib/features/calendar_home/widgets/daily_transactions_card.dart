import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/backup/receipt_image_helper.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/transaction_model.dart';
import '../../../providers/app_providers.dart';
import 'transaction_entry_sheet.dart';

/// 當日收支明細卡片清單（v1.1 升級版）：
/// - 支援「往左滑開」直接點「再記一筆（複製到今天）」或「刪除」
/// - 支援「長按帳目」快速彈出複製／編輯／刪除選單
/// - 若檢視未來日期，清楚提示「僅限今天當天記帳」
class DailyTransactionsCard extends ConsumerWidget {
  const DailyTransactionsCard({super.key});

  Future<void> _cloneTransactionToToday(
    BuildContext context,
    WidgetRef ref,
    TransactionWithDetails item,
  ) async {
    HapticFeedback.mediumImpact();
    final today = DateTime.now();
    final todayKey = Formatters.toDateKey(today);
    final src = item.transaction;

    await ref
        .read(transactionRepositoryProvider)
        .insertTransaction(
          TransactionModel(
            amount: src.amount,
            type: src.type,
            scope: src.scope,
            categoryId: src.categoryId,
            // 若原帳目就在今天，保留關聯待辦；若從過去日期複製到今天，不綁舊日期的待辦
            eventId: src.date == todayKey ? src.eventId : null,
            itemNote: src.itemNote,
            date: todayKey,
            createdAt: today.toIso8601String(),
          ),
        );
    ref.read(focusedMonthProvider.notifier).setMonth(today);
    ref.read(selectedDateProvider.notifier).selectDate(today);
    ref.read(dataRevisionProvider.notifier).notifyChanged();

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            '已在今天再記一筆「${item.displayTitle} ${Formatters.currency(src.amount)}」！',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _deleteTransaction(
    BuildContext context,
    WidgetRef ref,
    TransactionWithDetails item,
  ) async {
    if (item.transaction.id == null) return;
    HapticFeedback.mediumImpact();
    await ref
        .read(transactionRepositoryProvider)
        .deleteTransaction(item.transaction.id!);
    ref.read(dataRevisionProvider.notifier).notifyChanged();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('已刪除「${item.displayTitle}」'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _showQuickActionMenu(
    BuildContext context,
    WidgetRef ref,
    TransactionWithDetails item,
  ) async {
    HapticFeedback.selectionClick();
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 8),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.copy_rounded,
                  color: AppColors.primary,
                ),
                title: const Text(
                  '再記一筆一樣的（記在今天）',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${item.displayTitle} · ${Formatters.currency(item.transaction.amount)}',
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _cloneTransactionToToday(context, ref, item);
                },
              ),
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text(
                  '編輯此筆帳目',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  showTransactionEntrySheet(
                    context,
                    existing: item.transaction,
                  );
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.expense,
                ),
                title: const Text(
                  '刪除此筆帳目',
                  style: TextStyle(
                    color: AppColors.expense,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _deleteTransaction(context, ref, item);
                },
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final isFutureDate = selectedDate.isAfter(today);
    final txListAsync = ref.watch(selectedDateTransactionsProvider);
    final hidePersonal = ref.watch(hidePersonalAmountsProvider).value ?? false;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.receipt_long_rounded,
                    size: 18,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '當日收支明細',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      Text(
                        '往左滑或長按可「再記一筆」或「刪除」',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: context.textHintColor,
                        ),
                      ),
                    ],
                  ),
                ),
                txListAsync.maybeWhen(
                  data: (list) {
                    final personalSum = list
                        .where(
                          (e) =>
                              e.transaction.type == TransactionType.expense &&
                              e.transaction.scope == ExpenseScope.personal,
                        )
                        .fold<int>(0, (s, e) => s + e.transaction.amount);
                    if (personalSum == 0) return const SizedBox.shrink();
                    return Text(
                      hidePersonal
                          ? '個人小計 -\$ •••'
                          : '個人小計 -${Formatters.currency(personalSum)}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: context.textSecondaryColor,
                      ),
                    );
                  },
                  orElse: () => const SizedBox.shrink(),
                ),
              ],
            ),
            const SizedBox(height: 10),
            txListAsync.when(
              data: (items) {
                if (items.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            isFutureDate
                                ? Icons.event_busy_rounded
                                : Icons.inbox_rounded,
                            size: 30,
                            color: context.textHintColor.withValues(alpha: 0.6),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            isFutureDate ? '未來日期不可預先記帳（僅限今天當天記帳）' : '這天沒有記帳紀錄',
                            style: TextStyle(
                              fontSize: 12,
                              color: context.textHintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      Divider(height: 14, color: context.borderColor),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return _SwipeableTransactionTile(
                      key: ValueKey('tx_${item.transaction.id}'),
                      item: item,
                      hidePersonal: hidePersonal,
                      onTap: () => showTransactionEntrySheet(
                        context,
                        existing: item.transaction,
                      ),
                      onLongPress: () =>
                          _showQuickActionMenu(context, ref, item),
                      onClone: () =>
                          _cloneTransactionToToday(context, ref, item),
                      onDelete: () => _deleteTransaction(context, ref, item),
                    );
                  },
                );
              },
              loading: () => const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              error: (err, _) => Text('讀取帳目失敗：$err'),
            ),
          ],
        ),
      ),
    );
  }
}

/// 支援往左滑動展開「再記一筆」與「刪除」雙動作鈕的單列元件
class _SwipeableTransactionTile extends StatefulWidget {
  const _SwipeableTransactionTile({
    super.key,
    required this.item,
    required this.hidePersonal,
    required this.onTap,
    required this.onLongPress,
    required this.onClone,
    required this.onDelete,
  });

  final TransactionWithDetails item;
  final bool hidePersonal;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onClone;
  final VoidCallback onDelete;

  @override
  State<_SwipeableTransactionTile> createState() =>
      _SwipeableTransactionTileState();
}

class _SwipeableTransactionTileState extends State<_SwipeableTransactionTile> {
  static const double _maxRevealWidth = 136;
  double _dragOffset = 0;

  void _closeActions() {
    if (_dragOffset != 0) {
      setState(() => _dragOffset = 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final tx = item.transaction;
    final isIncome = tx.type == TransactionType.income;
    final isPublic = tx.scope == ExpenseScope.public;

    final amountPrefix = isIncome ? '+' : '-';
    final amountColor = isIncome
        ? AppColors.income
        : (isPublic ? AppColors.publicBadge : context.textPrimaryColor);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          // 底層右側動作區：再記一筆 ＋ 刪除
          SizedBox(
            width: _maxRevealWidth,
            height: 48,
            child: Row(
              children: [
                Expanded(
                  child: Material(
                    color: AppColors.primary,
                    borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(10),
                    ),
                    child: InkWell(
                      onTap: () {
                        _closeActions();
                        widget.onClone();
                      },
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.copy_rounded,
                            size: 16,
                            color: Colors.white,
                          ),
                          SizedBox(height: 1),
                          Text(
                            '再記一筆',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Material(
                    color: AppColors.expense,
                    borderRadius: const BorderRadius.horizontal(
                      right: Radius.circular(10),
                    ),
                    child: InkWell(
                      onTap: () {
                        _closeActions();
                        widget.onDelete();
                      },
                      child: const Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            size: 17,
                            color: Colors.white,
                          ),
                          SizedBox(height: 1),
                          Text(
                            '刪除',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 前景帳目卡片（支援左滑拉開、點一下編輯／收回、長按選單）
          GestureDetector(
            onHorizontalDragUpdate: (details) {
              setState(() {
                _dragOffset = (_dragOffset + details.delta.dx).clamp(
                  -_maxRevealWidth,
                  0.0,
                );
              });
            },
            onHorizontalDragEnd: (details) {
              final velocity = details.primaryVelocity ?? 0;
              setState(() {
                if (velocity < -250 || _dragOffset < -_maxRevealWidth / 2) {
                  _dragOffset = -_maxRevealWidth;
                } else {
                  _dragOffset = 0;
                }
              });
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              curve: Curves.easeOutCubic,
              transform: Matrix4.translationValues(_dragOffset, 0, 0),
              color: context.cardBg,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  if (_dragOffset < -10) {
                    _closeActions();
                  } else {
                    widget.onTap();
                  }
                },
                onLongPress: widget.onLongPress,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 19,
                        backgroundColor: item.category.color.withValues(
                          alpha: 0.16,
                        ),
                        child: Icon(
                          item.category.iconData,
                          size: 19,
                          color: item.category.color,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.displayTitle,
                                    style: TextStyle(
                                      fontSize: 14.5,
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
                                      vertical: 1.5,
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
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.publicBadge,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  item.category.name,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: context.textSecondaryColor,
                                  ),
                                ),
                                if (item.event != null)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: item.event!.color.withValues(
                                        alpha: 0.16,
                                      ),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      '🔗 ${item.event!.title}',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w600,
                                        color: context.textPrimaryColor,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (tx.hasReceipt)
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          tooltip: '查看收據照片',
                          icon: const Icon(
                            Icons.photo_camera_back_rounded,
                            size: 19,
                            color: AppColors.income,
                          ),
                          onPressed: () => _showReceiptDialog(
                            context,
                            tx.receiptPath!,
                            item.displayTitle,
                          ),
                        ),
                      const SizedBox(width: 8),
                      Text(
                        (!isPublic && widget.hidePersonal)
                            ? '\$ •••'
                            : '$amountPrefix${Formatters.currency(tx.amount)}',
                        style: TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800,
                          color: amountColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showReceiptDialog(
    BuildContext context,
    String receiptPath,
    String title,
  ) {
    showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: ctx.cardBg,
        insetPadding: const EdgeInsets.all(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Icon(Icons.receipt_rounded, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$title — 收據照片（可雙指縮放）',
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(ctx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(ctx).size.height * 0.65,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: InteractiveViewer(
                    minScale: 0.8,
                    maxScale: 4.0,
                    child: buildReceiptImageWidget(receiptPath),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
