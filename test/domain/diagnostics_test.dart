import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/diagnostics.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

import 'rep_state_machine_test.dart' show squatFrame;

/// The tuning HUD's data source.
///
/// The property worth defending here is that the diagnostics are a *snapshot of
/// what the engine did*, never a second calculation. A panel that recomputes
/// can disagree with the counter it is meant to explain, and Phase 5 then goes
/// into chasing a discrepancy that exists only on screen.
/// Holds a squat pose at camera rate and returns the first verdict the timing
/// gate gives, or null if it never gives one. The gate is recorded on the one
/// frame a rep ends, so it has to be caught as it passes.
bool? timingWhile(RepStateMachine m, double angle, int from, int forMs) {
  for (var t = from; t < from + forMs; t += 33) {
    m.process(squatFrame(angle, t));
    final verdict = m.diagnostics.gates[Gate.timing];
    if (verdict != null) return verdict;
  }
  return null;
}

void main() {
  RepStateMachine squats({int repTarget = 5}) => RepStateMachine(
    profile: ExerciseProfile.of(ExerciseType.squat),
    repTarget: repTarget,
  )..begin();

  /// Drives calibration to completion and returns the next timestamp.
  int calibrate(RepStateMachine m, {int from = 0}) {
    var t = from;
    while (m.phase == RepPhase.calibrating) {
      m.process(squatFrame(175, t));
      t += 100;
      if (t > from + 10000) fail('calibration never completed');
    }
    return t;
  }

  group('the snapshot follows the engine', () {
    test('starts empty rather than pretending to have read a frame', () {
      final m = squats();

      expect(m.diagnostics.phase, RepPhase.idle);
      expect(m.diagnostics.gates, isEmpty);
      expect(m.diagnostics.primaryAngle, isNull);
    });

    test('reports the same angle the counter used, not a recomputed one', () {
      // Reading it back off the provider is the whole point: two paths to the
      // same number is two numbers that can drift.
      final m = squats();
      final t = calibrate(m);
      // Held, because landmarks are smoothed: the angle the counter uses
      // arrives over a few frames, and that is the one to report.
      timingWhile(m, 120, t, 800);

      expect(m.diagnostics.primaryAngle, closeTo(120, 1));
    });

    test('depth tracks the descent on the normalised scale', () {
      final m = squats();
      var t = calibrate(m);

      m.process(squatFrame(175, t));
      final top = m.diagnostics.depth!;
      t += 400;

      m.process(squatFrame(120, t));
      final mid = m.diagnostics.depth!;
      t += 400;

      m.process(squatFrame(70, t));
      final bottom = m.diagnostics.depth!;

      expect(top, lessThan(mid));
      expect(mid, lessThan(bottom));
      expect(bottom, 1.0);
    });

    test('carries confidence for every required landmark, no more', () {
      final m = squats();
      final t = calibrate(m);
      m.process(squatFrame(150, t, confidence: 0.87));

      final profile = ExerciseProfile.of(ExerciseType.squat);
      expect(
        m.diagnostics.landmarkConfidence.keys.toSet(),
        profile.requiredLandmarks.toSet(),
      );
      expect(m.diagnostics.landmarkConfidence[Lm.leftHip], closeTo(0.87, 1e-9));
    });
  });

  group('gates', () {
    test('a tracked frame passes the tracking gate', () {
      final m = squats();
      final t = calibrate(m);
      m.process(squatFrame(150, t));

      expect(m.diagnostics.gates[Gate.tracking], isTrue);
    });

    test('an untracked frame fails it, and reports nothing else', () {
      // Every other gate is unknowable without a usable frame. Reporting them
      // as failures would blame the athlete for the camera.
      final m = squats();
      calibrate(m);
      m.process(squatFrame(150, 5000, confidence: 0.1));

      expect(m.diagnostics.gates[Gate.tracking], isFalse);
      expect(m.diagnostics.gates.containsKey(Gate.depth), isFalse);
      expect(m.diagnostics.gates.containsKey(Gate.form), isFalse);
    });

    test('the depth gate opens only at full depth', () {
      final m = squats();
      var t = calibrate(m);

      m.process(squatFrame(120, t));
      expect(m.diagnostics.gates[Gate.depth], isFalse);

      t += 500;
      m.process(squatFrame(70, t));
      expect(m.diagnostics.gates[Gate.depth], isTrue);
    });

    test('the timing gate is absent until a rep ends', () {
      // Absent is not failed. Timing is unknowable mid-descent, and showing it
      // red for the whole way down would make red mean nothing.
      final m = squats();
      var t = calibrate(m);

      expect(timingWhile(m, 70, t, 900), isNull);

      t += 900;
      expect(timingWhile(m, 175, t, 900), isTrue);
    });

    test('a rep taken too fast fails the timing gate', () {
      final m = squats();
      var t = calibrate(m);

      timingWhile(m, 70, t, 250);
      t += 250;

      expect(timingWhile(m, 175, t, 900), isFalse);
      expect(m.reps, 0, reason: 'the gate and the count must agree');
    });

    test('a rep stalled at the bottom fails it too', () {
      final m = squats();
      final t = calibrate(m);
      final profile = ExerciseProfile.of(ExerciseType.squat);

      expect(timingWhile(m, 70, t, profile.maxRepMs + 1000), isFalse);
    });

    test('the agreement gate is true for exercises with one signal', () {
      // Squats have nothing to disagree with. Reporting the gate as failing —
      // or omitting it — would read as a fusion problem on an exercise that
      // has no fusion.
      final m = squats();
      final t = calibrate(m);
      m.process(squatFrame(150, t));

      expect(m.diagnostics.gates[Gate.agreement], isTrue);
    });
  });

  group('the gate keys', () {
    test('Gate.all lists every key the engine can emit', () {
      final m = squats();
      var t = calibrate(m);
      final seen = <String>{};

      for (final angle in <double>[175, 120, 70, 175, 70, 175]) {
        m.process(squatFrame(angle, t));
        seen.addAll(m.diagnostics.gates.keys);
        t += 600;
      }

      expect(seen.difference(Gate.all.toSet()), isEmpty);
    });

    test('the keys are stable strings, because they cross the channel', () {
      expect(Gate.tracking, 'tracking');
      expect(Gate.depth, 'depth');
      expect(Gate.timing, 'timing');
      expect(Gate.form, 'form');
      expect(Gate.agreement, 'agreement');
    });
  });

  group('single-angle exercises', () {
    test('carry no fusion signals and no side lock', () {
      // Showing an empty signals block for a squat would imply the fusion path
      // exists and produced nothing, rather than not applying at all.
      final m = squats();
      final t = calibrate(m);
      m.process(squatFrame(150, t));

      expect(m.diagnostics.signals, isEmpty);
      expect(m.diagnostics.displacement, isNull);
      expect(m.diagnostics.lockedSide, isNull);
      expect(m.diagnostics.sideMargin, isNull);
    });
  });

  group('landmark labels', () {
    test('every required landmark of every exercise has a short label', () {
      // A HUD row reading "#27" is a row nobody can act on at 6am.
      for (final type in ExerciseType.values) {
        for (final index in ExerciseProfile.of(type).requiredLandmarks) {
          expect(
            Lm.shortNames.containsKey(index),
            isTrue,
            reason: 'landmark $index has no short label (${type.name})',
          );
        }
      }
    });

    test('an unknown index falls back to the index rather than throwing', () {
      expect(Lm.label(99), '#99');
    });
  });
}
