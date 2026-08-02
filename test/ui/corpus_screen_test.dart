import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/corpus_recorder.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show RepPhase;
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/router.dart';
import 'package:reveille/ui/screens/debug/corpus_screen.dart';

import '../support/pump.dart';

/// P2-19's other verification: compiled out of release.
///
/// A test binary is always a debug binary, so the release half is pinned by
/// reading the router source and asserting the guard is the compile-time
/// `kReleaseMode` const — which the compiler folds, removing the route and
/// everything it reaches. This screen writes to disk; a debug tool that can
/// write is exactly the thing that must not ship.
void main() {
  const tall = Size(500, 1000);

  List<double> landmarks() => List<double>.filled(Lm.count * 3, 0.5);

  MissionEvent event({int reps = 0, List<double>? marks}) => MissionEvent(
    type: MissionEventType.phase,
    phase: RepPhase.ready,
    reps: reps,
    remaining: 20 - reps,
    confidence: 0.9,
    landmarks: marks ?? landmarks(),
  );

  late StreamController<MissionEvent> events;
  late List<(String, String)> written;

  setUp(() {
    events = StreamController<MissionEvent>.broadcast();
    written = <(String, String)>[];
  });

  tearDown(() => events.close());

  Future<CorpusRecorder> pumpScreen(WidgetTester tester) async {
    final recorder = CorpusRecorder(
      exercise: ExerciseType.pushup,
      write: (name, contents) async => written.add((name, contents)),
    );

    await pumpInApp(
      tester,
      CorpusScreen(
        recorder: recorder,
        events: events.stream,
        now: () => DateTime.utc(2026, 8, 2, 6, 30),
      ),
      surfaceSize: tall,
    );
    return recorder;
  }

  group('the release guard', () {
    test('the route is registered behind the compile-time const', () {
      final source = File('lib/router.dart').readAsStringSync();

      expect(
        source,
        contains('if (!kReleaseMode)'),
        reason: 'the corpus route lost its release guard',
      );
      expect(source, contains("import 'package:flutter/foundation.dart';"));
      expect(source, contains('path: Routes.corpus'));
    });

    test('the debug route exists in a debug build', () {
      // The other side of the same coin: the guard must not be so tight that
      // the tuning instrument is unreachable when it is needed.
      final router = buildRouter();

      expect(
        router.configuration.routes
            .whereType<dynamic>()
            .map((r) => '$r')
            .join(),
        contains(Routes.corpus),
      );
    });

    test('the path is under /debug, so it cannot be reached by accident', () {
      expect(Routes.corpus, startsWith('/debug'));
    });
  });

  group('the ground-truth counter', () {
    testWidgets('starts at zero and counts up on tap', (tester) async {
      // The whole point of the screen: a count the engine cannot influence.
      await pumpScreen(tester);

      expect(find.text('0'), findsWidgets);

      await tester.tap(find.text('Count a rep'));
      await tester.pump();
      await tester.tap(find.text('Count a rep'));
      await tester.pump();

      expect(find.text('2'), findsOneWidget);
    });

    testWidgets('undo steps back, and cannot go negative', (tester) async {
      // A mis-tap mid-set would otherwise poison the whole recording, and
      // there is no way to fix it afterwards — the labels are the data.
      await pumpScreen(tester);

      await tester.tap(find.text('Count a rep'));
      await tester.pump();
      await tester.tap(find.text('Undo'));
      await tester.pump();

      expect(find.text('0'), findsWidgets);

      await tester.tap(find.text('Undo'), warnIfMissed: false);
      await tester.pump();

      expect(tester.takeException(), isNull);
    });
  });

  group('recording', () {
    testWidgets('buffers a sample per event carrying landmarks', (
      tester,
    ) async {
      final recorder = await pumpScreen(tester);

      events.add(event());
      events.add(event(reps: 1));
      await tester.pump();

      expect(recorder.sampleCount, 2);
    });

    testWidgets('ignores events with no landmarks rather than buffering', (
      tester,
    ) async {
      // Phase-only events are throttled through constantly. Recording them as
      // empty samples would pad the corpus with rows that teach nothing.
      final recorder = await pumpScreen(tester);

      events.add(event(marks: const <double>[]));
      await tester.pump();

      expect(recorder.sampleCount, 0);
    });

    testWidgets('counts and surfaces rejected payloads', (tester) async {
      // The rejection count is on screen for a reason: a silent refusal would
      // look exactly like a working recording until the file was opened.
      await pumpScreen(tester);

      events.add(event(marks: List<double>.filled(Lm.count * 3, 200)));
      await tester.pump();

      expect(find.text('1'), findsWidgets);
    });

    testWidgets('shows the engine count beside the human one', (tester) async {
      await pumpScreen(tester);

      events.add(event(reps: 7));
      await tester.pump();

      expect(find.text('7'), findsOneWidget);
      expect(find.text('engine'), findsOneWidget);
      expect(find.text('truth'), findsOneWidget);
    });
  });

  group('saving', () {
    testWidgets('writes the buffered samples', (tester) async {
      await pumpScreen(tester);

      events.add(event());
      await tester.pump();

      await tester.tap(find.text('Save recording'));
      await tester.pumpAndSettle();

      expect(written, hasLength(1));
      expect(written.single.$1, endsWith('.json'));
    });

    testWidgets('an empty recording writes nothing and says so', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(find.text('Save recording'));
      await tester.pumpAndSettle();

      expect(written, isEmpty);
      expect(
        find.text('Saved'),
        findsNothing,
        reason: 'it claimed to have saved a file it did not write',
      );
    });

    testWidgets('confirms once a real recording lands', (tester) async {
      await pumpScreen(tester);

      events.add(event());
      await tester.pump();
      await tester.tap(find.text('Save recording'));
      await tester.pumpAndSettle();

      expect(find.text('Saved'), findsOneWidget);
    });
  });
}
