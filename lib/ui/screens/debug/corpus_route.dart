import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../data/corpus_recorder.dart';
import '../../../domain/models/mission.dart';
import '../../../platform/mission_channel.dart';
import 'corpus_screen.dart';

/// Supplies [CorpusScreen] with the two things it deliberately does not know
/// about: where files go, and where events come from.
///
/// Split out for the same reason `RingRoute` is split from `RingScreen` — the
/// screen stays a pure function of its inputs and is widget-testable without a
/// filesystem or a camera. It also means the only code in the tree that can
/// name a path is this file, which is a short thing to audit against the
/// privacy rules.
class CorpusRoute extends StatelessWidget {
  const CorpusRoute({
    super.key,
    this.exercise = ExerciseType.pushup,
    this.channel = const MissionChannel(),
  });

  final ExerciseType exercise;
  final MissionChannel channel;

  /// Recordings go to the app's private documents directory. Not the cache,
  /// which the OS may clear mid-set, and not external storage, which other
  /// apps can read — the file is landmarks rather than pixels, but it is still
  /// a record of the user's body and it does not leave the sandbox.
  static Future<void> writeToDocuments(String filename, String contents) async {
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, filename));
    await file.writeAsString(contents, flush: true);
  }

  @override
  Widget build(BuildContext context) => CorpusScreen(
    recorder: CorpusRecorder(write: writeToDocuments, exercise: exercise),
    events: channel.events(),
    now: DateTime.now,
  );
}
