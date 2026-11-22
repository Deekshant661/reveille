import 'package:flutter/material.dart';

import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/motion.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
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
                  // The time is real information — 6:30 and 3am call for
                  // different reactions — but it is not what the screen is
                  // for. Someone woken by this needs to know what they have
                  // to do and where to press, so the clock sits at the top at
                  // reading size and the task takes the middle.
                  ClockText(
                    widget.time,
                    color: colors.chalkMute,
                    style: ReveilleType.displaySm,
                  ),
                  const Gap.s1(),
                  const UtilityLabel(
                    RingStrings.timeToMove,
                    color: ReveilleColors.sodiumValue,
                  ),
                  const Spacer(),
                  _Target(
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
/// What the alarm is asking for, as the one thing on the screen.
///
/// The count is drawn in the same face and at the same weight as the mission
/// screen's counter, so the number someone sees on waking is recognisably the
/// number they are about to watch come down. It was a line of small caps in a
/// grey card before, which gave the loudest moment in the app the visual
/// weight of a form field.
class _Target extends StatelessWidget {
  const _Target({required this.exercise, required this.repTarget});

  final String exercise;
  final int repTarget;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Semantics(
      label: ExerciseStrings.targetSemantics(repTarget, exercise),
      excludeSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$repTarget',
              maxLines: 1,
              style: ReveilleType.counterHero.copyWith(color: colors.sodium),
            ),
          ),
          Text(
            exercise,
            textAlign: TextAlign.center,
            style: ReveilleType.display.copyWith(color: colors.chalk),
          ),
        ],
      ),
    );
  }
}

/// Formats a `DateTime` for the ring screen. Exposed so the route can build
/// the screen without duplicating the format decision.
String ringTimeOf(DateTime when, {bool use24Hour = true}) =>
    Fmt.time(when.hour, when.minute, use24Hour: use24Hour);
