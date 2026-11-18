// Replay harness: feeds recorded landmark sequences through the rep engine and
// reports, per exercise and per kind of data, how many reps it found.
//
//   dart run tool/replay.dart            # test/corpus/ plus the synthetic set
//   dart run tool/replay.dart -v         # plus one line per clip
//   dart run tool/replay.dart path/to/dir-or-file.json
//
// Corpus format is the corpus recorder's (lib/data/corpus_recorder.dart) plus
// optional `truthReps`, `kind` and `source` at the top level. Landmarks only —
// this tool never sees an image.
//
// ignore_for_file: avoid_print
import 'dart:convert';
import 'dart:io';

import 'package:reveille/domain/rep/exercise_profile.dart';
import 'package:reveille/domain/rep/joint_angle.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';

import 'corpus/scenarios.dart';

class ClipResult {
  ClipResult(this.name, this.exercise, this.kind, this.truth, this.engine);

  final String name;
  final ExerciseType exercise;

  /// `real` or `synthetic` — never mixed in one row of the table, because a
  /// number from synthetic data is much weaker evidence.
  final String kind;
  final int truth;
  final int engine;
  bool calibrated = false;
  final List<int> latenciesMs = <int>[];
  final Map<String, int> hints = <String, int>{};

  int get detected => engine < truth ? engine : truth;
  int get falseReps => engine > truth ? engine - truth : 0;
}

ExerciseType? _exercise(String wire) {
  final flat = wire.replaceAll('_', '').toLowerCase();
  for (final e in ExerciseType.values) {
    if (e.name.toLowerCase() == flat) return e;
  }
  return null;
}

PoseFrame _frame(Map<String, Object?> sample) {
  final lm = (sample['lm']! as List<Object?>).cast<num>();
  return PoseFrame(
    timestampMs: (sample['t']! as num).toInt(),
    landmarks: <Landmark>[
      for (var i = 0; i < Lm.count; i++)
        Landmark(
          x: lm[i * 3].toDouble(),
          y: lm[i * 3 + 1].toDouble(),
          confidence: lm[i * 3 + 2].toDouble(),
        ),
    ],
  );
}

ClipResult replay(
  String name,
  ExerciseType exercise,
  String kind,
  int truthReps,
  List<Map<String, Object?>> samples,
) {
  final machine = RepStateMachine(
    profile: ExerciseProfile.of(exercise),
    repTarget: 1 << 30,
  )..begin();

  // When each ground-truth rep landed, for latency. Only present when the
  // recording carries a per-frame running count.
  final truthTimes = <int>[];
  var lastTruth = 0;
  final countTimes = <int>[];
  final hints = <String, int>{};
  var calibrated = false;

  for (final sample in samples) {
    final t = (sample['t']! as num).toInt();
    final truth = (sample['truth'] as num?)?.toInt();
    if (truth != null && truth > lastTruth) {
      for (var i = lastTruth; i < truth; i++) {
        truthTimes.add(t);
      }
      lastTruth = truth;
    }
    final event = machine.process(_frame(sample));
    if (event == null) continue;
    if (event.phase != RepPhase.calibrating) calibrated = true;
    if (event.repCounted) countTimes.add(t);
    final hint = event.hint;
    if (hint != null) hints[hint] = (hints[hint] ?? 0) + 1;
  }

  final result = ClipResult(name, exercise, kind, truthReps, machine.reps)
    ..calibrated = calibrated
    ..hints.addAll(hints);
  for (var i = 0; i < countTimes.length && i < truthTimes.length; i++) {
    result.latenciesMs.add(countTimes[i] - truthTimes[i]);
  }
  return result;
}

List<ClipResult> _replayFile(File file) {
  final json = jsonDecode(file.readAsStringSync()) as Map<String, Object?>;
  final samples = (json['samples']! as List<Object?>)
      .cast<Map<String, Object?>>();
  final wire = json['exercise']! as String;
  // `device` is its own row in the table: a set recorded on the phone it
  // ships on, at the placement a real person chose, is much stronger evidence
  // than gym footage put through a desktop pose model.
  final kind =
      json['kind'] as String? ??
      (file.path.contains('synthetic')
          ? 'synthetic'
          : file.path.contains('device')
          ? 'device'
          : 'real');
  final truth =
      (json['truthReps'] as num?)?.toInt() ??
      (samples.isEmpty ? 0 : (samples.last['truth'] as num?)?.toInt() ?? 0);
  final name = file.uri.pathSegments.last;

  // A clip of someone not exercising is a negative for every upright
  // exercise: none of them may count it.
  final exercises = wire == 'negative'
      ? <ExerciseType>[ExerciseType.squat, ExerciseType.jumpingJack]
      : <ExerciseType>[?_exercise(wire)];
  return <ClipResult>[
    for (final e in exercises) replay(name, e, kind, truth, samples),
  ];
}

String _pct(int part, int whole) =>
    whole == 0 ? '—' : '${(100 * part / whole).toStringAsFixed(1)}%';

void main(List<String> args) {
  final verbose = args.contains('-v');
  final paths = args.where((a) => a != '-v').toList();
  if (paths.isEmpty && Directory('test/corpus').existsSync()) {
    paths.add('test/corpus');
  }

  final files = <File>[];
  for (final path in paths) {
    if (FileSystemEntity.isDirectorySync(path)) {
      files.addAll(
        Directory(path)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.json')),
      );
    } else {
      files.add(File(path));
    }
  }
  files.sort((a, b) => a.path.compareTo(b.path));

  final results = <ClipResult>[
    for (final f in files) ..._replayFile(f),
    // Only alongside the default corpus: naming a path means "just this".
    if (args.every((a) => a == '-v'))
      for (final c in buildSyntheticCorpus())
        replay(
          c.name,
          _exercise(c.exercise)!,
          'synthetic',
          c.truthReps,
          c.samples,
        ),
  ];
  if (results.isEmpty) {
    print('No corpus files found under ${paths.join(', ')}.');
    exitCode = 1;
    return;
  }

  if (verbose) {
    for (final r in results) {
      print(
        '${r.kind.padRight(9)} ${r.exercise.name.padRight(13)} '
        'truth ${r.truth.toString().padLeft(3)} '
        'engine ${r.engine.toString().padLeft(3)} '
        '${r.calibrated ? '' : 'NEVER-CALIBRATED '}${r.name} ${r.hints}',
      );
    }
    print('');
  }

  print(
    '| Data | Exercise | Clips | True reps | Detected | False reps '
    '(per 100 true) | False reps on negatives | Never calibrated '
    '| Median latency |',
  );
  print('|---|---|---|---|---|---|---|---|---|');
  final keys = <String>{
    for (final r in results) '${r.kind}|${r.exercise.name}',
  }.toList()..sort();
  for (final key in keys) {
    final rows = results
        .where((r) => '${r.kind}|${r.exercise.name}' == key)
        .toList();
    final positives = rows.where((r) => r.truth > 0).toList();
    final negatives = rows.where((r) => r.truth == 0).toList();
    final truth = positives.fold(0, (s, r) => s + r.truth);
    final detected = positives.fold(0, (s, r) => s + r.detected);
    final falsePos = positives.fold(0, (s, r) => s + r.falseReps);
    final falseNeg = negatives.fold(0, (s, r) => s + r.falseReps);
    final stuck = positives.where((r) => !r.calibrated).length;
    final lat = <int>[for (final r in rows) ...r.latenciesMs]..sort();
    final parts = key.split('|');
    print(
      '| ${parts[0]} | ${parts[1]} | ${rows.length} | $truth '
      '| ${_pct(detected, truth)} | ${_pct(falsePos, truth)} '
      '| $falseNeg in ${negatives.length} clips | $stuck '
      '| ${lat.isEmpty ? '—' : '${lat[lat.length ~/ 2]} ms'} |',
    );
  }
}
