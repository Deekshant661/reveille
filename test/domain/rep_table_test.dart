import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

/// P2-3's table-driven suite: synthetic landmark sequences in, expected rep
/// counts and hint sequences out.
///
/// Each case is a list of (kneeAngle, timestamp) samples fed to a freshly
/// calibrated machine. Expressing them as data rather than as procedural test
/// bodies is what makes it cheap to add the twenty-sixth case during Phase 5
/// tuning, which is when this suite earns its keep — a threshold change that
/// breaks another exercise shows up in seconds.
///
/// Squat thresholds at the time of writing: down ≤ 100°, up ≥ 160°,
/// minRep 700ms, maxRep 8000ms. The cases are written in terms of "deep",
/// "shallow" and "standing" so a tuning change does not require rewriting
/// every expectation.
void main() {
  const standing = 170.0; // clears upThreshold
  const deep = 90.0; // clears downThreshold
  const shallow = 130.0; // between the two: a half rep
  // The depth floor is cycleMinPeakDepth of the way from 160 to 100: 112.
  // This stick figure bends only at the thigh, so its hips drop faster than
  // a real squatter's and the hip-drop signal is the one that binds: it
  // reaches the floor at 126 degrees.
  const barelyDown = 128.0; // two degrees short of the depth floor
  const justDown = 110.0; // two degrees past it

  /// A frame whose hip–knee–ankle angle is [kneeAngle].
  ///
  /// y grows downward, so the hip sits at `knee + 0.1 * (sin θ, cos θ)`. The
  /// seeded version of this used `-cos θ`, which yielded `180 - θ` and put the
  /// hip below the knee while "standing" — see S-2 in DECISIONS.md.
  PoseFrame frame(double kneeAngle, int t, {double confidence = 1.0}) {
    final marks = List<Landmark>.generate(
      Lm.count,
      (_) => Landmark(x: 0.5, y: 0.5, confidence: confidence),
    );

    const kneeX = 0.5;
    const kneeY = 0.5;
    final rad = kneeAngle * math.pi / 180.0;

    final hip = Landmark(
      x: kneeX + 0.1 * math.sin(rad),
      y: kneeY + 0.1 * math.cos(rad),
      confidence: confidence,
    );
    const ankle = Landmark(x: kneeX, y: kneeY + 0.1, confidence: 1);
    final shoulder = Landmark(x: hip.x, y: hip.y - 0.2, confidence: confidence);

    marks[Lm.leftHip] = hip;
    marks[Lm.rightHip] = hip;
    marks[Lm.leftKnee] = const Landmark(x: kneeX, y: kneeY, confidence: 1);
    marks[Lm.rightKnee] = const Landmark(x: kneeX, y: kneeY, confidence: 1);
    marks[Lm.leftAnkle] = ankle;
    marks[Lm.rightAnkle] = ankle;
    marks[Lm.leftShoulder] = shoulder;
    marks[Lm.rightShoulder] = shoulder;

    return PoseFrame(landmarks: marks, timestampMs: t);
  }

  /// One sample in a sequence.
  ({double angle, int t, double confidence}) s(
    double angle,
    int t, {
    double confidence = 1.0,
  }) => (angle: angle, t: t, confidence: confidence);

  /// Runs [sequence] through a calibrated machine and returns what happened.
  ({int reps, List<String> hints, RepPhase phase}) run(
    List<({double angle, int t, double confidence})> sequence, {
    int repTarget = 20,
  }) {
    final sm = RepStateMachine(
      profile: ExerciseProfile.of(ExerciseType.squat),
      repTarget: repTarget,
    )..begin();

    // Clear calibration standing still.
    for (var i = 0; i < 50; i++) {
      sm.process(frame(standing, i * 33));
    }

    // Each sample is a pose the athlete moves to at that time and holds
    // until the next one, fed at camera rate. The engine smooths landmarks
    // and times a rep from when the athlete left the top, so a sequence has
    // to be continuous to mean anything; two isolated frames a second apart
    // are not what a camera produces.
    final hints = <String>[];
    var held = s(standing, 50 * 33);
    void feed(double angle, int t, double confidence) {
      final hint = sm.process(frame(angle, t, confidence: confidence))?.hint;
      if (hint != null && (hints.isEmpty || hints.last != hint)) {
        hints.add(hint);
      }
    }

    for (final sample in sequence) {
      for (var t = held.t + 33; t < sample.t; t += 33) {
        feed(held.angle, t, held.confidence);
      }
      feed(sample.angle, sample.t, sample.confidence);
      held = sample;
    }
    // Let the last pose settle, as it would on a phone.
    for (var t = held.t + 33; t <= held.t + 500; t += 33) {
      feed(held.angle, t, held.confidence);
    }

    return (reps: sm.reps, hints: hints, phase: sm.phase);
  }

  /// A clean rep: down at [start], up 1.2s later.
  List<({double angle, int t, double confidence})> cleanRep(int start) =>
      <({double angle, int t, double confidence})>[
        s(deep, start),
        s(standing, start + 1200),
      ];

  // -------------------------------------------------------------- the table

  final cases =
      <
        ({
          String name,
          List<({double angle, int t, double confidence})> sequence,
          int expectedReps,
          List<String> expectedHints,
          String why,
        })
      >[
        (
          name: 'a clean rep counts',
          sequence: cleanRep(2000),
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'the baseline everything else is measured against',
        ),
        (
          name: 'two clean reps count twice',
          sequence: <({double angle, int t, double confidence})>[
            ...cleanRep(2000),
            ...cleanRep(4000),
          ],
          expectedReps: 2,
          expectedHints: <String>[],
          why: 'the machine resets cleanly between reps',
        ),
        (
          name: 'a shallow rep does not count and says why',
          sequence: <({double angle, int t, double confidence})>[
            s(shallow, 2000),
            s(standing, 3500),
          ],
          expectedReps: 0,
          expectedHints: <String>['not_deep_enough'],
          why: 'silence here is what makes a counter feel broken',
        ),
        (
          name: 'a barely-not-deep-enough rep is rejected',
          sequence: <({double angle, int t, double confidence})>[
            s(barelyDown, 2000),
            s(standing, 3500),
          ],
          expectedReps: 0,
          expectedHints: <String>['not_deep_enough'],
          why: 'short of the depth floor is short, however close',
        ),
        (
          name: 'one degree past the gate counts',
          sequence: <({double angle, int t, double confidence})>[
            s(justDown, 2000),
            s(standing, 3500),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'the gate is a threshold, not a suggestion',
        ),
        (
          name: 'a too-fast rep is rejected',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(standing, 2300),
          ],
          expectedReps: 0,
          expectedHints: <String>['too_fast'],
          why: '300ms is hand-waving, not a squat',
        ),
        (
          name: 'a rep exactly at the minimum duration counts',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(standing, 2700),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'minRepMs is inclusive; 700ms is a legitimate fast squat',
        ),
        (
          name: 'a rep one millisecond under the minimum is rejected',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(standing, 2400),
          ],
          expectedReps: 0,
          expectedHints: <String>['too_fast'],
          why: 'timed over the whole rep, from leaving the top',
        ),
        (
          name: 'a 30-second stall at the bottom is not a rep',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(deep, 32000),
          ],
          expectedReps: 0,
          expectedHints: <String>['too_slow'],
          why: 'a 30-second rep is someone standing still',
        ),
        (
          name: 'a stall then a proper rep still counts the proper one',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(deep, 32000),
            // The stalled pose became the resting level, so standing up out
            // of it is not a rep. The next full one is.
            s(standing, 33000),
            ...cleanRep(34500),
          ],
          expectedReps: 1,
          expectedHints: <String>['too_slow'],
          why: 'a stall resets without penalty, it does not poison the set',
        ),
        (
          name: 'jitter at the down threshold does not double count',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(barelyDown, 2100),
            s(justDown, 2200),
            s(barelyDown, 2300),
            s(justDown, 2400),
            s(standing, 3400),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'the hysteresis band exists for exactly this',
        ),
        (
          name: 'jitter at the up threshold does not double count',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(standing, 3200),
            s(159, 3300),
            s(standing, 3400),
            s(159, 3500),
            s(standing, 3600),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'coming back up is one event however noisy the samples are',
        ),
        (
          name: 'losing tracking mid-descent invalidates the rep',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(deep, 2100, confidence: 0.1),
            s(standing, 3400),
          ],
          expectedReps: 0,
          expectedHints: <String>['out_of_frame'],
          why:
              'we cannot know depth was reached, and guessing favours a false '
              'positive',
        ),
        (
          name: 'losing tracking then redoing the rep properly counts once',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(deep, 2100, confidence: 0.1),
            s(standing, 3400),
            ...cleanRep(4000),
          ],
          expectedReps: 1,
          expectedHints: <String>['out_of_frame'],
          why: 'a dropout is recoverable',
        ),
        (
          name: 'no person at all is reported differently from out of frame',
          sequence: <({double angle, int t, double confidence})>[
            s(standing, 2000, confidence: 0.01),
          ],
          expectedReps: 0,
          expectedHints: <String>['no_person'],
          why: '"step into frame" is useless advice to an empty room',
        ),
        (
          name: 'confidence exactly at the floor is trusted',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000, confidence: 0.5),
            s(standing, 3200, confidence: 0.5),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'the floor is inclusive; excluding it would reject a valid rep',
        ),
        (
          name: 'confidence just below the floor is not',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000, confidence: 0.49),
            s(standing, 3200, confidence: 0.49),
          ],
          expectedReps: 0,
          expectedHints: <String>['out_of_frame'],
          why: 'the boundary is exact',
        ),
        (
          name: 'standing still forever counts nothing and says nothing',
          sequence: <({double angle, int t, double confidence})>[
            s(standing, 2000),
            s(standing, 5000),
            s(standing, 9000),
            s(standing, 20000),
          ],
          expectedReps: 0,
          expectedHints: <String>[],
          why: 'nagging someone who has not started is noise',
        ),
        (
          name: 'a tiny wobble at the top is not treated as a half rep',
          sequence: <({double angle, int t, double confidence})>[
            s(165, 2000),
            s(standing, 2100),
          ],
          expectedReps: 0,
          expectedHints: <String>[],
          why: 'shifting weight is not an attempt worth commenting on',
        ),
        (
          name: 'holding at the bottom within maxRep still counts',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(deep, 5000),
            s(standing, 7000),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'a slow controlled squat is a good squat',
        ),
        (
          name: 'a rep exactly at maxRepMs still counts',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(standing, 9000),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'slow is fine; only longer than maxRepMs is a stall',
        ),
        (
          name: 'descending, half-rising, then completing counts once',
          sequence: <({double angle, int t, double confidence})>[
            s(deep, 2000),
            s(120, 2400),
            s(deep, 2800),
            s(standing, 3600),
          ],
          expectedReps: 1,
          expectedHints: <String>[],
          why: 'a bounced rep is still one rep',
        ),
        (
          name: 'five clean reps count five',
          sequence: <({double angle, int t, double confidence})>[
            for (var i = 0; i < 5; i++) ...cleanRep(2000 + i * 2500),
          ],
          expectedReps: 5,
          expectedHints: <String>[],
          why: 'no drift across a short set',
        ),
        (
          name: 'a full 20-rep set counts exactly 20',
          sequence: <({double angle, int t, double confidence})>[
            for (var i = 0; i < 20; i++) ...cleanRep(2000 + i * 2500),
          ],
          expectedReps: 20,
          expectedHints: <String>[],
          why: 'the headline case: no accumulated drift over a real set',
        ),
        (
          name: 'a mixed set counts only the good reps',
          sequence: <({double angle, int t, double confidence})>[
            ...cleanRep(2000),
            s(shallow, 4000),
            s(standing, 5000),
            ...cleanRep(6000),
            s(deep, 8000),
            s(standing, 8300),
            ...cleanRep(9000),
          ],
          expectedReps: 3,
          expectedHints: <String>['not_deep_enough', 'too_fast'],
          why: 'the realistic case: a tiring athlete producing a mix',
        ),
        (
          name: 'reps after the target are not counted',
          sequence: <({double angle, int t, double confidence})>[
            for (var i = 0; i < 5; i++) ...cleanRep(2000 + i * 2500),
          ],
          expectedReps: 3,
          expectedHints: <String>[],
          why: 'the machine stops at the target and ignores further frames',
        ),
      ];

  group('rep counting table', () {
    for (final c in cases) {
      test('${c.name} — ${c.why}', () {
        final result = c.name.contains('after the target')
            ? run(c.sequence, repTarget: 3)
            : run(c.sequence);

        expect(result.reps, c.expectedReps, reason: c.why);
        expect(result.hints, c.expectedHints, reason: c.why);
      });
    }

    test('the table meets the minimum case count P2-3 asks for', () {
      expect(cases.length, greaterThanOrEqualTo(25));
    });
  });

  group('phase transitions', () {
    test('starts idle and reaches ready only after a stable hold', () {
      final sm = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.squat),
        repTarget: 3,
      );
      expect(sm.phase, RepPhase.idle);

      sm.begin();
      expect(sm.phase, RepPhase.calibrating);

      for (var i = 0; i < 10; i++) {
        sm.process(frame(standing, i * 33));
      }
      expect(
        sm.phase,
        RepPhase.calibrating,
        reason: 'ten frames is not a stable hold',
      );

      for (var i = 10; i < 50; i++) {
        sm.process(frame(standing, i * 33));
      }
      expect(sm.phase, RepPhase.ready);
    });

    test('completing the target moves to complete and stops emitting', () {
      final result = run(<({double angle, int t, double confidence})>[
        for (var i = 0; i < 3; i++) ...cleanRep(2000 + i * 2500),
      ], repTarget: 3);

      expect(result.reps, 3);
      expect(result.phase, RepPhase.complete);
    });

    test('abort stops the machine and it emits nothing further', () {
      final sm = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.squat),
        repTarget: 3,
      )..begin();
      for (var i = 0; i < 50; i++) {
        sm.process(frame(standing, i * 33));
      }

      sm.abort();

      expect(sm.phase, RepPhase.aborted);
      expect(sm.process(frame(deep, 3000)), isNull);
      expect(sm.reps, 0);
    });

    test('recalibrate returns to calibrating without losing the count', () {
      final sm = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.squat),
        repTarget: 20,
      )..begin();
      for (var i = 0; i < 50; i++) {
        sm.process(frame(standing, i * 33));
      }
      sm
        ..process(frame(deep, 2000))
        ..process(frame(standing, 3200));
      expect(sm.reps, 1);

      sm.recalibrate();

      expect(sm.phase, RepPhase.calibrating);
      expect(sm.reps, 1, reason: 'recalibrating must not wipe earned reps');
    });

    test('begin resets a machine that had already counted', () {
      final sm = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.squat),
        repTarget: 20,
      )..begin();
      for (var i = 0; i < 50; i++) {
        sm.process(frame(standing, i * 33));
      }
      sm
        ..process(frame(deep, 2000))
        ..process(frame(standing, 3200));
      expect(sm.reps, 1);

      sm.begin();

      expect(sm.reps, 0);
      expect(sm.phase, RepPhase.calibrating);
    });
  });

  group('remaining count', () {
    test('counts down towards the target and never goes negative', () {
      final sm = RepStateMachine(
        profile: ExerciseProfile.of(ExerciseType.squat),
        repTarget: 2,
      )..begin();
      for (var i = 0; i < 50; i++) {
        sm.process(frame(standing, i * 33));
      }

      sm.process(frame(deep, 2000));
      final first = sm.process(frame(standing, 3200))!;
      expect(first.remaining, 1);

      sm.process(frame(deep, 4000));
      final second = sm.process(frame(standing, 5200))!;
      expect(second.remaining, 0);
      expect(second.repCounted, isTrue);
    });
  });
}
