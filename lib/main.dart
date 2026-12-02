import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/app.dart';
import 'package:credit_flow/database/database_factory.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Light theme everywhere, including the Android system bars.
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
      systemNavigationBarColor: Color(0xFFF1F7F3),
      systemNavigationBarIconBrightness: Brightness.dark,
      systemNavigationBarDividerColor: Colors.transparent,
    ),
  );
  // Selects the on-device SQLite backend for this platform. Everything is
  // still read and written from a single local file — no server, no network.
  initDatabaseFactory();
  runApp(const CreditFlowApp());
}
