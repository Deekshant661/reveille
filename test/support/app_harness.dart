import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/providers.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/ports/alarm_repository.dart';
import 'package:reveille/domain/ports/settings_repository.dart';
import 'package:reveille/router.dart';
import 'package:reveille/ui/theme/theme.dart';

/// An in-memory [AlarmRepository] for widget tests.
///
/// Widget tests originally ran against a real Drift database, which sounded
/// more realistic but was not usefully so: Drift schedules a zero-duration
/// cleanup timer when its last stream subscriber goes away, `testWidgets` runs
/// inside a FakeAsync zone that never advances it, and every test either failed
/// with "a Timer is still pending after the widget tree was disposed" or
/// deadlocked awaiting `close()`.
///
/// The Drift layer is already covered by `test/data/database_test.dart` and
/// `test/data/repositories_test.dart`, both of which exercise the real streams
/// and the real SQL. What a widget test actually needs is a repository that
/// emits and reflects writes, which this provides without the timer machinery.
class FakeAlarmRepository implements AlarmRepository {
  FakeAlarmRepository([List<Alarm> initial = const <Alarm>[]])
    : _alarms = <Alarm>[...initial];

  final List<Alarm> _alarms;
  final StreamController<List<Alarm>> _controller =
      StreamController<List<Alarm>>.broadcast();

  int _nextId = 1;

  List<Alarm> _sorted() =>
      <Alarm>[..._alarms]
        ..sort((a, b) => a.minutesOfDay.compareTo(b.minutesOfDay));

  /// Everything currently stored, in the order the list screen shows it.
  List<Alarm> get current => _sorted();

  void _emit() {
    if (!_controller.isClosed) _controller.add(_sorted());
  }

  void dispose() => unawaited(_controller.close());

  @override
  Stream<List<Alarm>> watchAll() async* {
    yield _sorted();
    yield* _controller.stream;
  }

  @override
  Future<List<Alarm>> getAll() async => _sorted();

  @override
  Future<List<Alarm>> getEnabled() async =>
      _sorted().where((a) => a.enabled).toList();

  @override
  Future<Alarm?> getById(int id) async =>
      _alarms.where((a) => a.id == id).firstOrNull;

  @override
  Future<Alarm> add(Alarm alarm) async {
    final saved = alarm.copyWith(id: _nextId++);
    _alarms.add(saved);
    _emit();
    return saved;
  }

  @override
  Future<void> update(Alarm alarm) async {
    final i = _alarms.indexWhere((a) => a.id == alarm.id);
    if (i >= 0) _alarms[i] = alarm;
    _emit();
  }

  @override
  Future<void> delete(int id) async {
    _alarms.removeWhere((a) => a.id == id);
    _emit();
  }

  @override
  Future<void> setEnabled(int id, {required bool enabled}) async {
    final i = _alarms.indexWhere((a) => a.id == id);
    if (i >= 0) _alarms[i] = _alarms[i].copyWith(enabled: enabled);
    _emit();
  }
}

/// An in-memory [SettingsRepository], for the same reason as
/// [FakeAlarmRepository]: the real one is Drift-backed, and Drift's cleanup
/// timer never advances inside `testWidgets`' FakeAsync zone.
class FakeSettingsRepository implements SettingsRepository {
  FakeSettingsRepository([this._settings = const AppSettings()]);

  AppSettings _settings;
  final StreamController<AppSettings> _controller =
      StreamController<AppSettings>.broadcast();

  AppSettings get current => _settings;

  void dispose() => unawaited(_controller.close());

  @override
  Stream<AppSettings> watch() async* {
    yield _settings;
    yield* _controller.stream;
  }

  @override
  Future<AppSettings> get() async => _settings;

  @override
  Future<void> save(AppSettings settings) async {
    _settings = settings;
    if (!_controller.isClosed) _controller.add(settings);
  }
}

/// Test scaffolding: fake repositories plus the providers wired to them.
class AppHarness {
  /// [onboardingComplete] defaults to true because most tests are about the
  /// app proper, not the first-run gate. A test that wants the gate passes
  /// false — see `pumpRouted`.
  AppHarness([
    List<Alarm> initial = const <Alarm>[],
    bool onboardingComplete = true,
  ]) : repository = FakeAlarmRepository(initial),
       settings = FakeSettingsRepository(
         AppSettings(onboardingComplete: onboardingComplete),
       );

  final FakeAlarmRepository repository;
  final FakeSettingsRepository settings;

  /// Wraps [child] in a ProviderScope bound to this harness.
  ///
  /// Returns the built widget rather than exposing the override list, because
  /// Riverpod's `Override` type is not part of its public API and so cannot be
  /// named in a signature.
  Widget wrap(Widget child) => ProviderScope(
    overrides: [
      alarmRepositoryProvider.overrideWithValue(repository),
      settingsRepositoryProvider.overrideWithValue(settings),
    ],
    child: child,
  );

  void dispose() {
    repository.dispose();
    settings.dispose();
  }
}

/// Pumps the **real router** at [initialLocation], backed by fake repositories.
///
/// The difference from [pumpWithHarness] matters: that one proves a screen
/// renders and its callbacks fire, this one proves the callbacks are wired to
/// routes that exist. A button that fires into an unregistered route looks
/// correct in a widget test and does nothing in the app.
Future<void> pumpRouted(
  WidgetTester tester, {
  required String initialLocation,
  AppHarness? harness,
  Size? surfaceSize,
  bool onboardingComplete = true,
  bool settle = true,
}) async {
  final h = harness ?? AppHarness(const <Alarm>[], onboardingComplete);
  if (harness == null) addTearDown(h.dispose);

  if (surfaceSize != null) {
    await tester.binding.setSurfaceSize(surfaceSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  await tester.pumpWidget(
    h.wrap(
      MaterialApp.router(
        theme: buildReveilleTheme(),
        routerConfig: buildRouter(initialLocation: initialLocation),
      ),
    ),
  );
  // The ring and mission screens animate continuously, so settling there
  // never terminates. Those callers pass `settle: false` and pump explicitly.
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }
}

/// Pumps [child] inside a ProviderScope backed by [harness] and the real theme.
Future<void> pumpWithHarness(
  WidgetTester tester,
  AppHarness harness,
  Widget child, {
  double textScale = 1.0,
  bool disableAnimations = false,
  Size? surfaceSize,
}) async {
  if (surfaceSize != null) {
    await tester.binding.setSurfaceSize(surfaceSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  await tester.pumpWidget(
    harness.wrap(
      MaterialApp(
        theme: buildReveilleTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: disableAnimations,
              textScaler: TextScaler.linear(textScale),
            ),
            child: child,
          ),
        ),
      ),
    ),
  );

  // The alarm stream emits asynchronously; without this the first frame is
  // still the loading state and every assertion would be about an empty tree.
  await tester.pump();
}
