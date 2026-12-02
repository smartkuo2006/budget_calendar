import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'app.dart';
import 'core/database/db_init.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initPlatformDatabase();
  await initializeDateFormatting('zh_TW');

  runApp(const ProviderScope(child: BudgetCalendarApp()));
}
