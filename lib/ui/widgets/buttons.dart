import 'package:flutter/material.dart';

import '../theme/colors.dart';
import '../theme/motion.dart';
import '../theme/spacing.dart';
import '../theme/typography.dart';
import 'focus_ring.dart';

/// The primary action. Sodium fill, ink text, full width by default.
///
/// `Start squats` on the ring screen is this button, which is why the default
/// height is [Sizes.primaryButtonHeight] rather than the 48dp minimum: it has
/// to be hittable by someone half-asleep who is not aiming.
class SodiumButton extends StatefulWidget {
  const SodiumButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.pill = false,
    this.expand = true,
    this.icon,
    this.semanticLabel,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;

  /// Pill radius rather than the standard card radius. Used by the
  /// `+ Add alarm` control on the alarm list.
  final bool pill;

  /// Stretch to the available width.
  final bool expand;

  final IconData? icon;

  /// Overrides the label for screen readers. Only needed when the visible
  /// label is not a complete description of what will happen.
  final String? semanticLabel;

  @override
  State<SodiumButton> createState() => _SodiumButtonState();
}

class _SodiumButtonState extends State<SodiumButton> {
  bool _pressed = false;
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final radius = BorderRadius.circular(widget.pill ? Radii.pill : Radii.md);

    final background = !_enabled
        ? colors.sodiumDim
        : _pressed
        ? colors.sodiumDim
        : colors.sodium;

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel ?? widget.label,
      child: FocusRing(
        focused: _focused,
        borderRadius: radius,
        child: Focus(
          onFocusChange: (v) => setState(() => _focused = v),
          child: GestureDetector(
            onTapDown: _enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: _enabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel: _enabled
                ? () => setState(() => _pressed = false)
                : null,
            onTap: widget.onPressed,
            child: AnimatedContainer(
              duration: Motion.respecting(context, Motion.quick),
              curve: Motion.easeOut,
              width: widget.expand ? double.infinity : null,
              height: Sizes.primaryButtonHeight,
              decoration: BoxDecoration(
                color: background,
                borderRadius: radius,
              ),
              padding: const EdgeInsets.symmetric(horizontal: Space.s5),
              child: Row(
                mainAxisSize: widget.expand
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (widget.icon != null) ...<Widget>[
                    Icon(widget.icon, color: colors.ink, size: Space.s5),
                    const SizedBox(width: Space.s2),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      overflow: TextOverflow.ellipsis,
                      style: ReveilleType.bodyStrong.copyWith(
                        color: colors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A secondary action with no fill. `Why this is required`, `Skip`, `Cancel`.
///
/// Text-only rather than outlined, because the design system allows exactly one
/// accent and an outlined button would need a second visual weight to sit
/// beside [SodiumButton] without competing with it.
class GhostButton extends StatefulWidget {
  const GhostButton({
    required this.label,
    required this.onPressed,
    super.key,
    this.destructive = false,
    this.semanticLabel,
  });

  final String label;
  final VoidCallback? onPressed;

  /// Renders in `rust`. For `Delete alarm` and the abort confirmation.
  final bool destructive;

  final String? semanticLabel;

  @override
  State<GhostButton> createState() => _GhostButtonState();
}

class _GhostButtonState extends State<GhostButton> {
  bool _focused = false;

  bool get _enabled => widget.onPressed != null;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);
    final radius = BorderRadius.circular(Radii.sm);

    final Color foreground;
    if (!_enabled) {
      foreground = colors.chalkMute;
    } else if (widget.destructive) {
      foreground = colors.rust;
    } else {
      foreground = colors.chalk;
    }

    return Semantics(
      button: true,
      enabled: _enabled,
      label: widget.semanticLabel ?? widget.label,
      child: FocusRing(
        focused: _focused,
        borderRadius: radius,
        child: Focus(
          onFocusChange: (v) => setState(() => _focused = v),
          child: GestureDetector(
            onTap: widget.onPressed,
            child: ConstrainedBox(
              // Never smaller than the minimum tap target, however short the
              // label is.
              constraints: const BoxConstraints(
                minHeight: Sizes.minTarget,
                minWidth: Sizes.minTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.s4,
                  vertical: Space.s3,
                ),
                child: Align(
                  alignment: Alignment.center,
                  widthFactor: 1,
                  child: Text(
                    widget.label,
                    style: ReveilleType.body.copyWith(color: foreground),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
