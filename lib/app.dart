import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/formatters.dart';
import 'features/calendar_home/calendar_home_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/settings/widgets/app_update_dialog.dart';
import 'features/statistics/statistics_screen.dart';
import 'providers/app_providers.dart';

class BudgetCalendarApp extends ConsumerWidget {
  const BudgetCalendarApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(appThemeModeProvider).value ?? ThemeMode.light;
    final seedColor = ref.watch(themeSeedColorProvider);

    return MaterialApp(
      title: '記帳行事曆',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.buildLightTheme(seedColor),
      darkTheme: AppTheme.buildDarkTheme(seedColor),
      themeMode: themeMode,
      locale: const Locale('zh', 'TW'),
      supportedLocales: const [Locale('zh', 'TW'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      builder: (context, child) {
        if (!kIsWeb || child == null) return child ?? const SizedBox.shrink();
        final isDark = Theme.of(context).brightness == Brightness.dark;
        // 在電腦瀏覽器預覽時，自動以手機尺寸寬度置中呈現，還原真實手機手感
        return ColoredBox(
          color: isDark ? const Color(0xFF020617) : const Color(0xFFE2E8F0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: ClipRect(child: child),
              ),
            ),
          ),
        );
      },
      home: const MainTabShell(),
    );
  }
}

/// 底部三大頁籤導覽骨架（月曆首頁、統計報表、設定），啟動時自動靜默檢查更新
class MainTabShell extends ConsumerStatefulWidget {
  const MainTabShell({super.key});

  @override
  ConsumerState<MainTabShell> createState() => _MainTabShellState();
}

class _MainTabShellState extends ConsumerState<MainTabShell> {
  static const List<Widget> _pages = [
    CalendarHomeScreen(),
    StatisticsScreen(),
    SettingsScreen(),
  ];

  bool _checkedStartupUpdate = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_checkedStartupUpdate) {
        _checkedStartupUpdate = true;
        _checkUpdateSilently();
      }
    });
  }

  Future<void> _checkUpdateSilently() async {
    try {
      final settings = await ref.read(autoUpdateSettingsProvider.future);
      if (!settings.autoCheckEnabled) return;
      final todayKey = Formatters.toDateKey(DateTime.now());
      if (settings.lastCheckedDate == todayKey) return;

      final release = await ref.read(appUpdateServiceProvider).checkForUpdate();
      await ref.read(autoUpdateSettingsProvider.notifier).markCheckedToday();
      if (!mounted || release == null) return;
      if (settings.skippedVersion == release.version) return;

      await showAppUpdateDialog(context, release);
    } catch (_) {
      // 離線或檢查逾時靜默忽略，不干擾正常使用
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = ref.watch(selectedTabProvider);

    return Scaffold(
      body: IndexedStack(index: currentIndex, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: currentIndex,
        onDestinationSelected: (index) {
          ref.read(selectedTabProvider.notifier).selectTab(index);
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: '月曆首頁',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline_rounded),
            selectedIcon: Icon(Icons.pie_chart_rounded),
            label: '統計報表',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: '設定',
          ),
        ],
      ),
    );
  }
}
