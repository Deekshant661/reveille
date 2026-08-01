import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/data/latest.dart' as tzdata;

import 'app.dart';
import 'data/db/database.dart';
import 'data/providers.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Timezone data must be loaded before any next-occurrence calculation, and
  // that calculation is the first thing the alarm list does.
  tzdata.initializeTimeZones();

  final database = await const EncryptedDatabaseFactory().open();

  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(database)],
      child: ReveilleApp(),
    ),
  );
}
