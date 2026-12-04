import 'package:material_ui/material_ui.dart';

import 'package:credit_flow/app.dart';
import 'package:credit_flow/config/supabase_config.dart';
import 'package:credit_flow/database/database_factory.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Selects the on-device SQLite backend for this platform. Every screen reads
  // from this file, so the app works with no network at all.
  initDatabaseFactory();
  // A no-op when the build was not given SUPABASE_URL and a publishable key: the
  // welcome screen then explains what is missing instead of failing to start.
  await SupabaseConfig.initialize();
  runApp(const CreditFlowApp());
}
