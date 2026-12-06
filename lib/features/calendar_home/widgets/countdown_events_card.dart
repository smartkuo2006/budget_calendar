import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/extra_feature_models.dart';
import '../../../providers/app_providers.dart';

/// 首頁「重要事件倒數日」卡片：橫向展示期末考、演唱會、搶票、出國等倒數天數
class CountdownEventsCard extends ConsumerWidget {
  const CountdownEventsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countdowns =
        ref.watch(countdownEventsProvider).value ??
        const <CountdownEventModel>[];
    final now = DateTime.now();

    if (countdowns.isEmpty) {
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showCountdownEventsSheet(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.hourglass_top_rounded,
                    size: 19,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '重要事件倒數日',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                      Text(
                        '新增期末考、演唱會、搶票或日本行倒數',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.add_circle_outline_rounded,
                  size: 20,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.hourglass_top_rounded,
                  size: 17,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(width: 6),
                Text(
                  '重要事件倒數日',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                const Spacer(),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => showCountdownEventsSheet(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    child: Text(
                      '管理 / 新增',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: countdowns.length,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final item = countdowns[index];
                  final days = item.daysRemainingFrom(now);
                  final isPast = days < 0;
                  final targetDt = Formatters.parseDateKey(item.targetDate);
                  final dateLabel = DateFormat('M/d').format(targetDt);

                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => showCountdownEventsSheet(context),
                    child: Container(
                      width: 152,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: item.color.withValues(
                          alpha: isPast ? 0.06 : 0.11,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: item.color.withValues(
                            alpha: isPast ? 0.22 : 0.42,
                          ),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(item.icon, size: 15, color: item.color),
                              const SizedBox(width: 5),
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w800,
                                    color: context.textPrimaryColor,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  item.statusLabel(now),
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w900,
                                    color: isPast
                                        ? context.textSecondaryColor
                                        : item.color,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                dateLabel,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: context.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 開啟「重要事件倒數日」完整管理與新增彈窗
Future<void> showCountdownEventsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => const _CountdownEventsSheet(),
  );
}

class _CountdownEventsSheet extends ConsumerWidget {
  const _CountdownEventsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final countdowns =
        ref.watch(countdownEventsProvider).value ??
        const <CountdownEventModel>[];
    final now = DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: context.borderColor,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Icon(
                Icons.hourglass_top_rounded,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Text(
                '重要事件倒數日',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor,
                ),
              ),
              const Spacer(),
              FilledButton.icon(
                onPressed: () => _openEditorDialog(context, ref),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  '新增倒數',
                  style: TextStyle(fontWeight: FontWeight.w800),
                ),
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (countdowns.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: context.subtleBg,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 36,
                    color: context.textHintColor,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '還沒有設定倒數日，點右上角「新增倒數」記下期待的日子吧！',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            )
          else
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 360),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: countdowns.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = countdowns[index];
                  final days = item.daysRemainingFrom(now);
                  final isPast = days < 0;

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: context.subtleBg,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: item.color.withValues(alpha: 0.32),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: item.color.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: Icon(item.icon, color: item.color, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: context.textPrimaryColor,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '目標日期：${item.targetDate}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: context.textSecondaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: item.color.withValues(
                              alpha: isPast ? 0.08 : 0.15,
                            ),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            item.statusLabel(now),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: isPast
                                  ? context.textSecondaryColor
                                  : item.color,
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: '編輯',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () =>
                              _openEditorDialog(context, ref, editing: item),
                        ),
                        IconButton(
                          tooltip: '刪除',
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: AppColors.expense,
                          ),
                          onPressed: () async {
                            if (item.id == null) return;
                            await ref
                                .read(extraFeaturesRepositoryProvider)
                                .deleteCountdown(item.id!);
                            ref
                                .read(dataRevisionProvider.notifier)
                                .notifyChanged();
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _openEditorDialog(
    BuildContext context,
    WidgetRef ref, {
    CountdownEventModel? editing,
  }) async {
    final titleCtrl = TextEditingController(text: editing?.title ?? '');
    var selectedDate = editing != null
        ? Formatters.parseDateKey(editing.targetDate)
        : DateTime.now().add(const Duration(days: 14));
    var selectedColor =
        editing?.colorHex ?? CountdownEventModel.colorPresets.first;
    var selectedIcon = editing?.iconKey ?? 'event';

    const quickPresets = [
      (title: '期末考', icon: 'school', color: '#4A90E2'),
      (title: '演唱會 / Live', icon: 'music', color: '#EC407A'),
      (title: '搶票日', icon: 'ticket', color: '#8B5CF6'),
      (title: '日本行', icon: 'flight', color: '#F59E0B'),
      (title: '動漫展', icon: 'star', color: '#10B981'),
      (title: '社團成發', icon: 'favorite', color: '#EF4444'),
    ];

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (dialogCtx, setDialogState) {
            return AlertDialog(
              title: Text(
                editing == null ? '新增重要事件倒數' : '編輯倒數事件',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (editing == null) ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final preset in quickPresets)
                            ActionChip(
                              visualDensity: VisualDensity.compact,
                              label: Text(
                                preset.title,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  titleCtrl.text = preset.title;
                                  selectedIcon = preset.icon;
                                  selectedColor = preset.color;
                                });
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                    ],
                    TextField(
                      controller: titleCtrl,
                      decoration: const InputDecoration(
                        labelText: '事件名稱',
                        hintText: '例：期末考、日本行、Live 搶票',
                      ),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.calendar_today_rounded),
                      title: const Text(
                        '目標日期',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(Formatters.toDateKey(selectedDate)),
                      trailing: TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: dialogCtx,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020, 1, 1),
                            lastDate: DateTime(2035, 12, 31),
                            locale: const Locale('zh', 'TW'),
                          );
                          if (picked != null) {
                            setDialogState(() => selectedDate = picked);
                          }
                        },
                        child: const Text('選擇日期'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '選擇圖示',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: dialogCtx.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final opt in CountdownEventModel.iconOptions)
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            selected: selectedIcon == opt.key,
                            avatar: Icon(opt.icon, size: 16),
                            label: Text(
                              opt.label,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                            onSelected: (_) =>
                                setDialogState(() => selectedIcon = opt.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '選擇代表色',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: dialogCtx.textSecondaryColor,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final hex in CountdownEventModel.colorPresets)
                          GestureDetector(
                            onTap: () =>
                                setDialogState(() => selectedColor = hex),
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: BoxDecoration(
                                color: AppColors.fromHex(hex),
                                shape: BoxShape.circle,
                                border: selectedColor == hex
                                    ? Border.all(
                                        color: dialogCtx.textPrimaryColor,
                                        width: 2.5,
                                      )
                                    : null,
                              ),
                              child: selectedColor == hex
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 16,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(false),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () {
                    if (titleCtrl.text.trim().isEmpty) return;
                    Navigator.of(dialogCtx).pop(true);
                  },
                  child: Text(editing == null ? '新增' : '儲存'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed == true) {
      final repo = ref.read(extraFeaturesRepositoryProvider);
      final title = titleCtrl.text.trim();
      final dateKey = Formatters.toDateKey(selectedDate);
      if (editing == null) {
        await repo.insertCountdown(
          CountdownEventModel(
            title: title,
            targetDate: dateKey,
            colorHex: selectedColor,
            iconKey: selectedIcon,
            createdAt: DateTime.now().toIso8601String(),
          ),
        );
      } else {
        await repo.updateCountdown(
          editing.copyWith(
            title: title,
            targetDate: dateKey,
            colorHex: selectedColor,
            iconKey: selectedIcon,
          ),
        );
      }
      ref.read(dataRevisionProvider.notifier).notifyChanged();
    }
    titleCtrl.dispose();
  }
}
