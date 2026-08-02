import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_timezone/flutter_timezone.dart';

import 'core/log.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'app.dart';
import 'data/db/database.dart';
import 'data/providers.dart';

/// Points `tz.local` at the device's zone.
///
/// The IANA id matters rather than just the offset: alarms store wall-clock
/// hour and minute so a repeating alarm does not drift across a DST change
/// (P1-1), and resolving that correctly needs the zone's rules, not its current
/// offset.
///
/// Falls back to UTC if the platform returns something unrecognised. A wrong
/// "in 7h 12m" on the alarm list is a cosmetic error; refusing to start is not,
/// and the alarm itself is scheduled natively by `AlarmManager` using the
/// system zone regardless of what this resolves to.
Future<void> _setLocalTimeZone() async {
  try {
    final name = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(name.identifier));
  } catch (e, s) {
    AppLog.error(
      'Could not resolve the local timezone; falling back to UTC',
      name: 'boot',
      err: e,
      stackTrace: s,
    );
    tz.setLocalLocation(tz.UTC);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Timezone data must be loaded before any next-occurrence calculation, and
  // that calculation is the first thing the alarm list does.
  //
  // Both calls are required. `initializeTimeZones()` loads the database but
  // does **not** choose a local zone, so `tz.local` throws
  // LateInitializationError until `setLocalLocation` runs. That crashed the app
  // on launch and no test caught it: every widget test injects an explicit
  // `location: tz.UTC`, so the `tz.local` fallback the real app takes was never
  // exercised until integration_test/alarm_flow_test.dart ran on a device.
  tzdata.initializeTimeZones();
  await _setLocalTimeZone();

  final database = await const EncryptedDatabaseFactory().open();

  runApp(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(database)],
      child: ReveilleApp(),
    ),
  );
}
