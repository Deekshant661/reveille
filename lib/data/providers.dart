import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/alarm.dart';
import '../domain/models/mission.dart';
import '../domain/ports/alarm_repository.dart';
import '../domain/ports/settings_repository.dart';
import 'db/alarm_dao.dart';
import 'db/database.dart';
import 'db/session_dao.dart';
import 'repositories/alarm_repository_impl.dart';
import 'repositories/settings_repository_impl.dart';

/// The database.
///
/// Overridden at the root of the app with the opened encrypted instance, and
/// overridden again in tests with `ReveilleDatabase.memory()`. It throws rather
/// than defaulting to an unencrypted on-disk database, because a silent
/// fallback to plaintext storage is exactly the kind of failure that would
/// never be noticed.
final databaseProvider = Provider<ReveilleDatabase>((ref) {
  throw UnimplementedError(
    'databaseProvider must be overridden with an opened database. '
    'See EncryptedDatabaseFactory.open() in main.dart, or '
    'ReveilleDatabase.memory() in tests.',
  );
});

final alarmDaoProvider = Provider<AlarmDao>(
  (ref) => AlarmDao(ref.watch(databaseProvider)),
);

final sessionDaoProvider = Provider<SessionDao>(
  (ref) => SessionDao(ref.watch(databaseProvider)),
);

final alarmRepositoryProvider = Provider<AlarmRepository>(
  (ref) => AlarmRepositoryImpl(ref.watch(alarmDaoProvider)),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) => SettingsRepositoryImpl(ref.watch(databaseProvider)),
);

/// Every alarm, ordered by time of day, re-emitted on any change.
final alarmsProvider = StreamProvider<List<Alarm>>(
  (ref) => ref.watch(alarmRepositoryProvider).watchAll(),
);

/// Mission history, most recent first. Drives the stats screen.
final sessionsProvider = StreamProvider<List<MissionSession>>(
  (ref) => ref.watch(sessionDaoProvider).watchRecent(),
);

/// User settings, re-emitted on any change.
final settingsProvider = StreamProvider<AppSettings>(
  (ref) => ref.watch(settingsRepositoryProvider).watch(),
);
