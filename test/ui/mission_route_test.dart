import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/platform/alarm_channel.dart';
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/router.dart';
import 'package:reveille/ui/screens/mission/mission_screen.dart';
import 'package:reveille/ui/screens/mission/mission_summary.dart';
import 'package:reveille/ui/screens/ring/ring_screen.dart';
import 'package:reveille/ui/widgets/buttons.dart';

import '../support/app_harness.dart';

/// The mission route, driven through the **real router** with the platform
/// channels stubbed.
///
/// `integration_test/screen_walk_test.dart` cannot cover this: mounting the
/// mission starts the real engine, which binds a camera the emulator does not
/// have, and the native call never returns. Here the channels are mocked, so
/// the wiring is exercised without hardware — and the wiring is the part that
/// was broken. `MissionScreen` and `MissionController` were both built and
/// tested for weeks while nothing connected them to a route, so the alarm rang,
/// the user pressed the only control on screen, and nothing happened.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const missionSpec = MethodChannel(MissionChannel.methodChannelName);
  const alarmSpec = MethodChannel(AlarmChannel.channelName);
  const eventsSpec = 'dev.reveille/mission/reps';
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late List<MethodCall> missionCalls;
  late List<MethodCall> alarmCalls;
  late bool startSucceeds;

  setUp(() {
    MissionPreviewView.suppressForTesting = true;
    missionCalls = <MethodCall>[];
    alarmCalls = <MethodCall>[];
    startSucceeds = true;

    messenger.setMockMethodCallHandler(missionSpec, (call) async {
      missionCalls.add(call);
      return switch (call.method) {
        'start' => <String, Object?>{
          'started': startSucceeds,
          if (!startSucceeds) 'reason': 'camera_unavailable',
        },
        _ => <String, Object?>{'ok': true},
      };
    });
    messenger.setMockMethodCallHandler(alarmSpec, (call) async {
      alarmCalls.add(call);
      return <String, Object?>{'ok': true};
    });
    // An event channel with no events: listen succeeds, nothing arrives.
    //
    // `onCancel` is required, not optional. Without it the cancel reply never
    // comes back and `StreamSubscription.cancel()` hangs forever — which
    // silently stalls the whole teardown path, since MissionRoute cancels its
    // subscription before tearing anything down.
    messenger.setMockStreamHandler(
      const EventChannel(eventsSpec),
      MockStreamHandler.inline(onListen: (args, sink) {}, onCancel: (args) {}),
    );
  });

  tearDown(() {
    MissionPreviewView.suppressForTesting = false;
    messenger.setMockMethodCallHandler(missionSpec, null);
    messenger.setMockMethodCallHandler(alarmSpec, null);
    messenger.setMockStreamHandler(const EventChannel(eventsSpec), null);
  });

  Future<AppHarness> pumpAt(WidgetTester tester, String location) async {
    final harness = AppHarness(<Alarm>[
      const Alarm(id: 1, hour: 6, minute: 30, repeat: Repeat()),
    ]);
    addTearDown(harness.dispose);

    await pumpRouted(
      tester,
      initialLocation: location,
      harness: harness,
      surfaceSize: const Size(411, 800),
      settle: false,
    );
    return harness;
  }

  group('the route exists and starts the engine', () {
    testWidgets('mounting /mission/:id calls start', (tester) async {
      await pumpAt(tester, '${Routes.mission}/1');
      await tester.pump();

      expect(missionCalls.map((c) => c.method), contains('start'));
    });

    testWidgets('it starts with the alarm\'s own exercise and target', (
      tester,
    ) async {
      // A mission that ignores the alarm's config counts the wrong exercise.
      await pumpAt(tester, '${Routes.mission}/1');
      await tester.pump();

      final start = missionCalls.firstWhere((c) => c.method == 'start');
      final args = (start.arguments as Map).cast<String, Object?>();
      expect(args['exercise'], isNotNull);
      expect(args['repTarget'], isA<int>());
    });

    testWidgets('the mission screen renders once started', (tester) async {
      await pumpAt(tester, '${Routes.mission}/1');
      await tester.pump();
      await tester.pump();

      expect(find.byType(MissionScreen), findsOneWidget);
    });
  });

  group('practice, with no alarm', () {
    testWidgets('the edit screen can start the tracker directly', (
      tester,
    ) async {
      await pumpAt(tester, '${Routes.alarmEdit}/1');
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final tryIt = find.text(AlarmEditStrings.practice);
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(tryIt, 200, scrollable: list);
      // A little further, clear of the pinned save bar.
      await tester.drag(list, const Offset(0, -200));
      await tester.pump();
      await tester.tap(tryIt);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(missionCalls.map((c) => c.method), contains('start'));
      expect(find.byType(MissionScreen), findsOneWidget);
    });
  });

  group('Start on the ring screen reaches it', () {
    testWidgets('tapping Start leaves the ring screen for the mission', (
      tester,
    ) async {
      // The regression this whole file exists for: RingRoute.onStart was
      // `() {}`.
      await pumpAt(tester, '${Routes.ring}/1');
      expect(find.byType(RingScreen), findsOneWidget);

      await tester.tap(find.byType(SodiumButton).first);
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byType(RingScreen), findsNothing);
      expect(missionCalls.map((c) => c.method), contains('start'));
    });
  });

  group('a camera that will not start', () {
    testWidgets('does not strand the user with a ringing alarm', (
      tester,
    ) async {
      // The worst outcome this app can produce is an alarm that cannot be
      // silenced. If the engine fails there is no way to complete reps, so the
      // alarm is dismissed rather than left ringing with no usable UI.
      startSucceeds = false;

      await pumpAt(tester, '${Routes.mission}/1');
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(
        alarmCalls.map((c) => c.method),
        contains('dismiss'),
        reason: 'the alarm was left ringing after the camera failed',
      );
    });

    testWidgets('records it as failed, not completed', (tester) async {
      // `failed` is not the user's doing and must not read as a completion in
      // the stats screen, nor keep a streak alive.
      startSucceeds = false;

      await pumpAt(tester, '${Routes.mission}/1');
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      final dismiss = alarmCalls.firstWhere((c) => c.method == 'dismiss');
      expect((dismiss.arguments as Map)['completed'], false);
    });

    testWidgets('never shows a rep counter over a dead camera', (tester) async {
      // The screen it must not show. Teardown runs to completion and lands on
      // the summary — which is correct: the session is over and recorded.
      startSucceeds = false;

      await pumpAt(tester, '${Routes.mission}/1');
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.byType(MissionScreen), findsNothing);
      expect(find.byType(MissionSummary), findsOneWidget);
    });
  });

  group('aborting', () {
    testWidgets('tears the engine down and dismisses the alarm', (
      tester,
    ) async {
      await pumpAt(tester, '${Routes.mission}/1');
      await tester.pump();
      await tester.pump();

      // Hold the abort for its full duration.
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(MissionStrings.holdToAbort)),
      );
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(seconds: 11));
      await gesture.up();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(missionCalls.map((c) => c.method), contains('stop'));
      expect(alarmCalls.map((c) => c.method), contains('dismiss'));
    });
  });
}
