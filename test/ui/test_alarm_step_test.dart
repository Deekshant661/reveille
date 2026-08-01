import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/platform/alarm_channel.dart';
import 'package:reveille/ui/screens/onboarding/test_alarm_step.dart';
import 'package:reveille/ui/widgets/buttons.dart';

import '../support/pump.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channelSpec = MethodChannel(AlarmChannel.channelName);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const tall = Size(800, 1600);

  late List<MethodCall> calls;
  late bool scheduleSucceeds;
  late String failureReason;

  setUp(() {
    calls = <MethodCall>[];
    scheduleSucceeds = true;
    failureReason = 'exact_alarm_denied';

    messenger.setMockMethodCallHandler(channelSpec, (call) async {
      calls.add(call);
      if (call.method != 'schedule') return null;
      return scheduleSucceeds
          ? <String, Object?>{'scheduled': true}
          : <String, Object?>{'scheduled': false, 'reason': failureReason};
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channelSpec, null));

  // A faked clock, so the scheduled instant is assertable rather than "roughly
  // now plus a minute".
  final now = DateTime.utc(2026, 8, 2, 22, 15);

  Future<TestAlarmStep> pumpStep(
    WidgetTester tester, {
    TestAlarmPhase phase = TestAlarmPhase.idle,
    VoidCallback? onCompleted,
  }) async {
    final widget = TestAlarmStep(
      onCompleted: onCompleted ?? () {},
      channel: const AlarmChannel(channelSpec),
      now: now,
      initialPhase: phase,
    );
    await pumpInApp(tester, widget, surfaceSize: tall);
    return widget;
  }

  group('scheduling', () {
    testWidgets('schedules a real alarm 60 seconds out', (tester) async {
      await pumpStep(tester);

      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      final scheduled = calls.singleWhere((c) => c.method == 'schedule');
      final args = (scheduled.arguments as Map).cast<String, Object?>();

      expect(
        args['triggerAtMs'],
        now.add(const Duration(seconds: 60)).millisecondsSinceEpoch,
      );
    });

    testWidgets('uses a reserved id that cannot collide with a real alarm', (
      tester,
    ) async {
      // A collision would cancel one of the user's own alarms via the shared
      // PendingIntent request code.
      await pumpStep(tester);
      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      final args =
          (calls.singleWhere((c) => c.method == 'schedule').arguments as Map)
              .cast<String, Object?>();
      expect(args['id'], TestAlarmStep.testAlarmId);
      expect(TestAlarmStep.testAlarmId, greaterThan(1000));
    });

    testWidgets('asks for three reps, not a full set', (tester) async {
      await pumpStep(tester);
      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      final args =
          (calls.singleWhere((c) => c.method == 'schedule').arguments as Map)
              .cast<String, Object?>();
      expect(args['repTarget'], 3);
    });

    testWidgets('moves into the waiting state once scheduled', (tester) async {
      await pumpStep(tester);

      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      expect(
        find.text(OnboardingStrings.testAlarmWaiting.toUpperCase()),
        findsOneWidget,
      );
    });
  });

  group('the step cannot be skipped', () {
    testWidgets('offers no skip control while idle', (tester) async {
      await pumpStep(tester);

      expect(find.text(OnboardingStrings.skip), findsNothing);
      expect(find.text(OnboardingStrings.done), findsNothing);
    });

    testWidgets('offers no way forward while waiting', (tester) async {
      // The only exit is the alarm firing and the reps being done. A control
      // here would defeat the whole step.
      await pumpStep(tester, phase: TestAlarmPhase.waiting);

      expect(find.byType(SodiumButton), findsNothing);
      expect(find.text(OnboardingStrings.skip), findsNothing);
    });

    testWidgets('does not finish onboarding merely by scheduling', (
      tester,
    ) async {
      var completed = 0;
      await pumpStep(tester, onCompleted: () => completed++);

      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      expect(
        completed,
        0,
        reason: 'scheduling is not proof the alarm actually rang',
      );
    });
  });

  group('completing the ring flow', () {
    testWidgets('reporting completion reveals the finish control', (
      tester,
    ) async {
      await pumpStep(tester, phase: TestAlarmPhase.passed);

      expect(find.text(OnboardingStrings.testAlarmPassed), findsOneWidget);
      expect(find.text(OnboardingStrings.done), findsOneWidget);
    });

    testWidgets('only then does onboarding finish', (tester) async {
      var completed = 0;
      await pumpStep(
        tester,
        phase: TestAlarmPhase.passed,
        onCompleted: () => completed++,
      );

      await tester.tap(find.text(OnboardingStrings.done));
      await tester.pumpAndSettle();

      expect(completed, 1);
    });

    testWidgets('the ring flow can drive the transition at runtime', (
      tester,
    ) async {
      final widget = await pumpStep(tester, phase: TestAlarmPhase.waiting);
      expect(find.byType(SodiumButton), findsNothing);

      final state = tester.state<State<TestAlarmStep>>(
        find.byType(TestAlarmStep),
      );
      // ignore: avoid_dynamic_calls
      (state as dynamic).reportRingCompleted();
      await tester.pumpAndSettle();

      expect(find.text(OnboardingStrings.done), findsOneWidget);
      expect(widget.onCompleted, isNotNull);
    });
  });

  group('failure', () {
    testWidgets('a denied exact alarm is explained, not swallowed', (
      tester,
    ) async {
      scheduleSucceeds = false;

      await pumpStep(tester);
      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      expect(find.text(ErrorStrings.exactAlarmDenied), findsOneWidget);
    });

    testWidgets('a failure leaves the retry control available', (tester) async {
      // The user has just been told to fix a setting; they need a way back.
      scheduleSucceeds = false;

      await pumpStep(tester);
      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      expect(find.text(OnboardingStrings.testAlarmStart), findsOneWidget);
    });

    testWidgets('an unknown failure still says something', (tester) async {
      scheduleSucceeds = false;
      failureReason = 'unknown';

      await pumpStep(tester);
      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      expect(find.text(ErrorStrings.unknown), findsOneWidget);
    });

    testWidgets('a failure does not finish onboarding', (tester) async {
      scheduleSucceeds = false;
      var completed = 0;

      await pumpStep(tester, onCompleted: () => completed++);
      await tester.tap(find.text(OnboardingStrings.testAlarmStart));
      await tester.pumpAndSettle();

      expect(completed, 0);
    });
  });
}
