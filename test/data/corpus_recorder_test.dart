import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/data/corpus_recorder.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/domain/rep/joint_angle.dart';

/// P2-19's verification: the writer rejects any payload containing image data.
///
/// `CLAUDE.md` forbids writing a camera frame to disk "not to cache, not to a
/// temp file, not 'just for debugging'". This recorder *is* the "just for
/// debugging", so the rule is enforced in code rather than remembered — and
/// these tests are what make that enforcement real rather than a comment.
void main() {
  List<double> landmarks({double value = 0.5}) =>
      List<double>.filled(Lm.count * 3, value);

  late List<(String, String)> written;

  CorpusRecorder recorder({ExerciseType exercise = ExerciseType.pushup}) =>
      CorpusRecorder(
        exercise: exercise,
        write: (name, contents) async => written.add((name, contents)),
      );

  setUp(() => written = <(String, String)>[]);

  final startedAt = DateTime.utc(2026, 8, 2, 6, 30, 15);

  group('it refuses anything that is not landmarks', () {
    test('raw image bytes', () {
      // The exact thing the privacy rule forbids reaching disk.
      final jpeg = Uint8List.fromList(
        List<int>.generate(Lm.count * 3, (i) => (i * 7) % 256),
      );

      final result = CorpusRecorder.validate(jpeg);

      expect(result.isErr, isTrue);
    });

    test('a byte array that happens to be the right length', () {
      // Length alone is not the check. Bytes are 0..255, and the range gate is
      // what catches them.
      final bytes = List<int>.filled(Lm.count * 3, 200);

      expect(CorpusRecorder.validate(bytes).isErr, isTrue);
    });

    test('a base64 string', () {
      final encoded = base64Encode(<int>[1, 2, 3, 4]);

      expect(CorpusRecorder.validate(<Object?>[encoded]).isErr, isTrue);
    });

    test('a nested list — a frame as rows of pixels', () {
      final rows = List<Object?>.generate(Lm.count * 3, (_) => <int>[0, 0, 0]);

      expect(
        CorpusRecorder.validate(rows).errorOrNull,
        CorpusRejection.notLandmarks,
      );
    });

    test('a map, whatever it claims to be', () {
      expect(
        CorpusRecorder.validate(<Object?>[
          <String, Object?>{'jpeg': 'x'},
        ]).isErr,
        isTrue,
      );
    });

    test('booleans, which are not numbers however Dart feels about it', () {
      final payload = <Object?>[...landmarks(), true]..removeAt(0);

      expect(
        CorpusRecorder.validate(payload).errorOrNull,
        CorpusRejection.notLandmarks,
      );
    });

    test('NaN and infinity', () {
      final withNan = landmarks()..[4] = double.nan;
      final withInf = landmarks()..[9] = double.infinity;

      expect(CorpusRecorder.validate(withNan).isErr, isTrue);
      expect(CorpusRecorder.validate(withInf).isErr, isTrue);
    });

    test('coordinates outside the normalised range', () {
      // Pixel coordinates rather than normalised ones. Not image data, but not
      // what the corpus is for either, and silently storing them would produce
      // a file that looks valid and trains nothing.
      final pixels = landmarks()..[0] = 480;

      expect(
        CorpusRecorder.validate(pixels).errorOrNull,
        CorpusRejection.outOfRange,
      );
    });

    test('a joint just outside the frame is kept, not dropped', () {
      // ML Kit estimates joints it cannot see and can place them off the
      // edge. Rejecting the whole frame for one of them lost about a fifth
      // of a recorded probe, and far more in sessions where a limb hangs off
      // the side — which are exactly the sessions worth studying.
      final offEdge = landmarks()
        ..[0] = -0.08
        ..[1] = 1.12;

      expect(CorpusRecorder.validate(offEdge).isOk, isTrue);
    });

    test('the wrong number of values', () {
      expect(
        CorpusRecorder.validate(<Object?>[0.1, 0.2, 0.3]).errorOrNull,
        CorpusRejection.wrongLandmarkCount,
      );
      expect(
        CorpusRecorder.validate(<Object?>[...landmarks(), 0.5]).errorOrNull,
        CorpusRejection.wrongLandmarkCount,
      );
    });

    test('a rejected sample is not buffered', () {
      // The check would be worthless if the payload landed in the buffer and
      // only the return value complained.
      final r = recorder();

      r.add(
        timestampMs: 0,
        landmarks: List<int>.filled(Lm.count * 3, 200),
        groundTruthReps: 0,
      );

      expect(r.sampleCount, 0);
    });
  });

  group('it accepts real landmarks', () {
    test('a full frame of normalised triples', () {
      expect(CorpusRecorder.validate(landmarks()).isOk, isTrue);
    });

    test('the boundary values, which are legitimate', () {
      expect(CorpusRecorder.validate(landmarks(value: 0)).isOk, isTrue);
      expect(CorpusRecorder.validate(landmarks(value: 1)).isOk, isTrue);
    });

    test('integers, which the channel codec may hand back for 0 and 1', () {
      final mixed = <Object?>[...landmarks()]
        ..[0] = 0
        ..[1] = 1;

      expect(CorpusRecorder.validate(mixed).isOk, isTrue);
    });
  });

  group('what gets written', () {
    test('nothing at all when no samples were recorded', () async {
      // An empty file reads as a failed set rather than a set that never
      // happened, which is a worse thing to find during Phase 5.
      final r = recorder();

      expect(await r.save(startedAt: startedAt), isFalse);
      expect(written, isEmpty);
    });

    test('the samples, the exercise and the topology size', () async {
      final r = recorder()
        ..add(timestampMs: 100, landmarks: landmarks(), groundTruthReps: 0)
        ..add(timestampMs: 200, landmarks: landmarks(), groundTruthReps: 1);

      expect(await r.save(startedAt: startedAt), isTrue);

      final json = jsonDecode(written.single.$2) as Map<String, Object?>;
      expect(json['exercise'], 'pushup');
      expect(json['landmarkCount'], Lm.count);
      expect((json['samples']! as List<Object?>), hasLength(2));
    });

    test('the human count, kept separate from the engine count', () async {
      // They are the two numbers being compared. Merging them would destroy
      // the only thing the corpus is for.
      final r = recorder()
        ..add(
          timestampMs: 100,
          landmarks: landmarks(),
          groundTruthReps: 3,
          engineReps: 2,
        );
      await r.save(startedAt: startedAt);

      final samples =
          (jsonDecode(written.single.$2) as Map<String, Object?>)['samples']!
              as List<Object?>;
      final first = samples.first! as Map<String, Object?>;

      expect(first['truth'], 3);
      expect(first['engine'], 2);
    });

    test('no key in the file resembles image data', () async {
      // A blunt check on the written bytes, deliberately. It survives fields
      // being added to CorpusSample by someone who did not read this file.
      final r = recorder()
        ..add(timestampMs: 100, landmarks: landmarks(), groundTruthReps: 0);
      await r.save(startedAt: startedAt);

      final contents = written.single.$2.toLowerCase();
      for (final banned in <String>[
        'image',
        'jpeg',
        'jpg',
        'png',
        'yuv',
        'bitmap',
        'frame',
        'pixel',
        'base64',
      ]) {
        expect(
          contents.contains(banned),
          isFalse,
          reason: 'the corpus file mentions "$banned"',
        );
      }
    });

    test('the filename carries the exercise and the start time', () async {
      final r = recorder(exercise: ExerciseType.squat)
        ..add(timestampMs: 0, landmarks: landmarks(), groundTruthReps: 0);
      await r.save(startedAt: startedAt);

      expect(written.single.$1, 'corpus-squat-2026-08-02T06-30-15.json');
    });

    test('two sets in one morning do not overwrite each other', () {
      final first = CorpusRecorder.filenameFor(ExerciseType.pushup, startedAt);
      final second = CorpusRecorder.filenameFor(
        ExerciseType.pushup,
        startedAt.add(const Duration(minutes: 4)),
      );

      expect(first, isNot(second));
    });

    test('the filename has no colons, which some filesystems refuse', () {
      expect(
        CorpusRecorder.filenameFor(ExerciseType.pushup, startedAt),
        isNot(contains(':')),
      );
    });
  });

  group('bounds', () {
    test('a screen left open overnight cannot fill the disk', () {
      final r = recorder();

      for (var i = 0; i < CorpusRecorder.maxSamples + 500; i++) {
        r.add(timestampMs: i, landmarks: landmarks(), groundTruthReps: 0);
      }

      expect(r.sampleCount, CorpusRecorder.maxSamples);
    });

    test('the cap is long enough to be irrelevant to a real set', () {
      // 10Hz is the channel's throttle, so this is fifteen minutes.
      expect(CorpusRecorder.maxSamples / 10, greaterThan(60 * 5));
    });

    test('clear empties the buffer', () {
      final r = recorder()
        ..add(timestampMs: 0, landmarks: landmarks(), groundTruthReps: 0)
        ..clear();

      expect(r.sampleCount, 0);
    });
  });
}
