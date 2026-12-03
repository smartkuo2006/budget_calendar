import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:table_calendar/table_calendar.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/foreign_and_fortune_models.dart';
import '../../../providers/app_providers.dart';

/// 首頁「每日御神籤（Omikuji）運勢卡片」：每天限抽一次，附搖籤筒動畫與推角幸運搭檔
class DailyFortuneCard extends ConsumerWidget {
  const DailyFortuneCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedDate = ref.watch(selectedDateProvider);
    final fortuneAsync = ref.watch(selectedDateFortuneProvider);
    final fortune = fortuneAsync.value;
    final isToday = isSameDay(selectedDate, DateTime.now());

    if (fortune != null) {
      return Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => showDailyFortuneSheet(
            context,
            fortune: fortune,
            date: selectedDate,
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: fortune.rankColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: fortune.rankColor.withValues(alpha: 0.45),
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    fortune.rank,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: fortune.rankColor,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            '今日運勢御神籤',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: context.textPrimaryColor,
                            ),
                          ),
                          const SizedBox(width: 8),
                          for (var s = 0; s < 5; s++)
                            Icon(
                              s < fortune.wealthStars
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 13,
                              color: const Color(0xFFF59E0B),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        fortune.wealthAdvice,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondaryColor,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: fortune.luckyColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '幸運搭檔：${fortune.luckyCharacter}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: fortune.luckyColor,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: context.textSecondaryColor,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (!isToday) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
          child: Row(
            children: [
              Icon(
                Icons.temple_buddhist_rounded,
                size: 18,
                color: context.textHintColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '當天未抽運勢籤，切換回今天即可免費抽每日御神籤',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.textSecondaryColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final accentColor = Theme.of(context).colorScheme.primary;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFEF4444).withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.temple_buddhist_rounded,
                color: Color(0xFFEF4444),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '每日御神籤・今日運勢',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: context.textPrimaryColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '搖一搖抽今日財運與《Our Notes》幸運搭檔！',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            FilledButton(
              onPressed: () => showDailyFortuneSheet(
                context,
                fortune: null,
                date: selectedDate,
              ),
              style: FilledButton.styleFrom(
                backgroundColor: accentColor,
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
              child: const Text(
                '抽今日運勢',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 開啟每日運勢抽籤動畫／神籤結果檢視底部彈窗
Future<void> showDailyFortuneSheet(
  BuildContext context, {
  DailyFortuneModel? fortune,
  required DateTime date,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _DailyFortuneSheet(initialFortune: fortune, date: date),
  );
}

class _DailyFortuneSheet extends ConsumerStatefulWidget {
  const _DailyFortuneSheet({required this.initialFortune, required this.date});

  final DailyFortuneModel? initialFortune;
  final DateTime date;

  @override
  ConsumerState<_DailyFortuneSheet> createState() => _DailyFortuneSheetState();
}

class _DailyFortuneSheetState extends ConsumerState<_DailyFortuneSheet>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shakeController;
  DailyFortuneModel? _fortune;
  bool _drawing = false;

  @override
  void initState() {
    super.initState();
    _fortune = widget.initialFortune;
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 750),
    );
    if (_fortune == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startDraw();
      });
    }
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  Future<void> _startDraw() async {
    if (_drawing) return;
    setState(() => _drawing = true);
    await _shakeController.forward(from: 0);
    final dateKey = Formatters.toDateKey(widget.date);
    final drawn = await ref
        .read(fortuneRepositoryProvider)
        .drawAndSaveFortune(dateKey);
    if (!mounted) return;
    ref.read(dataRevisionProvider.notifier).notifyChanged();
    setState(() {
      _fortune = drawn;
      _drawing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final fortune = _fortune;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: fortune == null
          ? Column(
              mainAxisSize: MainAxisSize.min,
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
                const SizedBox(height: 28),
                AnimatedBuilder(
                  animation: _shakeController,
                  builder: (_, child) {
                    final angle = sin(_shakeController.value * pi * 6) * 0.24;
                    return Transform.rotate(angle: angle, child: child);
                  },
                  child: Container(
                    width: 84,
                    height: 112,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFD97706), Color(0xFF92400E)],
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.temple_buddhist_rounded,
                          color: Color(0xFFFEF3C7),
                          size: 36,
                        ),
                        SizedBox(height: 6),
                        Text(
                          '御神籤',
                          style: TextStyle(
                            color: Color(0xFFFEF3C7),
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  '搖動籤筒祈願中...',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                const SizedBox(height: 24),
              ],
            )
          : SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  const SizedBox(height: 16),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: fortune.rankColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: fortune.rankColor.withValues(alpha: 0.55),
                          width: 2,
                        ),
                      ),
                      child: Column(
                        children: [
                          Text(
                            fortune.date,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: context.textSecondaryColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            fortune.rank,
                            style: TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.w900,
                              color: fortune.rankColor,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '財運指數 ',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: context.textSecondaryColor,
                                ),
                              ),
                              for (var i = 0; i < 5; i++)
                                Icon(
                                  i < fortune.wealthStars
                                      ? Icons.star_rounded
                                      : Icons.star_outline_rounded,
                                  size: 17,
                                  color: const Color(0xFFF59E0B),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _AdviceBlock(
                    icon: Icons.savings_rounded,
                    iconColor: fortune.rankColor,
                    title: '財運與花費籤詩',
                    body: fortune.wealthAdvice,
                  ),
                  const SizedBox(height: 10),
                  _AdviceBlock(
                    icon: Icons.auto_awesome_rounded,
                    iconColor: Theme.of(context).colorScheme.primary,
                    title: '今日日常小叮嚀',
                    body: fortune.generalAdvice,
                  ),
                  const SizedBox(height: 12),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: fortune.luckyColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: fortune.luckyColor.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.music_note_rounded,
                              size: 16,
                              color: fortune.luckyColor,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                '《Our Notes》今日幸運推角：${fortune.luckyCharacter}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                  color: fortune.luckyColor,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.card_giftcard_rounded,
                              size: 15,
                              color: context.textSecondaryColor,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '今日幸運小物：${fortune.luckyItem}',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: context.textPrimaryColor,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text(
                        '收下今日神籤',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _AdviceBlock extends StatelessWidget {
  const _AdviceBlock({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.subtleBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: context.textPrimaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            body,
            style: TextStyle(
              fontSize: 13,
              height: 1.4,
              color: context.textSecondaryColor,
            ),
          ),
        ],
      ),
    );
  }
}
