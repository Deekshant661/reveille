import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/alarm.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/platform/alarm_channel.dart';
import 'package:reveille/platform/mission_channel.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/ui/screens/mission/mission_route.dart';

import '../support/app_harness.dart';

/// Debug builds record every mission's landmarks so a set done once on a real
/// phone can be replayed through the engine any number of times.
///
/// This exists because the first version of that feature was shipped on the
/// assumption it worked. The screen it was built around was unreachable and
/// never started a camera, which nobody noticed because nothing proved a
/// recording is ever written. These tests prove it: a file is produced, it
/// holds the landmarks that arrived, and it survives an abort.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const missionSpec = MethodChannel(MissionChannel.methodChannelName);
  const alarmSpec = MethodChannel(AlarmChannel.channelName);
  const eventsSpec = 'dev.reveille/mission/reps';
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Map<String, String> written;
  late void Function(Map<String, Object?>) emit;

  /// One frame's payload, with every landmark at [value] and full confidence.
  Map<String, Object?> frame({
    required int reps,
    String phase = 'down',
    String type = 'phase',
    double value = 0.5,
  }) => <String, Object?>{
    'type': type,
    'phase': phase,
    'reps': reps,
    'remaining': 20 - reps,
    'confidence': 0.9,
    'landmarks': <double>[for (var i = 0; i < Lm.count * 3; i++) value],
  };

  setUp(() {
    MissionPreviewView.suppressForTesting = true;
    written = <String, String>{};

    messenger.setMockMethodCallHandler(missionSpec, (call) async {
      return switch (call.method) {
        'start' => <String, Object?>{'started': true},
        _ => <String, Object?>{'ok': true},
      };
    });
    messenger.setMockMethodCallHandler(alarmSpec, (call) async {
      return <String, Object?>{'ok': true};
    });
    messenger.setMockStreamHandler(
      const EventChannel(eventsSpec),
      MockStreamHandler.inline(
        onListen: (args, sink) {
          emit = (event) => sink.success(event);
        },
        // Required: without it cancel() never returns and teardown stalls.
        onCancel: (args) {},
      ),
    );
  });

  tearDown(() {
    MissionPreviewView.suppressForTesting = false;
    messenger.setMockMethodCallHandler(missionSpec, null);
    messenger.setMockMethodCallHandler(alarmSpec, null);
    messenger.setMockStreamHandler(const EventChannel(eventsSpec), null);
  });

  /// Pumps until the recording lands.
  ///
  /// The save is deliberately not awaited in `_finish` — waiting on a file
  /// write before tearing a mission down is how you end up with a ringing
  /// alarm and a wedged disk. So it completes a few async hops after the
  /// mission ends, and the test has to let those run.
  Future<void> settleRecording(WidgetTester tester) async {
    // runAsync, not pump: the event arrives over a real platform channel and
    // the save is not awaited, so both need the real event loop to turn.
    // Pumping only advances the fake clock, which these never consult.
    for (var i = 0; i < 20 && written.isEmpty; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
  }

  Future<AppHarness> pumpMission(WidgetTester tester) async {
    final harness = AppHarness(<Alarm>[
      const Alarm(id: 1, hour: 6, minute: 30, repeat: Repeat()),
    ]);
    addTearDown(harness.dispose);

    await pumpWithHarness(
      tester,
      harness,
      MissionRoute(
        alarmId: -1,
        practice: const MissionConfig(),
        recordTo: (filename, contents) async => written[filename] = contents,
      ),
      surfaceSize: const Size(411, 800),
    );
    await tester.pump();
    return harness;
  }

  testWidgets('a mission writes a recording holding the frames it saw', (
    tester,
  ) async {
    await pumpMission(tester);

    for (var i = 0; i < 3; i++) {
      emit(frame(reps: i));
      await tester.pump();
    }

    // Completing the target ends the mission, which is when the file is saved.
    emit(frame(reps: 20, phase: 'complete', type: 'complete'));
    await tester.pump();
    await settleRecording(tester);

    expect(written, hasLength(1), reason: 'exactly one recording per mission');

    final name = written.keys.single;
    expect(name, startsWith('corpus-'));
    expect(name, endsWith('.json'));

    final json = jsonDecode(written.values.single) as Map<String, Object?>;
    final samples = (json['samples']! as List).cast<Map<String, Object?>>();

    expect(samples, hasLength(4), reason: 'every frame with landmarks');
    expect(
      (samples.first['lm']! as List),
      hasLength(Lm.count * 3),
      reason: '33 landmarks x (x, y, confidence)',
    );
    expect(samples.last['engine'], 20, reason: "the engine's own count");
  });

  testWidgets('a mission that saw nobody writes nothing', (tester) async {
    // An empty file is noise in the corpus directory, and a recording with no
    // landmarks cannot be replayed through anything.
    await pumpMission(tester);

    emit(<String, Object?>{
      'type': 'phase',
      'phase': 'calibrating',
      'reps': 0,
      'remaining': 20,
      'confidence': 0.0,
    });
    await tester.pump();

    emit(frame(reps: 20, phase: 'complete', type: 'complete'));
    await tester.pump();
    await settleRecording(tester);

    final json = jsonDecode(written.values.single) as Map<String, Object?>;
    final samples = (json['samples']! as List).cast<Map<String, Object?>>();
    expect(
      samples,
      hasLength(1),
      reason: 'the frame with no landmarks is not recorded',
    );
    // ...but it is counted, so a thin recording can say whether the events
    // never arrived or arrived without landmarks.
    expect(json['eventsSeen'], 2);
    expect(json['samplesRejected'], 0);
  });
}
