import 'dart:convert';

import '../core/log.dart';
import '../core/result.dart';
import '../domain/models/mission.dart';
import '../domain/rep/joint_angle.dart';

/// Why a sample was refused.
enum CorpusRejection {
  /// The payload carried something that was not a landmark triple — most
  /// importantly image bytes.
  notLandmarks,

  /// The landmark list was the wrong length for the 33-point topology.
  wrongLandmarkCount,

  /// A coordinate or confidence fell outside 0..1.
  outOfRange,
}

/// One frame of the corpus.
class CorpusSample {
  const CorpusSample({
    required this.timestampMs,
    required this.landmarks,
    required this.groundTruthReps,
    this.engineReps = 0,
  });

  final int timestampMs;

  /// Flattened `[x, y, confidence] * 33`, normalised 0..1.
  final List<double> landmarks;

  /// Reps the human has tapped so far. The label the corpus exists for — the
  /// engine's own count is what we are trying to check, so it cannot be the
  /// ground truth.
  final int groundTruthReps;

  final int engineReps;

  Map<String, Object?> toJson() => <String, Object?>{
    't': timestampMs,
    'lm': landmarks,
    'truth': groundTruthReps,
    'engine': engineReps,
  };
}

/// Writes landmark sequences for Phase 5 tuning.
///
/// **Landmarks only. Never a frame, never an image, never a byte array.** That
/// is not a style preference — `CLAUDE.md` states that no camera frame is ever
/// written to disk, "not to cache, not to a temp file, not 'just for
/// debugging'", and this class is exactly the "just for debugging" that would
/// otherwise be the exception. So the rule is enforced in code rather than
/// trusted: [validate] rejects anything that is not 99 finite numbers in 0..1,
/// which no encoding of an image can satisfy.
///
/// Debug-only. The screen that drives it is compiled out of release, and
/// nothing in `lib/` outside `lib/ui/screens/debug/` refers to it.
class CorpusRecorder {
  CorpusRecorder({required this.write, required this.exercise});

  /// Injected so the recorder is testable without a filesystem, and so the
  /// only code that knows a path exists is the screen.
  final Future<void> Function(String filename, String contents) write;

  final ExerciseType exercise;

  final List<CorpusSample> _samples = <CorpusSample>[];

  /// Every mission event the Dart side received, whether or not it carried
  /// landmarks worth keeping.
  ///
  /// Recorded because two sessions came back with 42 and 8 samples for 75 and
  /// 100 seconds while the engine's own rep count kept climbing, and the file
  /// could not say whether the events never arrived or arrived empty. A
  /// sample count alone cannot tell those apart; this can.
  int eventsSeen = 0;

  int get sampleCount => _samples.length;

  /// Frames refused by [validate]. Part of the file, so a thin recording says
  /// why it is thin.
  int get rejectedCount => _rejected;

  int _rejected = 0;

  /// How many samples one recording may hold.
  ///
  /// At the channel's 10Hz that is fifteen minutes, far more than any set. The
  /// cap exists so a screen left open overnight cannot fill the disk.
  static const int maxSamples = 9000;

  /// How far outside the frame a landmark may sit and still be recorded.
  ///
  /// ML Kit estimates joints it cannot see, and reports them in image
  /// coordinates that can fall outside the image — so normalising gives
  /// values a little below 0 or above 1. The first range check was a strict
  /// 0..1 and threw the **whole frame** away for one such joint: a recorded
  /// probe lost 97 of 498 events that way, about one frame in five, and the
  /// sessions where a limb hangs off the edge lose far more than that.
  ///
  /// Half a frame of slack either way keeps the guard that matters. The point
  /// of this check is that no encoding of an image can masquerade as 99
  /// finite numbers in a tight bounded range, and -0.5..1.5 is still that.
  static const double _lowestCoordinate = -0.5;
  static const double _highestCoordinate = 1.5;

  /// Expected flattened length: 33 landmarks × (x, y, confidence).
  static const int expectedLength = Lm.count * 3;

  /// Checks a payload before it is allowed anywhere near the buffer.
  ///
  /// Deliberately strict about *shape* rather than trying to recognise image
  /// formats. A whitelist of "99 finite doubles in 0..1" cannot be satisfied
  /// by JPEG bytes, a PNG, a YUV plane, or a base64 string, and it does not
  /// need updating when a new image format appears.
  static Result<void, CorpusRejection> validate(List<Object?> payload) {
    if (payload.length != expectedLength) {
      return const Err<void, CorpusRejection>(
        CorpusRejection.wrongLandmarkCount,
      );
    }

    for (final value in payload) {
      if (value is! num || value is bool) {
        return const Err<void, CorpusRejection>(CorpusRejection.notLandmarks);
      }
      final d = value.toDouble();
      if (d.isNaN || d.isInfinite) {
        return const Err<void, CorpusRejection>(CorpusRejection.notLandmarks);
      }
      if (d < _lowestCoordinate || d > _highestCoordinate) {
        return const Err<void, CorpusRejection>(CorpusRejection.outOfRange);
      }
    }

    return const Ok<void, CorpusRejection>(null);
  }

  /// Adds one frame. Returns the rejection reason if it was refused.
  Result<void, CorpusRejection> add({
    required int timestampMs,
    required List<Object?> landmarks,
    required int groundTruthReps,
    int engineReps = 0,
  }) {
    final verdict = validate(landmarks);
    if (verdict case Err<void, CorpusRejection>(:final error)) {
      _rejected++;
      AppLog.warn('Corpus sample rejected: ${error.name}', name: 'corpus');
      return verdict;
    }

    if (_samples.length >= maxSamples) {
      return const Ok<void, CorpusRejection>(null);
    }

    _samples.add(
      CorpusSample(
        timestampMs: timestampMs,
        landmarks: landmarks.cast<num>().map((n) => n.toDouble()).toList(),
        groundTruthReps: groundTruthReps,
        engineReps: engineReps,
      ),
    );
    return const Ok<void, CorpusRejection>(null);
  }

  void clear() => _samples.clear();

  /// The recording as JSON. Exposed separately from [save] so a test can read
  /// what would be written without a filesystem.
  String encode({required DateTime startedAt}) => jsonEncode(<String, Object?>{
    'version': 1,
    'exercise': exercise.wireName,
    'startedAt': startedAt.toUtc().toIso8601String(),
    'landmarkCount': Lm.count,
    'eventsSeen': eventsSeen,
    'samplesRejected': _rejected,
    'samples': _samples.map((s) => s.toJson()).toList(),
  });

  /// Filename for a recording. Stamped with the start time so two sets in one
  /// morning do not overwrite each other.
  static String filenameFor(ExerciseType exercise, DateTime startedAt) {
    final t = startedAt
        .toUtc()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    return 'corpus-${exercise.wireName}-$t.json';
  }

  /// Writes the recording. Returns false if there was nothing to write —
  /// an empty file is worse than none, because it looks like a failed set
  /// rather than a set that never happened.
  Future<bool> save({required DateTime startedAt}) async {
    if (_samples.isEmpty) return false;

    await write(filenameFor(exercise, startedAt), encode(startedAt: startedAt));
    AppLog.info(
      'Corpus written: ${_samples.length} samples', // copy-ignore: log
      name: 'corpus',
    );
    return true;
  }
}
