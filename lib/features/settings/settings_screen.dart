import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/backup/backup_file_helper.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/app_update_service.dart';
import '../../core/utils/formatters.dart';
import '../../providers/app_providers.dart';
import '../../repositories/backup_repository.dart';
import '../calendar_home/widgets/carrier_barcode_sheet.dart';
import 'category_manager_screen.dart';
import 'character_theme_sheet.dart';
import 'weekly_courses_sheet.dart';
import 'widgets/app_update_dialog.dart';

/// 頁籤 3：設定（v1.1：新增深淺色主題模式切換、常用詞與分類管理、生活費／4杯喝水目標、JSON 本地備份還原）
class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  bool _busy = false;
  bool _checkingUpdate = false;

  Future<void> _checkUpdateManually() async {
    if (_checkingUpdate) return;
    setState(() => _checkingUpdate = true);
    try {
      final release = await ref.read(appUpdateServiceProvider).checkForUpdate();
      await ref.read(autoUpdateSettingsProvider.notifier).markCheckedToday();
      if (!mounted) return;
      if (release == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('目前已是最新版本 (v${AppUpdateService.currentVersion})'),
          ),
        );
      } else {
        await showAppUpdateDialog(context, release);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('無法連線檢查更新：$e')));
      }
    } finally {
      if (mounted) setState(() => _checkingUpdate = false);
    }
  }

  String _buildBackupFileName() {
    final stamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    return 'budget_calendar_backup_$stamp.json';
  }

  Future<void> _exportSaveToDevice() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final jsonStr = await ref
          .read(backupRepositoryProvider)
          .exportToJsonString();
      final saved = await saveBackupJsonToDevice(
        fileName: _buildBackupFileName(),
        jsonContent: jsonStr,
      );
      if (mounted && saved) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('JSON 本地備份檔已成功匯出儲存！')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('匯出備份失敗：$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _exportShareFile() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final jsonStr = await ref
          .read(backupRepositoryProvider)
          .exportToJsonString();
      await shareBackupJsonFile(
        fileName: _buildBackupFileName(),
        jsonContent: jsonStr,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('分享備份檔失敗：$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importAndRestore() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final jsonContent = await pickBackupJsonContent();
      if (jsonContent == null) return;

      final backupRepo = ref.read(backupRepositoryProvider);
      final preview = backupRepo.validateAndParseJson(jsonContent);
      if (!mounted) return;

      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogCtx) {
          return AlertDialog(
            title: const Text(
              '確認還原本地備份？',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '檔案格式與外鍵完整性驗證通過！即將覆蓋目前本機資料並還原以下內容：',
                  style: TextStyle(
                    fontSize: 13,
                    color: dialogCtx.textSecondaryColor,
                  ),
                ),
                const SizedBox(height: 12),
                Text('• 備份時間：${preview.exportedAt}'),
                Text('• 收支分類：${preview.categories.length} 組'),
                Text('• 待辦事項：${preview.events.length} 筆'),
                Text('• 記帳明細：${preview.transactions.length} 筆'),
                Text('• 喝水紀錄：${preview.waterLogs.length} 天'),
                if (preview.savingsGoals.isNotEmpty)
                  Text('• 夢想撲滿：${preview.savingsGoals.length} 個'),
                if (preview.debts.isNotEmpty)
                  Text('• 代墊欠款：${preview.debts.length} 筆'),
                if (preview.weeklyCourses.isNotEmpty)
                  Text('• 固定課表：${preview.weeklyCourses.length} 天'),
                if (preview.foreignTransactions.isNotEmpty)
                  Text('• 外幣帳目：${preview.foreignTransactions.length} 筆'),
                if (preview.dailyFortunes.isNotEmpty)
                  Text('• 運勢紀錄：${preview.dailyFortunes.length} 天'),
                if (preview.countdowns.isNotEmpty)
                  Text('• 倒數日事件：${preview.countdowns.length} 個'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogCtx).pop(false),
                child: const Text('取消'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(dialogCtx).pop(true),
                child: const Text('確認覆蓋還原'),
              ),
            ],
          );
        },
      );

      if (confirmed == true) {
        await backupRepo.restoreFromPreview(preview);
        ref.read(dataRevisionProvider.notifier).notifyChanged();
        ref.invalidate(appThemeModeProvider);
        ref.invalidate(selectedCharacterThemeProvider);
        ref.invalidate(carrierBarcodeProvider);
        ref.invalidate(monthlyBudgetProvider);
        ref.invalidate(waterDailyGoalProvider);
        ref.invalidate(quickTopUpAmountProvider);
        ref.invalidate(whatToEatOptionsProvider);
        ref.invalidate(foreignCurrencyConfigProvider);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('已成功從 JSON 備份完整還原資料與個人設定！')),
          );
        }
      }
    } on BackupFormatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('備份檔驗證未通過：${e.message}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('還原失敗：$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirmResetAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          '確定要清空所有資料？',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          '此操作會刪除所有記帳明細、待辦事項與喝水紀錄，並將分類與常用詞恢復為預設值（建議先匯出 JSON 備份）。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.expense),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('確定清空重置'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(backupRepositoryProvider).resetAllData();
      ref.read(dataRevisionProvider.notifier).notifyChanged();
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('已清空所有資料並恢復預設分類')));
      }
    }
  }

  Future<void> _editNumberPreference({
    required String title,
    required String label,
    required int currentValue,
    required Future<void> Function(int) onSave,
  }) async {
    final ctrl = TextEditingController(text: currentValue.toString());
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            labelText: label,
            filled: true,
            fillColor: ctx.subtleBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () async {
              final val = int.tryParse(ctrl.text.trim()) ?? 0;
              if (val <= 0) return;
              await onSave(val);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('儲存'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(appThemeModeProvider).value ?? ThemeMode.light;
    final selectedCharTheme = ref.watch(selectedCharacterThemeProvider).value;
    final carrierBarcode = ref.watch(carrierBarcodeProvider).value ?? '';
    final weeklyCourses = ref.watch(weeklyCoursesProvider).value ?? const {};
    final quickTopUp = ref.watch(quickTopUpAmountProvider).value ?? 6000;
    final waterGoal = ref.watch(waterDailyGoalProvider).value ?? 4;
    final categoriesAsync = ref.watch(allCategoriesProvider);
    final categoryCount = categoriesAsync.value?.length ?? 0;
    final phraseCount =
        categoriesAsync.value?.fold<int>(
          0,
          (sum, c) => sum + c.quickNotes.length,
        ) ??
        0;

    return Scaffold(
      appBar: AppBar(title: const Text('設定與備份')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // 1. 外觀主題設定（淺色 ／ 深色 ／ 跟隨系統）
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        context.isDark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        size: 20,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '畫面外觀模式',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: const [
                        ButtonSegment(
                          value: ThemeMode.light,
                          icon: Icon(Icons.light_mode_outlined, size: 17),
                          label: Text('淺色'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          icon: Icon(Icons.dark_mode_outlined, size: 17),
                          label: Text('深色'),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          icon: Icon(Icons.brightness_auto_rounded, size: 17),
                          label: Text('跟隨系統'),
                        ),
                      ],
                      selected: {themeMode},
                      onSelectionChanged: (s) {
                        ref
                            .read(appThemeModeProvider.notifier)
                            .setThemeMode(s.first);
                      },
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Divider(height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: CircleAvatar(
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primary.withValues(alpha: 0.16),
                      child: Icon(
                        Icons.palette_rounded,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    title: const Text(
                      '《Our Notes》推角應援主題色',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                    subtitle: Text(
                      selectedCharTheme == null
                          ? '目前：預設清爽藍'
                          : '目前推角：$selectedCharTheme',
                      style: const TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showCharacterThemeSheet(context),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 1b. 學生實用工具設定（每週固定課表 ＆ 發票載具條碼）
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Theme.of(
                      context,
                    ).colorScheme.primary.withValues(alpha: 0.14),
                    child: Icon(
                      Icons.menu_book_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  title: const Text(
                    '每週固定課表設定',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  subtitle: Text(
                    weeklyCourses.isEmpty
                        ? '尚未設定（設定後首頁自動提醒當日課程）'
                        : '已設定 ${weeklyCourses.length} 天的課程提醒',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showWeeklyCoursesSheet(context),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.memoDot.withValues(alpha: 0.14),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: AppColors.memoDot,
                    ),
                  ),
                  title: const Text(
                    '手機發票載具條碼',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                  subtitle: Text(
                    carrierBarcode.isEmpty
                        ? '尚未綁定（綁定後首頁可一鍵彈出給店員刷）'
                        : '目前條碼：$carrierBarcode',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showCarrierBarcodeSheet(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // 2. 常用詞與分類管理
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 6,
              ),
              leading: CircleAvatar(
                backgroundColor: AppColors.primary.withValues(alpha: 0.14),
                child: const Icon(
                  Icons.bookmarks_rounded,
                  color: AppColors.primary,
                ),
              ),
              title: const Text(
                '分類與常用詞管理',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
              ),
              subtitle: Text(
                '目前共 $categoryCount 組分類、$phraseCount 個快捷詞（如搭公車、搭捷運）',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const CategoryManagerScreen(),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),
          // 3. 日常預設額度設定
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.income.withValues(alpha: 0.14),
                    child: const Icon(
                      Icons.bolt_rounded,
                      color: AppColors.income,
                    ),
                  ),
                  title: const Text(
                    '一鍵入帳生活費預設金額',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(
                    '點擊「個人加錢」時上方快捷按鈕的入帳金額',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: Text(
                    Formatters.currency(quickTopUp),
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.income,
                    ),
                  ),
                  onTap: () => _editNumberPreference(
                    title: '修改一鍵生活費金額',
                    label: '預設金額（新台幣整數）',
                    currentValue: quickTopUp,
                    onSave: (val) => ref
                        .read(quickTopUpAmountProvider.notifier)
                        .updateAmount(val),
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: const Color(
                      0xFF0EA5E9,
                    ).withValues(alpha: 0.14),
                    child: const Icon(
                      Icons.water_drop_rounded,
                      color: Color(0xFF0EA5E9),
                    ),
                  ),
                  title: const Text(
                    '每日喝水目標杯數',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  subtitle: const Text(
                    '首頁水滴進度列與統計報表達標判斷依據（預設 4 杯）',
                    style: TextStyle(fontSize: 12),
                  ),
                  trailing: Text(
                    '$waterGoal 杯',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0EA5E9),
                    ),
                  ),
                  onTap: () => _editNumberPreference(
                    title: '修改每日喝水目標',
                    label: '目標杯數',
                    currentValue: waterGoal,
                    onSave: (val) => ref
                        .read(waterDailyGoalProvider.notifier)
                        .updateGoal(val),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // 4. JSON 本地備份與還原卡片
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.save_alt_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'JSON 本地備份與還原（純離線）',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: context.textPrimaryColor,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '完整保存個人與公費帳目、自訂常用詞、待辦清單與每日喝水紀錄。換手機或重裝前匯出一份 .json 即可隨時還原。',
                    style: TextStyle(
                      fontSize: 12,
                      color: context.textSecondaryColor,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _busy ? null : _exportSaveToDevice,
                    icon: const Icon(Icons.download_rounded, size: 19),
                    label: const Text(
                      '儲存備份檔至本機 (.json)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  if (!kIsWeb) ...[
                    const SizedBox(height: 8),
                    FilledButton.tonalIcon(
                      onPressed: _busy ? null : _exportShareFile,
                      icon: const Icon(Icons.share_rounded, size: 18),
                      label: const Text(
                        '分享備份檔（傳至雲端硬碟或 LINE）',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _importAndRestore,
                    icon: const Icon(Icons.upload_file_rounded, size: 19),
                    label: const Text(
                      '選取 JSON 備份檔還原',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 5. 軟體版本與自動更新（GitHub Releases）
          _buildUpdateCard(context),
          const SizedBox(height: 12),
          // 6. 資料清空重置
          Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppColors.expense.withValues(alpha: 0.12),
                child: const Icon(
                  Icons.delete_forever_rounded,
                  color: AppColors.expense,
                ),
              ),
              title: const Text(
                '清空所有紀錄並重置預設分類',
                style: TextStyle(
                  color: AppColors.expense,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              subtitle: const Text(
                '清除全部帳目、待辦與喝水紀錄（不可復原）',
                style: TextStyle(fontSize: 12),
              ),
              onTap: _confirmResetAll,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUpdateCard(BuildContext context) {
    final updateSettings =
        ref.watch(autoUpdateSettingsProvider).value ??
        const AutoUpdateSettings();
    final accentColor = Theme.of(context).colorScheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(
                  Icons.system_update_alt_rounded,
                  color: accentColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Text(
                  '版本與自動更新',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.textPrimaryColor,
                  ),
                ),
                const Spacer(),
                Text(
                  'v${AppUpdateService.currentVersion}',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.textSecondaryColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: const Text(
                '啟動時自動檢查更新',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                updateSettings.lastCheckedDate != null
                    ? '上次檢查：${updateSettings.lastCheckedDate}'
                    : '透過 GitHub Releases 檢查新版本',
                style: const TextStyle(fontSize: 12),
              ),
              value: updateSettings.autoCheckEnabled,
              onChanged: (v) => ref
                  .read(autoUpdateSettingsProvider.notifier)
                  .setAutoCheckEnabled(v),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _checkingUpdate ? null : _checkUpdateManually,
              icon: _checkingUpdate
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: Text(
                _checkingUpdate ? '檢查中...' : '檢查更新',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
