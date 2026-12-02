import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/character_birthdays.dart';
import '../../providers/app_providers.dart';

/// 🎸《Our Notes》26 位角色／5 大樂團應援主題色選擇器
Future<void> showCharacterThemeSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => const _CharacterThemeContent(),
  );
}

class _CharacterThemeContent extends ConsumerWidget {
  const _CharacterThemeContent();

  static const List<String> _bands = [
    'MyGO!!!!!',
    'Ave Mujica',
    '夢限大MewType',
    'millsage',
    '一家Dumb Rock!',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedName = ref.watch(selectedCharacterThemeProvider).value;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.76,
      minChildSize: 0.5,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return Column(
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
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  Icon(
                    Icons.palette_rounded,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '選擇《Our Notes》推角應援主題色',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: context.textPrimaryColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                children: [
                  // 預設清爽藍選項
                  ChoiceChip(
                    avatar: const CircleAvatar(
                      backgroundColor: AppColors.primary,
                      radius: 8,
                    ),
                    label: const Text('預設清爽藍（標準配色）'),
                    selected: selectedName == null,
                    onSelected: (_) {
                      ref
                          .read(selectedCharacterThemeProvider.notifier)
                          .selectCharacter(null);
                      Navigator.of(context).pop();
                    },
                  ),
                  const SizedBox(height: 12),
                  for (final band in _bands) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6, top: 6),
                      child: Text(
                        band,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: context.textSecondaryColor,
                        ),
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: CharacterBirthdays.all
                          .where((c) => c.band == band)
                          .map((char) {
                            final chosen = selectedName == char.name;
                            return ChoiceChip(
                              avatar: CircleAvatar(
                                backgroundColor: char.color,
                                radius: 8,
                              ),
                              label: Text(
                                char.name,
                                style: TextStyle(
                                  fontWeight: chosen
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                ),
                              ),
                              selected: chosen,
                              selectedColor: char.color.withValues(alpha: 0.22),
                              onSelected: (_) {
                                ref
                                    .read(
                                      selectedCharacterThemeProvider.notifier,
                                    )
                                    .selectCharacter(char.name);
                                Navigator.of(context).pop();
                              },
                            );
                          })
                          .toList(),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
