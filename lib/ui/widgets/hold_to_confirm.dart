import 'package:flutter/material.dart';

import '../../l10n/strings.dart';
import '../theme/colors.dart';
import '../theme/motion.dart';
import '../theme/spacing.dart';
import '../theme/typography.dart';
import 'focus_ring.dart';

/// Press and hold for [duration] to confirm. Releasing early cancels.
///
/// This is the abort control, and the product spec is unusually specific about
/// it: it is a **non-negotiable safety requirement**, because someone will
/// eventually have a genuine emergency at 5am and must be able to stop the
/// alarm without doing twenty squats. It is deliberately unpleasant — ten
/// seconds is a long time to hold a finger down — but it is never hidden and
/// never disabled.
///
/// Two properties therefore matter more than anything visual, and both are
/// asserted in the tests:
///
/// 1. It fires only after the **full** duration has elapsed.
/// 2. Releasing early cancels completely, with no partial credit carried into
///    the next press.
///
/// **This is the one component that deliberately does not shorten itself under
/// `disableAnimations`.** Everywhere else in the app that flag collapses a
/// duration to zero. Here the duration is not decoration — it *is* the
/// control's meaning, and a reduce-motion user who tapped the abort by accident
/// would otherwise silence their alarm instantly. Reduce-motion exists to
/// prevent vestibular discomfort, not to shorten a deliberate safety delay. The
/// progress bar is likewise kept: it is essential feedback telling the user how
/// much longer to hold, not an animated flourish.
class HoldToConfirm extends StatefulWidget {
  const HoldToConfirm({
    required this.label,
    required this.onConfirmed,
    super.key,
    this.duration = Motion.abortHold,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback onConfirmed;

  /// Default ten seconds, per the product spec. Settings exposes this so a
  /// user can lengthen it, never shorten it below the floor.
  final Duration duration;

  final String? semanticLabel;

  @override
  State<HoldToConfirm> createState() => _HoldToConfirmState();
}

class _HoldToConfirmState extends State<HoldToConfirm>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  )..addStatusListener(_onStatus);

  bool _focused = false;
  bool _fired = false;

  void _onStatus(AnimationStatus status) {
    // Fire on completion rather than on a timer, so the visible progress bar
    // and the actual confirmation cannot disagree. A user who sees the bar
    // fill has, by construction, held long enough.
    if (status == AnimationStatus.completed && !_fired) {
      _fired = true;
      widget.onConfirmed();
    }
  }

  void _begin() {
    _fired = false;
    _controller.forward(from: 0);
  }

  void _cancel() {
    if (_controller.isAnimating) {
      // Snap back to zero rather than reversing. Partial progress must not
      // survive a release — an emergency abort should be an unambiguous,
      // deliberate act, not something reachable by three short taps.
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller
      ..removeStatusListener(_onStatus)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final radius = BorderRadius.circular(Radii.sm);

    return Semantics(
      button: true,
      // Screen readers cannot express "hold", so say what is required.
      label: widget.semanticLabel ?? widget.label,
      hint: MissionStrings.holdHint(widget.duration.inSeconds),
      onLongPress: widget.onConfirmed,
      child: FocusRing(
        focused: _focused,
        borderRadius: radius,
        child: Focus(
          onFocusChange: (v) => setState(() => _focused = v),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _begin(),
            onTapUp: (_) => _cancel(),
            onTapCancel: _cancel,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Sizes.minTarget),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s4,
                  vertical: Space.s3,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: ReveilleType.bodySm.copyWith(
                        color: colors.chalkMute,
                      ),
                    ),
                    const SizedBox(height: Space.s2),
                    _HoldProgress(controller: _controller),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The filling bar. Split out so it rebuilds on every animation tick without
/// dragging the whole control's `build` with it.
class _HoldProgress extends StatelessWidget {
  const _HoldProgress({required this.controller});

  final AnimationController controller;

  /// Thin by design: this is feedback, not decoration.
  static const double _height = 2;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return SizedBox(
      height: _height,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) => LayoutBuilder(
          builder: (context, constraints) => Stack(
            children: <Widget>[
              ColoredBox(
                color: colors.slateHi,
                child: const SizedBox(height: _height, width: double.infinity),
              ),
              SizedBox(
                width: constraints.maxWidth * controller.value,
                height: _height,
                child: ColoredBox(color: colors.rust),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
