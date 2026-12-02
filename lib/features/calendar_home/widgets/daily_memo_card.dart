import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/category_model.dart';
import '../../../models/event_model.dart';
import '../../../providers/app_providers.dart';
import 'transaction_entry_sheet.dart';

/// 今日待辦清單卡片：直接在卡片上打字新增今天要做什麼事，做完直接打勾劃掉／一鍵清除已完成
class DailyMemoCard extends ConsumerStatefulWidget {
  const DailyMemoCard({super.key});

  @override
  ConsumerState<DailyMemoCard> createState() => _DailyMemoCardState();
}

class _DailyMemoCardState extends ConsumerState<DailyMemoCard> {
  final TextEditingController _quickInputCtrl = TextEditingController();

  @override
  void dispose() {
    _quickInputCtrl.dispose();
    super.dispose();
  }

  Future<void> _submitQuickTask(String dateKey) async {
    final text = _quickInputCtrl.text.trim();
    if (text.isEmpty) return;

    _quickInputCtrl.clear();
    await ref
        .read(eventRepositoryProvider)
        .insertEvent(
          EventModel(
            date: dateKey,
            title: text,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
    ref.read(dataRevisionProvider.notifier).notifyChanged();
  }

  Future<void> _toggleTask(EventModel item, bool completed) async {
    await ref
        .read(eventRepositoryProvider)
        .toggleEventCompleted(item.id!, completed);
    ref.read(dataRevisionProvider.notifier).notifyChanged();
  }

  Future<void> _deleteTask(int id) async {
    await ref.read(eventRepositoryProvider).deleteEvent(id);
    ref.read(dataRevisionProvider.notifier).notifyChanged();
  }

  Future<void> _clearCompleted(List<EventModel> completedItems) async {
    final repo = ref.read(eventRepositoryProvider);
    for (final item in completedItems) {
      if (item.id != null) {
        await repo.deleteEvent(item.id!);
      }
    }
    ref.read(dataRevisionProvider.notifier).notifyChanged();
  }

  @override
  Widget build(BuildContext context) {
    final selectedDate = ref.watch(selectedDateProvider);
    final dateKey = Formatters.toDateKey(selectedDate);
    final eventsAsync = ref.watch(selectedDateEventsProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 標題列 ＋ 完成進度與「清除已打勾」按鈕
            eventsAsync.maybeWhen(
              data: (events) {
                final completedItems = events
                    .where((e) => e.isCompleted)
                    .toList(growable: false);
                return Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.memoDot.withValues(alpha: 0.14),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.checklist_rounded,
                        size: 18,
                        color: AppColors.memoDot,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Row(
                        children: [
                          Text(
                            '今日待辦事項',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          if (events.isNotEmpty) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: context.subtleBg,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                '${completedItems.length}/${events.length} 完成',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: context.textSecondaryColor,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    if (completedItems.isNotEmpty)
                      TextButton(
                        onPressed: () => _clearCompleted(completedItems),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          foregroundColor: AppColors.textSecondary,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                        child: const Text(
                          '清除已打勾',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                );
              },
              orElse: () => const Text(
                '今日待辦事項',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 10),
            // 直接在卡片上打字新增今天要做什麼事！
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _quickInputCtrl,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submitQuickTask(dateKey),
                    style: TextStyle(
                      fontSize: 13.5,
                      color: context.textPrimaryColor,
                    ),
                    decoration: InputDecoration(
                      hintText: '直接打上今天要做什麼事…（按 Enter 新增）',
                      hintStyle: TextStyle(
                        fontSize: 12.5,
                        color: context.textHintColor,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      filled: true,
                      fillColor: context.subtleBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  onPressed: () => _submitQuickTask(dateKey),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.add_rounded, size: 20),
                  tooltip: '加入待辦',
                ),
              ],
            ),
            // 待辦清單（可打勾劃掉、點文字看關聯花費、點 × 直接刪除）
            eventsAsync.when(
              data: (events) {
                if (events.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.only(top: 10, bottom: 2),
                    child: Text(
                      '今天還沒有待辦事項，直接在上方輸入框打字就能馬上列出來！',
                      style: TextStyle(fontSize: 12, color: AppColors.textHint),
                    ),
                  );
                }

                return Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Column(
                    children: events.map((ev) {
                      final done = ev.isCompleted;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 6),
                        decoration: BoxDecoration(
                          color: done
                              ? context.subtleBg.withValues(alpha: 0.6)
                              : context.subtleBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              value: done,
                              activeColor: AppColors.income,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(5),
                              ),
                              onChanged: (val) => _toggleTask(ev, val ?? !done),
                            ),
                            Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () => _toggleTask(ev, !done),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                  ),
                                  child: Text(
                                    ev.title,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: done
                                          ? FontWeight.w500
                                          : FontWeight.w700,
                                      color: done
                                          ? context.textHintColor
                                          : context.textPrimaryColor,
                                      decoration: done
                                          ? TextDecoration.lineThrough
                                          : null,
                                      decorationColor: context.textHintColor,
                                      decorationThickness: 2,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: '查看關聯花費或備註',
                              icon: const Icon(
                                Icons.attach_money_rounded,
                                size: 18,
                                color: AppColors.textSecondary,
                              ),
                              onPressed: () =>
                                  _showMemoDetailSheet(context, ev),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              tooltip: '刪除此項',
                              icon: const Icon(
                                Icons.close_rounded,
                                size: 18,
                                color: AppColors.textHint,
                              ),
                              onPressed: () => _deleteTask(ev.id!),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
              loading: () => const Padding(
                padding: EdgeInsets.all(8),
                child: SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
              error: (err, _) => Text('載入待辦錯誤：$err'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showMemoDetailSheet(
    BuildContext context,
    EventModel event,
  ) async {
    final boundList = await ref
        .read(transactionRepositoryProvider)
        .getTransactionsByEventId(event.id!);
    if (!context.mounted) return;

    final totalSpent = boundList
        .where((e) => e.transaction.type == TransactionType.expense)
        .fold<int>(0, (sum, e) => sum + e.transaction.amount);

    final isEventToday = event.date == Formatters.toDateKey(DateTime.now());

    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.cardBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      event.isCompleted
                          ? Icons.check_circle_rounded
                          : Icons.radio_button_unchecked_rounded,
                      color: event.isCompleted
                          ? AppColors.income
                          : AppColors.memoDot,
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        event.title,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '這件事關聯的花費（共 ${boundList.length} 筆）',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    Text(
                      '小計 ${Formatters.currency(totalSpent)}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: AppColors.expense,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (boundList.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      '尚未綁定任何花費到這項待辦。',
                      style: TextStyle(fontSize: 12, color: AppColors.textHint),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 220),
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: boundList.length,
                      itemBuilder: (context, idx) {
                        final item = boundList[idx];
                        return ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            radius: 15,
                            backgroundColor: item.category.color.withValues(
                              alpha: 0.15,
                            ),
                            child: Icon(
                              item.category.iconData,
                              size: 16,
                              color: item.category.color,
                            ),
                          ),
                          title: Text(item.displayTitle),
                          subtitle: Text(item.transaction.date),
                          trailing: Text(
                            '-${Formatters.currency(item.transaction.amount)}',
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 10),
                if (isEventToday)
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonalIcon(
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        showTransactionEntrySheet(
                          context,
                          preselectedEventId: event.id,
                        );
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('為這件事記一筆花費'),
                    ),
                  )
                else
                  Center(
                    child: Text(
                      '僅限今天當天的待辦可新增記帳明細',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.textHintColor,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
