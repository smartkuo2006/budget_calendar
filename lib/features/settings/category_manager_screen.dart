import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/category_icons.dart';
import '../../models/category_model.dart';
import '../../providers/app_providers.dart';
import '../../repositories/category_repository.dart';

/// 自訂彩色分類與常用詞管理頁面
class CategoryManagerScreen extends ConsumerStatefulWidget {
  const CategoryManagerScreen({super.key});

  @override
  ConsumerState<CategoryManagerScreen> createState() =>
      _CategoryManagerScreenState();
}

class _CategoryManagerScreenState extends ConsumerState<CategoryManagerScreen> {
  TransactionType _filterType = TransactionType.expense;

  @override
  Widget build(BuildContext context) {
    final categoriesAsync = ref.watch(allCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('分類與常用詞管理'),
        actions: [
          TextButton.icon(
            onPressed: () => _showEditCategoryDialog(context),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text(
              '新增分類',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    icon: Icon(Icons.shopping_bag_outlined, size: 17),
                    label: Text('花費分類'),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    icon: Icon(Icons.savings_outlined, size: 17),
                    label: Text('加錢分類'),
                  ),
                ],
                selected: {_filterType},
                onSelectionChanged: (s) {
                  setState(() => _filterType = s.first);
                },
              ),
            ),
          ),
          Expanded(
            child: categoriesAsync.when(
              data: (all) {
                final list = all
                    .where((c) => c.type == _filterType)
                    .toList(growable: false);
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final cat = list[index];
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: cat.color.withValues(
                                    alpha: 0.16,
                                  ),
                                  child: Icon(
                                    cat.iconData,
                                    size: 19,
                                    color: cat.color,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    cat.name,
                                    style: const TextStyle(
                                      fontSize: 15.5,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                IconButton(
                                  visualDensity: VisualDensity.compact,
                                  tooltip: '編輯分類名稱與圖示',
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    size: 19,
                                  ),
                                  onPressed: () => _showEditCategoryDialog(
                                    context,
                                    existing: cat,
                                  ),
                                ),
                                if (list.length > 1)
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    tooltip: '刪除分類',
                                    icon: const Icon(
                                      Icons.delete_outline_rounded,
                                      size: 19,
                                      color: AppColors.expense,
                                    ),
                                    onPressed: () => _deleteCategory(cat),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ...cat.quickNotes.map((phrase) {
                                  return InputChip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      phrase,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                    backgroundColor: AppColors.background,
                                    side: BorderSide.none,
                                    onDeleted: () async {
                                      await ref
                                          .read(categoryRepositoryProvider)
                                          .removeQuickNote(cat.id!, phrase);
                                      ref
                                          .read(dataRevisionProvider.notifier)
                                          .notifyChanged();
                                    },
                                  );
                                }),
                                ActionChip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: const Icon(
                                    Icons.add_rounded,
                                    size: 15,
                                  ),
                                  label: const Text(
                                    '新增常用詞',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  backgroundColor: Colors.white,
                                  side: const BorderSide(
                                    color: AppColors.cardBorder,
                                  ),
                                  onPressed: () =>
                                      _showAddQuickPhraseDialog(cat),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => Center(child: Text('載入失敗：$err')),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddQuickPhraseDialog(CategoryModel category) async {
    final ctrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          backgroundColor: Colors.white,
          title: Text(
            '新增「${category.name}」常用詞',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
          ),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            decoration: InputDecoration(
              hintText: '例如：搭校車、買宵夜、印報告',
              filled: true,
              fillColor: AppColors.background,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: () async {
                final text = ctrl.text.trim();
                if (text.isEmpty) return;
                await ref
                    .read(categoryRepositoryProvider)
                    .addQuickNote(category.id!, text);
                ref.read(dataRevisionProvider.notifier).notifyChanged();
                if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
              },
              child: const Text('新增'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _deleteCategory(CategoryModel category) async {
    try {
      await ref.read(categoryRepositoryProvider).deleteCategory(category.id!);
      ref.read(dataRevisionProvider.notifier).notifyChanged();
    } on CategoryInUseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  Future<void> _showEditCategoryDialog(
    BuildContext context, {
    CategoryModel? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    int selectedIcon = existing?.iconCode ?? CategoryIcons.bus;
    String selectedColor =
        existing?.colorHex ?? AppColors.categoryPaletteHex.first;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: Colors.white,
              title: Text(
                existing == null ? '新增${_filterType.label}分類' : '編輯分類',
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
                    TextField(
                      controller: nameCtrl,
                      autofocus: existing == null,
                      decoration: InputDecoration(
                        labelText: '分類名稱',
                        filled: true,
                        fillColor: AppColors.background,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '選擇代表色',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AppColors.categoryPaletteHex.map((hex) {
                        final c = AppColors.fromHex(hex);
                        final chosen = selectedColor == hex;
                        return GestureDetector(
                          onTap: () =>
                              setDialogState(() => selectedColor = hex),
                          child: Container(
                            width: 28,
                            height: 28,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: chosen
                                  ? Border.all(
                                      color: AppColors.textPrimary,
                                      width: 2.5,
                                    )
                                  : null,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      '選擇圖示',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: CategoryIcons.availableCodes.map((code) {
                        final chosen = selectedIcon == code;
                        final activeColor = AppColors.fromHex(selectedColor);
                        return GestureDetector(
                          onTap: () =>
                              setDialogState(() => selectedIcon = code),
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: chosen
                                  ? activeColor.withValues(alpha: 0.16)
                                  : AppColors.background,
                              borderRadius: BorderRadius.circular(10),
                              border: chosen
                                  ? Border.all(color: activeColor, width: 1.5)
                                  : null,
                            ),
                            child: Icon(
                              CategoryIcons.fromCode(code),
                              size: 20,
                              color: chosen
                                  ? activeColor
                                  : AppColors.textSecondary,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('取消'),
                ),
                FilledButton(
                  onPressed: () async {
                    final name = nameCtrl.text.trim();
                    if (name.isEmpty) return;
                    final repo = ref.read(categoryRepositoryProvider);
                    if (existing == null) {
                      await repo.insertCategory(
                        CategoryModel(
                          name: name,
                          type: _filterType,
                          iconCode: selectedIcon,
                          colorHex: selectedColor,
                          sortOrder: 50,
                        ),
                      );
                    } else {
                      await repo.updateCategory(
                        existing.copyWith(
                          name: name,
                          iconCode: selectedIcon,
                          colorHex: selectedColor,
                        ),
                      );
                    }
                    ref.read(dataRevisionProvider.notifier).notifyChanged();
                    if (dialogCtx.mounted) Navigator.of(dialogCtx).pop();
                  },
                  child: const Text('儲存'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
