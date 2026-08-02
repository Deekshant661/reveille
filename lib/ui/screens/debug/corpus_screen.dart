import 'package:flutter/material.dart';

import '../../../data/corpus_recorder.dart';
import '../../../platform/mission_channel.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// The Phase 5 tuning instrument: record a set, tap out the true rep count,
/// compare it against what the engine said.
///
/// **Debug builds only.** The route is registered behind `!kReleaseMode` in
/// `router.dart` and `test/ui/corpus_screen_test.dart` asserts that guard is
/// still there. This screen writes to disk, and a debug tool that can write is
/// exactly the thing that must not ship.
///
/// **Landmarks only.** [CorpusRecorder] refuses anything that is not 99 finite
/// numbers in 0..1, so no frame, image or byte array can reach the file even
/// if a future event gains a field. `CLAUDE.md` forbids writing a camera frame
/// to disk "not to cache, not to a temp file, not 'just for debugging'" — this
/// screen *is* the "just for debugging", so the rule is enforced in code
/// instead of remembered.
class CorpusScreen extends StatefulWidget {
  const CorpusScreen({
    required this.recorder,
    required this.events,
    required this.now,
    super.key,
  });

  final CorpusRecorder recorder;
  final Stream<MissionEvent> events;

  /// Injected so a recording's filename is deterministic in tests.
  final DateTime Function() now;

  @override
  State<CorpusScreen> createState() => _CorpusScreenState();
}

class _CorpusScreenState extends State<CorpusScreen> {
  int _truth = 0;
  int _engine = 0;
  int _rejected = 0;
  bool _saved = false;
  late final DateTime _startedAt = widget.now();

  @override
  void initState() {
    super.initState();
    widget.events.listen(_onEvent);
  }

  void _onEvent(MissionEvent event) {
    if (event.landmarks.isEmpty) return;

    final result = widget.recorder.add(
      timestampMs: widget.now().millisecondsSinceEpoch,
      landmarks: event.landmarks,
      groundTruthReps: _truth,
      engineReps: event.reps,
    );

    if (!mounted) return;
    setState(() {
      _engine = event.reps;
      if (result.isErr) _rejected++;
    });
  }

  Future<void> _save() async {
    final written = await widget.recorder.save(startedAt: _startedAt);
    if (!mounted) return;
    setState(() => _saved = written);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(Space.s5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              const UtilityLabel(
                'Corpus recorder', // copy-ignore: debug screen, not in release
                textAlign: TextAlign.center,
              ),
              const Gap.s5(),
              _Readout(label: 'truth', value: '$_truth'),
              _Readout(label: 'engine', value: '$_engine'),
              _Readout(
                label: 'samples',
                value: '${widget.recorder.sampleCount}',
              ),
              _Readout(
                label: 'rejected',
                value: '$_rejected',
                warn: _rejected > 0,
              ),
              const Gap.s6(),
              // The whole point of the screen: a count the engine cannot
              // influence. A big target, because it is tapped mid-set.
              SodiumButton(
                label: 'Count a rep', // copy-ignore: debug screen
                onPressed: () => setState(() => _truth++),
              ),
              const Gap.s3(),
              GhostButton(
                label: 'Undo', // copy-ignore: debug screen
                onPressed: _truth == 0 ? null : () => setState(() => _truth--),
              ),
              const Spacer(),
              GhostButton(
                label: _saved
                    ? 'Saved' // copy-ignore: debug screen
                    : 'Save recording', // copy-ignore: debug screen
                onPressed: _save,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Readout extends StatelessWidget {
  const _Readout({required this.label, required this.value, this.warn = false});

  final String label;
  final String value;
  final bool warn;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Padding(
      padding: const EdgeInsets.only(bottom: Space.s2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: ReveilleType.label.copyWith(color: colors.chalkMute),
          ),
          Text(
            value,
            style: ReveilleType.displaySm.copyWith(
              color: warn ? colors.rust : colors.chalk,
            ),
          ),
        ],
      ),
    );
  }
}
