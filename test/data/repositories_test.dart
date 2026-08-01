import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/db/database.dart';
import 'package:reveille/data/providers.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/ports/alarm_repository.dart';
import 'package:reveille/domain/ports/settings_repository.dart';

void main() {
  late ReveilleDatabase db;
  late ProviderContainer container;

  setUp(() {
    db = ReveilleDatabase.memory();
    container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  AlarmRepository alarmsRepo() => container.read(alarmRepositoryProvider);
  SettingsRepository settingsRepo() =>
      container.read(settingsRepositoryProvider);

  const sample = Alarm(id: 0, hour: 6, minute: 30, repeat: Repeat.weekdays);

  group('provider wiring', () {
    test('databaseProvider throws unless overridden', () {
      // A silent fallback to an unencrypted on-disk database is exactly the
      // failure nobody would notice, so it must be loud.
      final bare = ProviderContainer();
      addTearDown(bare.dispose);

      // Riverpod 3 wraps provider construction failures, so assert on the
      // message rather than the concrete exception type.
      expect(
        () => bare.read(databaseProvider),
        throwsA(
          predicate<Object>(
            (e) => e.toString().contains('must be overridden'),
            'an error explaining that the database must be overridden',
          ),
        ),
      );
    });

    test('repositories resolve against the overridden database', () {
      expect(alarmsRepo(), isA<AlarmRepository>());
      expect(settingsRepo(), isA<SettingsRepository>());
    });

    test('the same repository instance is reused', () {
      expect(
        identical(
          container.read(alarmRepositoryProvider),
          container.read(alarmRepositoryProvider),
        ),
        isTrue,
      );
    });
  });

  group('AlarmRepository CRUD', () {
    test('add assigns an id and the alarm reads back', () async {
      final saved = await alarmsRepo().add(sample);

      expect(saved.id, greaterThan(0));
      expect((await alarmsRepo().getById(saved.id))!.hour, 6);
    });

    test('update persists', () async {
      final saved = await alarmsRepo().add(sample);
      await alarmsRepo().update(saved.copyWith(minute: 45));

      expect((await alarmsRepo().getById(saved.id))!.minute, 45);
    });

    test('delete removes', () async {
      final saved = await alarmsRepo().add(sample);
      await alarmsRepo().delete(saved.id);

      expect(await alarmsRepo().getById(saved.id), isNull);
    });

    test('getAll is ordered by time of day', () async {
      await alarmsRepo().add(sample.copyWith(hour: 9));
      await alarmsRepo().add(sample.copyWith(hour: 6));

      expect((await alarmsRepo().getAll()).map((a) => a.hour), <int>[6, 9]);
    });
  });

  group('the enable/disable path', () {
    test('disabling drops the alarm from the reconciliation set', () async {
      // getEnabled is what alarm reconciliation compares against the OS, so a
      // disabled alarm appearing here would get silently re-registered.
      final saved = await alarmsRepo().add(sample);
      expect(await alarmsRepo().getEnabled(), hasLength(1));

      await alarmsRepo().setEnabled(saved.id, enabled: false);
      expect(await alarmsRepo().getEnabled(), isEmpty);

      await alarmsRepo().setEnabled(saved.id, enabled: true);
      expect(await alarmsRepo().getEnabled(), hasLength(1));
    });

    test('disabling changes nothing else about the alarm', () async {
      final saved = await alarmsRepo().add(
        sample.copyWith(label: 'Gym', volumePercent: 70),
      );
      await alarmsRepo().setEnabled(saved.id, enabled: false);

      final read = (await alarmsRepo().getById(saved.id))!;
      expect(read.enabled, isFalse);
      expect(read.label, 'Gym');
      expect(read.volumePercent, 70);
      expect(read.repeat.days, Repeat.weekdays.days);
    });

    test('a disabled alarm is still returned by getAll', () async {
      final saved = await alarmsRepo().add(sample);
      await alarmsRepo().setEnabled(saved.id, enabled: false);

      expect(await alarmsRepo().getAll(), hasLength(1));
    });
  });

  group('reactive alarmsProvider', () {
    test('emits the current list and again on change', () async {
      final seen = <List<Alarm>>[];
      final sub = container.listen<AsyncValue<List<Alarm>>>(alarmsProvider, (
        _,
        next,
      ) {
        final v = next.value;
        if (v != null) seen.add(v);
      }, fireImmediately: true);
      addTearDown(sub.close);

      await pumpEventQueue();
      await alarmsRepo().add(sample);
      await pumpEventQueue();

      expect(seen.last, hasLength(1));
      expect(seen.last.single.hour, 6);
    });
  });

  group('SettingsRepository', () {
    test('returns defaults when nothing has been saved', () async {
      final s = await settingsRepo().get();

      expect(s, const AppSettings());
      expect(s.defaultRepTarget, 20);
      expect(s.abortHoldSeconds, AppSettings.defaultAbortHoldSeconds);
      expect(s.onboardingComplete, isFalse);
    });

    test('round-trips every field', () async {
      const saved = AppSettings(
        defaultExercise: ExerciseType.inclinePushup,
        defaultRepTarget: 8,
        defaultSoundAsset: 'content://alarm/2',
        defaultVibrate: false,
        abortHoldSeconds: 15,
        onboardingComplete: true,
      );

      await settingsRepo().save(saved);

      expect(await settingsRepo().get(), saved);
    });

    test('saving twice replaces rather than duplicating', () async {
      await settingsRepo().save(const AppSettings(defaultRepTarget: 5));
      await settingsRepo().save(const AppSettings(defaultRepTarget: 30));

      expect((await settingsRepo().get()).defaultRepTarget, 30);
    });

    test('the abort hold is clamped, never made unreachable', () async {
      // A corrupted value must not be able to remove the emergency exit, and
      // must not be able to reduce it to a tap either.
      await settingsRepo().save(const AppSettings(abortHoldSeconds: 1));
      expect(
        (await settingsRepo().get()).abortHoldSeconds,
        AppSettings.minAbortHoldSeconds,
      );

      await settingsRepo().save(const AppSettings(abortHoldSeconds: 9999));
      expect(
        (await settingsRepo().get()).abortHoldSeconds,
        AppSettings.maxAbortHoldSeconds,
      );
    });

    test('the rep target default is clamped to the sane range', () async {
      await settingsRepo().save(const AppSettings(defaultRepTarget: 0));
      expect(
        (await settingsRepo().get()).defaultRepTarget,
        MissionConfig.minReps,
      );
    });

    test('an unparseable stored value falls back to the default', () async {
      // Settings are not worth crashing over — the alarm list must open even
      // if a half-finished migration left rubbish behind.
      await db
          .into(db.settingsRows)
          .insert(
            SettingsRowsCompanion.insert(
              key: 'default_rep_target',
              value: 'not a number',
            ),
          );
      await db
          .into(db.settingsRows)
          .insert(
            SettingsRowsCompanion.insert(
              key: 'default_exercise',
              value: 'burpee',
            ),
          );

      final s = await settingsRepo().get();
      expect(s.defaultRepTarget, 20);
      expect(s.defaultExercise, ExerciseType.squat);
    });

    test('defaultMission composes the two defaults', () async {
      await settingsRepo().save(
        const AppSettings(
          defaultExercise: ExerciseType.jumpingJack,
          defaultRepTarget: 30,
        ),
      );

      final mission = (await settingsRepo().get()).defaultMission;
      expect(mission.exercise, ExerciseType.jumpingJack);
      expect(mission.repTarget, 30);
    });

    test('watch re-emits after a save', () async {
      final seen = <AppSettings>[];
      final sub = settingsRepo().watch().listen(seen.add);
      addTearDown(sub.cancel);

      await pumpEventQueue();
      await settingsRepo().save(const AppSettings(defaultRepTarget: 12));
      await pumpEventQueue();

      expect(seen.last.defaultRepTarget, 12);
    });
  });

  group('AppSettings value semantics', () {
    test('equality is by value', () {
      expect(const AppSettings(), const AppSettings());
      expect(const AppSettings().hashCode, const AppSettings().hashCode);
      expect(
        const AppSettings(defaultRepTarget: 5),
        isNot(const AppSettings()),
      );
    });

    test('copyWith changes only the named field', () {
      const base = AppSettings();
      final changed = base.copyWith(onboardingComplete: true);

      expect(changed.onboardingComplete, isTrue);
      expect(changed.defaultRepTarget, base.defaultRepTarget);
    });

    test('abortHold exposes the seconds as a Duration', () {
      expect(
        const AppSettings(abortHoldSeconds: 12).abortHold,
        const Duration(seconds: 12),
      );
    });
  });
}
