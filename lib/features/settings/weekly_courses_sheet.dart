import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../providers/app_providers.dart';

/// 📚 極簡「每週固定課表」編輯彈窗（設定星期一～星期日固定課程，首頁自動顯示今日課程提示）
Future<void> showWeeklyCoursesSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _WeeklyCoursesContent(),
  );
}

class _WeeklyCoursesContent extends ConsumerStatefulWidget {
  const _WeeklyCoursesContent();

  @override
  ConsumerState<_WeeklyCoursesContent> createState() =>
      _WeeklyCoursesContentState();
}

class _WeeklyCoursesContentState extends ConsumerState<_WeeklyCoursesContent> {
  static const List<String> _weekdayNames = [
    '星期一',
    '星期二',
    '星期三',
    '星期四',
    '星期五',
    '星期六',
    '星期日',
  ];

  final Map<int, TextEditingController> _controllers = {
    for (var i = 1; i <= 7; i++) i: TextEditingController(),
  };
  bool _initialized = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _saveAll() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final repo = ref.read(extraFeaturesRepositoryProvider);
      for (var day = 1; day <= 7; day++) {
        await repo.setWeekdayCourses(day, _controllers[day]!.text);
      }
      ref.read(dataRevisionProvider.notifier).notifyChanged();
      if (mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('每週固定課表已儲存！')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final mapAsync = ref.watch(weeklyCoursesProvider);
    if (!_initialized && mapAsync.hasValue) {
      final map = mapAsync.value!;
      for (var day = 1; day <= 7; day++) {
        _controllers[day]!.text = map[day] ?? '';
      }
      _initialized = true;
    }

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.78,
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
                padding: const EdgeInsets.fromLTRB(20, 12, 16, 8),
                child: Row(
                  children: [
                    Icon(
                      Icons.menu_book_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '每週固定課表設定',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ),
                    FilledButton(
                      onPressed: _saving ? null : _saveAll,
                      child: const Text('儲存課表'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '填好後，首頁點選日期時會自動提醒當天的課程（留白代表當天無課）：',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondaryColor,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
                  itemCount: 7,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final day = index + 1;
                    return Row(
                      children: [
                        SizedBox(
                          width: 58,
                          child: Text(
                            _weekdayNames[index],
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: context.textPrimaryColor,
                            ),
                          ),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _controllers[day],
                            decoration: InputDecoration(
                              hintText: '例如：早八微積分、下午程式設計',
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
                      ],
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
