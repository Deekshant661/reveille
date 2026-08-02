import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../domain/rep/diagnostics.dart';
import '../../../domain/rep/joint_angle.dart';
import '../../../platform/mission_channel.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';

/// The Phase 5 tuning instrument, drawn over the camera preview.
///
/// **Debug builds only.** `MissionScreen` guards it with `!kReleaseMode`, which
/// is a compile-time constant, so the whole subtree is tree-shaken out of a
/// release binary rather than merely hidden. `test/ui/tuning_hud_test.dart`
/// asserts that guard is still in place, because losing it would ship a
/// developer overlay to users and nobody would notice until a screenshot
/// arrived.
///
/// Every design choice here answers to one constraint from the build plan: the
/// human reads this **mid-pushup, from a metre away**. That rules out dense
/// tables of four-decimal floats. Numbers are large, colour-coded against the
/// threshold that matters, and the layout does not reflow between frames —
/// a value that jumps position as it changes is a value you cannot track with
/// your eyes while moving.
class TuningHud extends StatefulWidget {
  const TuningHud({required this.event, super.key});

  final MissionEvent? event;

  /// Below this the analysis resolution has to come down before model accuracy
  /// does — see P2-14. The FPS readout turns rust at this line.
  static const double fpsFloor = 15;

  /// A side-lock margin under this means a near head-on view, where the far
  /// limbs are close enough in confidence that the lock is close to a coin
  /// toss. That is a phone-placement problem, not a signal problem.
  static const double thinMarginCeiling = 0.05;

  /// How many frames of displacement the trace keeps. About four seconds at
  /// the 10Hz the channel is throttled to — long enough to hold a whole rep.
  static const int traceLength = 40;

  @override
  State<TuningHud> createState() => _TuningHudState();
}

class _TuningHudState extends State<TuningHud> {
  final List<double> _trace = <double>[];

  @override
  void initState() {
    super.initState();
    _push(widget.event);
  }

  @override
  void didUpdateWidget(TuningHud old) {
    super.didUpdateWidget(old);
    if (!identical(old.event, widget.event)) _push(widget.event);
  }

  void _push(MissionEvent? event) {
    final d = event?.displacement;
    if (d == null) return;
    _trace.add(d);
    if (_trace.length > TuningHud.traceLength) _trace.removeAt(0);
  }

  @override
  Widget build(BuildContext context) {
    final event = widget.event;
    final colors = ReveilleColors.of(context);
    final isPushup = event?.signals.containsKey('elbow') ?? false;

    return Positioned(
      top: Space.s2,
      left: Space.s2,
      child: SafeArea(
        child: IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              // Near-opaque rather than a light scrim: this sits over a live
              // camera feed that may be pointing at a window, and a readout
              // you have to squint at is not an instrument.
              color: colors.ink.withValues(alpha: 0.82),
              borderRadius: BorderRadius.circular(Radii.sm),
            ),
            child: Padding(
              padding: const EdgeInsets.all(Space.s3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  _TopLine(event: event),
                  const SizedBox(height: Space.s2),
                  _Gates(gates: event?.gates ?? const <String, bool>{}),
                  const SizedBox(height: Space.s2),
                  _Confidences(
                    confidence:
                        event?.landmarkConfidence ?? const <int, double>{},
                  ),
                  if (isPushup) ...<Widget>[
                    const SizedBox(height: Space.s2),
                    _PushupBlock(event: event!),
                    const SizedBox(height: Space.s2),
                    // A copy, not the live buffer: the painter compares old
                    // and new to decide whether to repaint, and a list mutated
                    // in place is always equal to itself.
                    _DisplacementTrace(samples: List<double>.of(_trace)),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// FPS, phase, angle and depth. The four numbers read on every single frame,
/// so they get the top line and the largest type.
class _TopLine extends StatelessWidget {
  const _TopLine({required this.event});

  final MissionEvent? event;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final fps = event?.fps;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: <Widget>[
        _Big(
          value: fps == null ? '--' : fps.toStringAsFixed(0),
          unit: 'fps',
          color: fps == null
              ? colors.chalkMute
              : (fps < TuningHud.fpsFloor ? colors.rust : colors.moss),
        ),
        const SizedBox(width: Space.s3),
        _Big(
          value: event?.angle == null ? '--' : event!.angle!.toStringAsFixed(0),
          unit: 'deg',
          color: colors.chalk,
        ),
        const SizedBox(width: Space.s3),
        _Big(
          value: event?.depth == null ? '--' : event!.depth!.toStringAsFixed(2),
          unit: 'depth',
          color: colors.sodium,
        ),
        const SizedBox(width: Space.s3),
        _Big(
          value: event?.phase.name ?? '--',
          unit: 'phase',
          color: colors.chalk,
        ),
      ],
    );
  }
}

class _Big extends StatelessWidget {
  const _Big({required this.value, required this.unit, required this.color});

  final String value;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(value, style: ReveilleType.displaySm.copyWith(color: color)),
        Text(unit, style: ReveilleType.label.copyWith(color: colors.chalkMute)),
      ],
    );
  }
}

/// Per-gate pass/fail.
///
/// Three states, not two. A gate absent from the map does not apply in the
/// current phase — a depth gate during calibration is not a failure — and
/// showing those red would teach the reader to ignore red, which is the only
/// colour on this panel that has to mean something.
class _Gates extends StatelessWidget {
  const _Gates({required this.gates});

  final Map<String, bool> gates;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Wrap(
      spacing: Space.s1,
      runSpacing: Space.s1,
      children: <Widget>[
        for (final name in Gate.all)
          _Chip(
            label: name,
            color: switch (gates[name]) {
              true => colors.moss,
              false => colors.rust,
              null => colors.slateHi,
            },
          ),
      ],
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Radii.sm),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s2,
          vertical: Space.s1,
        ),
        child: Text(
          // Uppercased so the gate named "depth" cannot be mistaken for the
          // depth readout on the top line. Two things with the same name on
          // one instrument panel is a misreading waiting to happen.
          label.toUpperCase(),
          style: ReveilleType.label.copyWith(
            color: ReveilleColors.of(context).ink,
          ),
        ),
      ),
    );
  }
}

/// Confidence per required landmark, as a bar each.
///
/// Bars rather than numbers: the question this answers in Phase 5 is never
/// "what is the left ankle's confidence" but "which joint is dragging the
/// frame down", and that is a shape you see rather than a figure you read.
class _Confidences extends StatelessWidget {
  const _Confidences({required this.confidence});

  final Map<int, double> confidence;

  static const double _barWidth = Space.s7;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final entries = confidence.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        for (final e in entries)
          Padding(
            padding: const EdgeInsets.only(bottom: Space.s1),
            child: Row(
              children: <Widget>[
                SizedBox(
                  width: Space.s8,
                  child: Text(
                    Lm.label(e.key),
                    style: ReveilleType.label.copyWith(color: colors.chalkMute),
                  ),
                ),
                SizedBox(
                  width: _barWidth,
                  height: Space.s2,
                  child: Stack(
                    children: <Widget>[
                      ColoredBox(
                        color: colors.slateHi,
                        child: const SizedBox(
                          width: double.infinity,
                          height: Space.s2,
                        ),
                      ),
                      SizedBox(
                        width: _barWidth * e.value.clamp(0.0, 1.0),
                        height: Space.s2,
                        child: ColoredBox(
                          color: e.value < 0.5 ? colors.rust : colors.moss,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Space.s2),
                Text(
                  e.value.toStringAsFixed(2),
                  style: ReveilleType.label.copyWith(color: colors.chalk),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// The pushup-only block: which side is locked, by how much, and the three
/// fusion signals with their weights.
class _PushupBlock extends StatelessWidget {
  const _PushupBlock({required this.event});

  final MissionEvent event;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final margin = event.sideMargin;
    final thin = margin != null && margin < TuningHud.thinMarginCeiling;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              'lock ${event.lockedSide ?? '--'}', // copy-ignore: debug HUD
              style: ReveilleType.label.copyWith(color: colors.sodium),
            ),
            const SizedBox(width: Space.s2),
            Text(
              // A thin margin is the placement fault the strategy doc warns
              // about, so it is called out in rust rather than left as a
              // number the reader has to compare against a threshold in their
              // head while doing a pushup.
              margin == null
                  ? 'margin --' // copy-ignore: debug HUD
                  : 'margin ${margin.toStringAsFixed(3)}', // copy-ignore: debug
              style: ReveilleType.label.copyWith(
                color: thin ? colors.rust : colors.chalkMute,
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.s1),
        for (final signal in const <String>[
          'elbow',
          'displacement',
          'bodyLine',
        ])
          _SignalRow(
            name: signal,
            value: event.signals[signal],
            weight: event.signals['${signal}Weight'],
          ),
      ],
    );
  }
}

class _SignalRow extends StatelessWidget {
  const _SignalRow({required this.name, this.value, this.weight});

  final String name;
  final double? value;
  final double? weight;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      children: <Widget>[
        SizedBox(
          width: Space.s8 + Space.s5,
          child: Text(
            name,
            style: ReveilleType.label.copyWith(color: colors.chalkMute),
          ),
        ),
        SizedBox(
          width: Space.s7,
          child: Text(
            value == null ? '--' : value!.toStringAsFixed(2),
            style: ReveilleType.label.copyWith(color: colors.chalk),
          ),
        ),
        Text(
          // bodyLine is a form check and never counts, so it has no weight.
          // Showing "w 0.00" would read as a counting signal turned off.
          weight == null
              ? ''
              : 'w ${weight!.toStringAsFixed(2)}', // copy-ignore: debug HUD
          style: ReveilleType.label.copyWith(color: colors.sodiumDim),
        ),
      ],
    );
  }
}

/// A sparkline of recent normalised shoulder displacement.
///
/// The single most useful thing on the panel for pushups: a clean rep is a
/// smooth arc, and the failure modes the strategy doc describes — a stalled
/// bottom, a bounced rep, a signal dropping out — all have distinct shapes
/// that no scalar readout shows.
class _DisplacementTrace extends StatelessWidget {
  const _DisplacementTrace({required this.samples});

  final List<double> samples;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          'displacement',
          style: ReveilleType.label.copyWith(color: colors.chalkMute),
        ),
        SizedBox(
          width: Space.s8 * 3,
          height: Space.s6,
          child: CustomPaint(
            painter: TracePainter(
              samples: samples,
              line: colors.sodium,
              baseline: colors.slateHi,
            ),
            size: Size.infinite,
          ),
        ),
      ],
    );
  }
}

/// Draws the displacement sparkline.
///
/// Autoscales to the observed range rather than to a fixed window, because the
/// useful information is the *shape* of the rep, and a fixed window either
/// clips a deep athlete or flattens a shallow one into a straight line.
class TracePainter extends CustomPainter {
  TracePainter({
    required this.samples,
    required this.line,
    required this.baseline,
  });

  final List<double> samples;
  final Color line;
  final Color baseline;

  static const double strokeWidth = 1.5;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      Paint()
        ..color = baseline
        ..strokeWidth = 1,
    );

    if (samples.length < 2) return;

    var lo = samples.first;
    var hi = samples.first;
    for (final s in samples) {
      if (s < lo) lo = s;
      if (s > hi) hi = s;
    }
    final span = hi - lo;

    final path = Path();
    for (var i = 0; i < samples.length; i++) {
      final x = size.width * i / (samples.length - 1);
      // A flat trace sits on the midline rather than dividing by zero.
      final t = span < 1e-6 ? 0.5 : (samples[i] - lo) / span;
      final y = size.height * (1 - t);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(TracePainter old) => !listEquals(old.samples, samples);
}
