import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/calibration_controller.dart';
import 'package:reveille/domain/ports/calibration_repository.dart';
import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/personal_calibration.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart' show RepPhase;
import 'package:reveille/platform/mission_channel.dart';

/// The seam between the setup flow and the two pure pieces it drives.
///
/// The behaviour worth defending: a rejected recording writes **nothing**. A
/// bad stored calibration is worse than none at all, because the user cannot
/// tell which one they have — they only find out at 6am when the app refuses
/// to count.
class _FakeRepository implements CalibrationRepository {
  final Map<ExerciseType, PersonalThresholds> stored =
      <ExerciseType, PersonalThresholds>{};

  @override
  Future<PersonalThresholds?> get(ExerciseType exercise) async =>
      stored[exercise];

  @override
  Future<void> save(ExerciseType exercise, PersonalThresholds t) async =>
      stored[exercise] = t;

  @override
  Future<void> clear(ExerciseType exercise) async => stored.remove(exercise);

  @override
  Future<Map<ExerciseType, PersonalThresholds>> all() async => stored;
}

void main() {
  late _FakeRepository repository;

  setUp(() => repository = _FakeRepository());

  CalibrationController controller({
    ExerciseType exercise = ExerciseType.squat,
  }) => CalibrationController(repository: repository, exercise: exercise);

  MissionEvent event({double? angle, int reps = 0}) => MissionEvent(
    type: MissionEventType.phase,
    phase: RepPhase.down,
    reps: reps,
    remaining: 3 - reps,
    confidence: 0.9,
    angle: angle,
  );

  /// Feeds [reps] sinusoidal reps between [top] and [bottom].
  void record(
    CalibrationController c, {
    required double top,
    required double bottom,
    int reps = 3,
    int samplesPerRep = 20,
  }) {
    for (var i = 0; i < reps * samplesPerRep; i++) {
      c.observe(
        event(
          angle:
              top -
              (top - bottom) *
                  (1 - math.cos(2 * math.pi * i / samplesPerRep)) /
                  2,
          reps: i ~/ samplesPerRep,
        ),
      );
    }
  }

  group('recording', () {
    test('collects an angle per readable frame', () {
      final c = controller();
      record(c, top: 170, bottom: 90, reps: 2, samplesPerRep: 15);

      expect(c.sampleCount, 30);
    });

    test('skips frames with no readable angle rather than storing zero', () {
      // A zero would drag the derived range down and quietly produce a
      // threshold the user can never reach.
      final c = controller()
        ..observe(event(angle: 170))
        ..observe(event())
        ..observe(event(angle: 90));

      expect(c.sampleCount, 2);
    });

    test('tracks the highest rep count the engine reported', () {
      final c = controller()
        ..observe(event(angle: 170, reps: 1))
        ..observe(event(angle: 90, reps: 2))
        // A recalibrate mid-flow can send the count backwards; the progress
        // display should not go with it.
        ..observe(event(angle: 170, reps: 0));

      expect(c.repsSeen, 2);
    });

    test('reset clears both the samples and the count', () {
      final c = controller();
      record(c, top: 170, bottom: 90);
      c.reset();

      expect(c.sampleCount, 0);
      expect(c.repsSeen, 0);
    });
  });

  group('finishing a good recording', () {
    test('stores thresholds for that exercise', () async {
      final c = controller();
      record(c, top: 172, bottom: 84);

      final outcome = await c.finish();

      expect(outcome.succeeded, isTrue);
      expect(repository.stored[ExerciseType.squat], outcome.thresholds);
    });

    test('does not touch any other exercise', () async {
      final c = controller(exercise: ExerciseType.pushup);
      record(c, top: 168, bottom: 92);
      await c.finish();

      expect(repository.stored.keys, <ExerciseType>[ExerciseType.pushup]);
    });

    test('reports no rejection', () async {
      final c = controller();
      record(c, top: 172, bottom: 84);

      expect((await c.finish()).rejection, isNull);
    });
  });

  group('finishing a bad recording', () {
    test('writes nothing when the user stood still', () async {
      // The important one. A stored bad calibration is worse than none,
      // because the user cannot tell which they have.
      final c = controller();
      for (var i = 0; i < 60; i++) {
        c.observe(event(angle: 175));
      }

      final outcome = await c.finish();

      expect(outcome.succeeded, isFalse);
      expect(outcome.rejection, CalibrationRejection.noMovement);
      expect(repository.stored, isEmpty);
    });

    test('writes nothing when there were barely any frames', () async {
      final c = controller()..observe(event(angle: 170));

      expect((await c.finish()).rejection, CalibrationRejection.tooFewSamples);
      expect(repository.stored, isEmpty);
    });

    test('a failed retry does not overwrite an earlier good result', () async {
      // Someone recalibrating badly should keep the calibration that worked
      // rather than silently losing it.
      final good = controller();
      record(good, top: 172, bottom: 84);
      final first = (await good.finish()).thresholds;

      final bad = controller();
      for (var i = 0; i < 60; i++) {
        bad.observe(event(angle: 175));
      }
      await bad.finish();

      expect(repository.stored[ExerciseType.squat], first);
    });
  });

  group('the profile a mission runs with', () {
    test('is the personal one once calibrated', () async {
      const t = PersonalThresholds(downThreshold: 105, upThreshold: 160);
      await repository.save(ExerciseType.squat, t);

      final profile = await CalibrationController.profileFor(
        repository,
        ExerciseType.squat,
      );

      expect(profile.downThreshold, 105);
      expect(profile.upThreshold, 160);
    });

    test('is the global one when the setup flow was skipped', () async {
      // The common path: calibration is optional.
      final global = ExerciseProfile.of(ExerciseType.squat);

      final profile = await CalibrationController.profileFor(
        repository,
        ExerciseType.squat,
      );

      expect(profile.downThreshold, global.downThreshold);
      expect(profile.upThreshold, global.upThreshold);
    });

    test('falls back per exercise, not all-or-nothing', () async {
      await repository.save(
        ExerciseType.squat,
        const PersonalThresholds(downThreshold: 105, upThreshold: 160),
      );
      final globalPushup = ExerciseProfile.of(ExerciseType.pushup);

      final pushup = await CalibrationController.profileFor(
        repository,
        ExerciseType.pushup,
      );

      expect(pushup.downThreshold, globalPushup.downThreshold);
    });

    test('the derived profile is one the engine can actually run', () async {
      final c = controller();
      record(c, top: 172, bottom: 84);
      await c.finish();

      final profile = await CalibrationController.profileFor(
        repository,
        ExerciseType.squat,
      );

      expect(profile.isConsistent, isTrue);
    });
  });

  group(
    'a calibrated user can complete a mission the global profile refuses',
    () {
      test('the limited-mobility case the feature exists for', () async {
        // This user's deepest squat is 115°, well short of the global 90°
        // threshold. Uncalibrated, no rep they ever do can count.
        final global = ExerciseProfile.of(ExerciseType.squat);
        expect(115, greaterThan(global.downThreshold));

        final c = controller();
        record(c, top: 175, bottom: 115);
        final outcome = await c.finish();

        expect(outcome.succeeded, isTrue);
        expect(
          outcome.thresholds!.downThreshold,
          greaterThan(115),
          reason: 'their deepest rep must clear their own threshold',
        );
        expect(outcome.thresholds!.upThreshold, lessThan(175));
      });
    },
  );
}
