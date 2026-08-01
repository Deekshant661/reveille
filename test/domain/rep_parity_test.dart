import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// Runs the shared parity fixture against the Dart reference implementation.
///
/// The same file is consumed by the Kotlin port in P2-7 and the Swift port in
/// P3-5. All three must produce identical rep counts and hint sequences.
///
/// This test is the least interesting of the three, since the fixture was
/// generated from the behaviour of this very implementation. It is still worth
/// having: it pins the expectations so a later change to the Dart engine cannot
/// silently drift away from what the ports were built against. When it fails,
/// the question is whether the change was intended — and if so, the fixture is
/// regenerated and both ports re-verified, deliberately.
void main() {
  late Map<String, Object?> fixture;

  setUpAll(() {
    final file = File('test/fixtures/rep_parity.json');
    expect(
      file.existsSync(),
      isTrue,
      reason: 'run: dart run tool/generate_parity_fixture.dart',
    );
    fixture = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  });

  /// Expands a fixture frame into the samples it stands for.
  List<PoseFrame> expand(Map<String, Object?> raw) {
    final t = raw['t']! as int;
    final repeat = raw['repeat'] as int? ?? 1;
    final stepMs = raw['stepMs'] as int? ?? 33;

    final landmarks = (raw['landmarks']! as List)
        .cast<List<Object?>>()
        .map(
          (l) => Landmark(
            x: (l[0]! as num).toDouble(),
            y: (l[1]! as num).toDouble(),
            confidence: (l[2]! as num).toDouble(),
          ),
        )
        .toList();

    return List<PoseFrame>.generate(
      repeat,
      (i) => PoseFrame(landmarks: landmarks, timestampMs: t + i * stepMs),
    );
  }

  test('the fixture is well formed', () {
    expect(fixture['version'], 1);
    expect(fixture['landmarkCount'], Lm.count);
    expect(fixture['landmarkFormat'], <String>['x', 'y', 'confidence']);

    final cases = fixture['cases']! as List;
    expect(
      cases.length,
      greaterThanOrEqualTo(15),
      reason: 'a thin fixture lets a broken port pass',
    );
  });

  test('the fixture carries coordinates, not pre-computed angles', () {
    // If it supplied angles, a port with broken angle maths would never be
    // asked to compute one and would pass regardless. This is the property
    // that makes the fixture worth anything.
    final first = (fixture['cases']! as List).first as Map<String, Object?>;
    final frame = (first['frames']! as List).first as Map<String, Object?>;
    final landmarks = frame['landmarks']! as List;

    expect(landmarks, hasLength(Lm.count));
    expect((landmarks.first as List), hasLength(3));
    expect(frame.containsKey('angle'), isFalse);
    expect(frame.containsKey('depth'), isFalse);
  });

  test('the adversarial cases the ports most need are present', () {
    // A fixture of nothing but clean reps is the failure mode this guards
    // against: it would pass a port with no hysteresis, no timing gates and
    // no confidence gating at all.
    final names = (fixture['cases']! as List)
        .cast<Map<String, Object?>>()
        .map((c) => c['name']! as String)
        .join('\n');

    for (final needle in <String>[
      'jitter',
      'dropout',
      'too-fast',
      'stall',
      'shallow',
      'Standing still',
    ]) {
      expect(
        names.toLowerCase(),
        contains(needle.toLowerCase()),
        reason: 'the fixture needs a "$needle" case',
      );
    }
  });

  test('every hint the fixture expects is a real contract key', () {
    for (final raw
        in (fixture['cases']! as List).cast<Map<String, Object?>>()) {
      for (final hint in (raw['expectedHints']! as List).cast<String>()) {
        expect(
          Hint.all,
          contains(hint),
          reason: '"$hint" in case "${raw['name']}" is not a known hint key',
        );
      }
    }
  });

  test('the fixture exercises more than one hint key', () {
    final hints = <String>{
      for (final raw
          in (fixture['cases']! as List).cast<Map<String, Object?>>())
        ...(raw['expectedHints']! as List).cast<String>(),
    };

    expect(
      hints,
      containsAll(<String>[
        'not_deep_enough',
        'too_fast',
        'too_slow',
        'out_of_frame',
        'no_person',
        'back_not_straight',
      ]),
      reason: 'each hint a port can get wrong needs a case',
    );
  });

  group('the reference implementation satisfies its own fixture', () {
    test('every case', () {
      final cases = (fixture['cases']! as List).cast<Map<String, Object?>>();
      final failures = <String>[];

      for (final raw in cases) {
        final name = raw['name']! as String;
        final exercise = ExerciseType.fromWire(raw['exercise']! as String);

        final sm = RepStateMachine(
          profile: ExerciseProfile.of(exercise),
          repTarget: raw['repTarget']! as int,
        )..begin();

        // Collapse consecutive identical hints: the fixture records hint
        // changes, because a hint is the currently displayed state rather
        // than a log, and a per-frame sequence would depend on frame rate.
        final hints = <String>[];
        for (final frameJson
            in (raw['frames']! as List).cast<Map<String, Object?>>()) {
          for (final frame in expand(frameJson)) {
            final hint = sm.process(frame)?.hint;
            if (hint != null && (hints.isEmpty || hints.last != hint)) {
              hints.add(hint);
            }
          }
        }

        final expectedReps = raw['expectedReps']! as int;
        final expectedHints = (raw['expectedHints']! as List).cast<String>();

        if (sm.reps != expectedReps) {
          failures.add('$name: expected $expectedReps reps, got ${sm.reps}');
        }
        if (!_sameSequence(hints, expectedHints)) {
          failures.add('$name: expected hints $expectedHints, got $hints');
        }
      }

      expect(failures, isEmpty, reason: failures.join('\n'));
    });
  });
}

bool _sameSequence(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
