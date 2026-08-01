import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/motion.dart';
import '../../theme/spacing.dart';
import '../../widgets/buttons.dart';
import '../../widgets/clock_text.dart';
import '../../widgets/hairline.dart';
import '../../widgets/hold_to_confirm.dart';
import '../../widgets/utility_label.dart';

/// What the alarm wakes you to.
///
/// Nothing but the time and one action. **There is no snooze**, because there
/// is no snooze in the product — the whole premise is that the only way out is
/// the reps or the deliberate ten-second abort.
///
/// The native side boots Flutter straight onto this route (`/ring/:id`), so
/// this is the first frame a user sees at 6am. It is built to be legible from
/// across a dark room by someone who is not wearing their glasses.
class RingScreen extends StatefulWidget {
  const RingScreen({
    required this.time,
    required this.exercise,
    required this.repTarget,
    required this.onStart,
    required this.onAbort,
    super.key,
    this.abortHold = Motion.abortHold,
  });

  /// Pre-formatted, so this screen does not reach for the 12/24-hour setting
  /// before it can draw.
  final String time;

  final String exercise;
  final int repTarget;
  final VoidCallback onStart;
  final VoidCallback onAbort;
  final Duration abortHold;

  @override
  State<RingScreen> createState() => _RingScreenState();
}

class _RingScreenState extends State<RingScreen>
    with SingleTickerProviderStateMixin {
  /// The sodium sweep — the only ambient motion in the app.
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: Motion.slow * 6,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.of(context).disableAnimations;
    if (reduced) {
      _sweep.stop();
      _sweep.value = 0;
    } else if (!_sweep.isAnimating) {
      _sweep.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: Stack(
        children: <Widget>[
          _SodiumSweep(animation: _sweep),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Space.s5,
                vertical: Space.s5,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  const Spacer(),
                  ClockText(widget.time, color: colors.chalk),
                  const Gap.s2(),
                  const UtilityLabel(
                    RingStrings.timeToMove,
                    color: ReveilleColors.sodiumValue,
                  ),
                  const Gap.s6(),
                  _MissionPreview(
                    exercise: widget.exercise,
                    repTarget: widget.repTarget,
                  ),
                  const Spacer(),
                  SodiumButton(
                    label: ExerciseStrings.startAction(widget.exercise),
                    onPressed: widget.onStart,
                  ),
                  const Gap.s3(),
                  HoldToConfirm(
                    label: RingStrings.holdToSkip,
                    duration: widget.abortHold,
                    onConfirmed: widget.onAbort,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A slow gradient wash behind the time. Spent here and on the tally stroke,
/// and nowhere else.
class _SodiumSweep extends StatelessWidget {
  const _SodiumSweep({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return ExcludeSemantics(
      child: AnimatedBuilder(
        animation: animation,
        builder: (context, _) => DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: <Color>[
                colors.ink,
                Color.lerp(colors.ink, colors.bruise, animation.value)!,
                colors.ink,
              ],
            ),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    );
  }
}

/// The pre-drawn target, dim: `20 SQUATS` over an unearned tally.
///
/// The real tally painter lands in P2-8; until then this states the target in
/// words so the ring screen is honest about what is being asked.
class _MissionPreview extends StatelessWidget {
  const _MissionPreview({required this.exercise, required this.repTarget});

  final String exercise;
  final int repTarget;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.slate,
        borderRadius: BorderRadius.circular(Radii.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Space.s4),
        child: UtilityLabel(
          ExerciseStrings.summary(repTarget, exercise),
          color: colors.sodiumDim,
          textAlign: TextAlign.center,
        ),
      ),
    );
  }
}

/// Formats a `DateTime` for the ring screen. Exposed so the route can build
/// the screen without duplicating the format decision.
String ringTimeOf(DateTime when, {bool use24Hour = true}) =>
    Fmt.time(when.hour, when.minute, use24Hour: use24Hour);
