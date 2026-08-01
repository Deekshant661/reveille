import 'package:flutter/material.dart';

import '../../../domain/models/alarm.dart';
import '../../../domain/models/mission.dart';
import '../../../domain/ports/settings_repository.dart';
import '../../../l10n/strings.dart';
import '../../format.dart';
import '../../theme/colors.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/alarm_card.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// Settings.
///
/// **There is no theme toggle.** The app is dark only — a light mode is a
/// flashbang at 5am — and the design system asks for that to be a recorded
/// decision rather than something that reads as an oversight. Its absence is
/// asserted in the tests so nobody adds one by reflex.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.settings,
    required this.onChanged,
    super.key,
    this.onOpenPrivacyPolicy,
    this.version = '',
  });

  final AppSettings settings;
  final ValueChanged<AppSettings> onChanged;
  final VoidCallback? onOpenPrivacyPolicy;
  final String version;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(Space.s5),
          children: <Widget>[
            Text(
              SettingsStrings.title,
              style: ReveilleType.display.copyWith(color: colors.chalk),
            ),
            const Gap.s6(),

            const UtilityLabel(SettingsStrings.defaultsSection),
            const Gap.s3(),
            _ExerciseRow(
              selected: settings.defaultExercise,
              onChanged: (e) =>
                  onChanged(settings.copyWith(defaultExercise: e)),
            ),
            const Gap.s4(),
            _NumberRow(
              label: SettingsStrings.defaultRepTarget,
              value: settings.defaultRepTarget,
              min: MissionConfig.minReps,
              max: MissionConfig.maxReps,
              onChanged: (v) =>
                  onChanged(settings.copyWith(defaultRepTarget: v)),
            ),
            const Gap.s4(),
            _SwitchRow(
              label: SettingsStrings.defaultVibrate,
              value: settings.defaultVibrate,
              onChanged: (v) => onChanged(settings.copyWith(defaultVibrate: v)),
            ),

            const Gap.s5(),
            const Hairline(),
            const Gap.s4(),

            const UtilityLabel(SettingsStrings.missionSection),
            const Gap.s3(),
            _NumberRow(
              label: SettingsStrings.abortHoldDuration,
              value: settings.abortHoldSeconds,
              min: AppSettings.minAbortHoldSeconds,
              max: AppSettings.maxAbortHoldSeconds,
              suffix: 's',
              onChanged: (v) =>
                  onChanged(settings.copyWith(abortHoldSeconds: v)),
            ),
            const Gap.s2(),
            Text(
              SettingsStrings.abortHoldExplanation,
              style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
            ),

            const Gap.s5(),
            const Hairline(),
            const Gap.s4(),

            const UtilityLabel(SettingsStrings.privacySection),
            const Gap.s3(),
            Text(
              SettingsStrings.privacyStatement,
              style: ReveilleType.bodySm.copyWith(color: colors.chalk),
            ),
            if (onOpenPrivacyPolicy != null) ...<Widget>[
              const Gap.s3(),
              GhostButton(
                label: SettingsStrings.privacyPolicy,
                onPressed: onOpenPrivacyPolicy,
              ),
            ],

            const Gap.s5(),
            const Hairline(),
            const Gap.s4(),

            const UtilityLabel(SettingsStrings.aboutSection),
            const Gap.s3(),
            if (version.isNotEmpty)
              Text(
                SettingsStrings.versionLine(version),
                style: ReveilleType.bodySm.copyWith(color: colors.chalkMute),
              ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseRow extends StatelessWidget {
  const _ExerciseRow({required this.selected, required this.onChanged});

  final ExerciseType selected;
  final ValueChanged<ExerciseType> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          SettingsStrings.defaultExercise,
          style: ReveilleType.body.copyWith(color: colors.chalk),
        ),
        const Gap.s2(),
        Wrap(
          spacing: Space.s2,
          runSpacing: Space.s2,
          children: <Widget>[
            for (final type in ExerciseType.values)
              Semantics(
                button: true,
                selected: type == selected,
                child: GestureDetector(
                  onTap: () => onChanged(type),
                  behavior: HitTestBehavior.opaque,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minHeight: Sizes.minTarget,
                    ),
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: type == selected ? colors.sodium : colors.slate,
                        borderRadius: BorderRadius.circular(Radii.pill),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.s4,
                          vertical: Space.s3,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(
                            Fmt.exerciseName(type),
                            style: ReveilleType.bodySm.copyWith(
                              color: type == selected
                                  ? colors.ink
                                  : colors.chalkMute,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _NumberRow extends StatelessWidget {
  const _NumberRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.suffix = '',
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final String suffix;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: ReveilleType.body.copyWith(color: colors.chalk),
          ),
        ),
        _StepIcon(
          icon: Icons.remove,
          semanticLabel: AlarmEditStrings.stepDown(label),
          onPressed: value > min ? () => onChanged(value - 1) : null,
        ),
        Text(
          '$value$suffix',
          style: ReveilleType.displaySm.copyWith(color: colors.chalk),
        ),
        _StepIcon(
          icon: Icons.add,
          semanticLabel: AlarmEditStrings.stepUp(label),
          onPressed: value < max ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

class _StepIcon extends StatelessWidget {
  const _StepIcon({
    required this.icon,
    required this.semanticLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticLabel;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: semanticLabel,
      child: GestureDetector(
        onTap: onPressed,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: Sizes.minTarget,
          height: Sizes.minTarget,
          child: Center(
            child: Icon(
              icon,
              color: onPressed != null ? colors.sodium : colors.sodiumDim,
            ),
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(label, style: ReveilleType.body.copyWith(color: colors.chalk)),
        AlarmToggle(value: value, onChanged: onChanged, semanticLabel: label),
      ],
    );
  }
}
