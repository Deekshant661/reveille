import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/log.dart';
import '../../../domain/models/alarm.dart';
import '../../../l10n/strings.dart';
import '../../../platform/alarm_channel.dart';
import '../../theme/colors.dart';
import '../../theme/motion.dart';
import '../../theme/spacing.dart';
import '../../theme/typography.dart';
import '../../widgets/buttons.dart';
import '../../widgets/hairline.dart';
import '../../widgets/utility_label.dart';

/// How the test alarm is going.
enum TestAlarmPhase {
  /// Not yet scheduled.
  idle,

  /// Scheduled, counting down.
  waiting,

  /// The ring flow was completed. Onboarding can finish.
  passed,

  /// Could not schedule — almost always a denied exact-alarm permission.
  failed,
}

/// The final onboarding step: a real alarm, 60 seconds out.
///
/// The product spec insists on this and it is worth stating why. Every
/// permission in the preceding five screens can be granted and the alarm can
/// still fail, because manufacturer battery managers do not expose their
/// behaviour through any API we can query. The only way to know Reveille works
/// on *this* phone is to make it ring on this phone.
///
/// Onboarding is not marked complete until the ring flow has actually been
/// completed with a three-rep mission. Finding out now, awake and with the
/// settings screens fresh, is enormously cheaper than finding out at 6am.
class TestAlarmStep extends StatefulWidget {
  const TestAlarmStep({
    required this.onCompleted,
    super.key,
    this.channel = const AlarmChannel(),
    this.now,
    this.leadTime = Motion.testAlarmLead,
    this.initialPhase = TestAlarmPhase.idle,
  });

  /// Called only once the ring flow has been completed. Not on schedule, and
  /// not on skip — there is no skip.
  final VoidCallback onCompleted;

  final AlarmChannel channel;

  /// Injectable so the countdown is testable with a faked clock.
  final DateTime? now;
  final Duration leadTime;

  /// Lets a test start mid-flow.
  final TestAlarmPhase initialPhase;

  /// A reserved id, far above anything a user's alarms will reach, so the test
  /// alarm can never collide with or cancel a real one.
  static const int testAlarmId = 99_000;

  /// Three reps, not twenty. This is a proof that the chain works, not a
  /// workout, and making someone do a full set before they have even finished
  /// setting up is how an app gets uninstalled during onboarding.
  static const int testRepTarget = 3;

  @override
  State<TestAlarmStep> createState() => _TestAlarmStepState();
}

class _TestAlarmStepState extends State<TestAlarmStep> {
  late TestAlarmPhase _phase = widget.initialPhase;
  AlarmFailure? _failure;

  Alarm get _testAlarm {
    final when = (widget.now ?? DateTime.now()).add(widget.leadTime);
    return Alarm(
      id: TestAlarmStep.testAlarmId,
      hour: when.hour,
      minute: when.minute,
      label: OnboardingStrings.testAlarmTitle,
      mission: const MissionConfig(repTarget: TestAlarmStep.testRepTarget),
    );
  }

  Future<void> _schedule() async {
    final fireAt = (widget.now ?? DateTime.now()).add(widget.leadTime);

    final result = await widget.channel.schedule(_testAlarm, fireAt);
    if (!mounted) return;

    setState(() {
      if (result.isOk) {
        _phase = TestAlarmPhase.waiting;
        _failure = null;
      } else {
        _phase = TestAlarmPhase.failed;
        _failure = result.errorOrNull;
        AppLog.warn(
          'Test alarm could not be scheduled: ${_failure?.name}', // copy-ignore: log
          name: 'onboarding',
        );
      }
    });
  }

  /// Called when the ring flow reports back that the mission was completed.
  void reportRingCompleted() {
    if (!mounted) return;
    setState(() => _phase = TestAlarmPhase.passed);
  }

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return Scaffold(
      backgroundColor: colors.ink,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(Space.s5),
                children: <Widget>[
                  const UtilityLabel(OnboardingStrings.testAlarmTitle),
                  const Gap.s5(),
                  Text(
                    OnboardingStrings.testAlarmTitle,
                    style: ReveilleType.display.copyWith(color: colors.chalk),
                  ),
                  const Gap.s4(),
                  Text(
                    OnboardingStrings.testAlarmBody,
                    style: ReveilleType.body.copyWith(color: colors.chalk),
                  ),
                  const Gap.s5(),
                  _PhaseNotice(phase: _phase, failure: _failure),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Space.s5),
              child: switch (_phase) {
                TestAlarmPhase.idle || TestAlarmPhase.failed => SodiumButton(
                  label: OnboardingStrings.testAlarmStart,
                  onPressed: () => unawaited(_schedule()),
                ),
                // Deliberately no control while waiting. The only way forward
                // is the alarm firing and the reps being done — offering a
                // "skip" here would defeat the entire step.
                TestAlarmPhase.waiting => const SizedBox.shrink(),
                TestAlarmPhase.passed => SodiumButton(
                  label: OnboardingStrings.done,
                  onPressed: widget.onCompleted,
                ),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _PhaseNotice extends StatelessWidget {
  const _PhaseNotice({required this.phase, required this.failure});

  final TestAlarmPhase phase;
  final AlarmFailure? failure;

  @override
  Widget build(BuildContext context) {
    final colors = ReveilleColors.of(context);

    return switch (phase) {
      TestAlarmPhase.idle => const SizedBox.shrink(),
      TestAlarmPhase.waiting => UtilityLabel(
        OnboardingStrings.testAlarmWaiting,
        color: colors.sodium,
      ),
      TestAlarmPhase.passed => Text(
        OnboardingStrings.testAlarmPassed,
        style: ReveilleType.body.copyWith(color: colors.moss),
      ),
      TestAlarmPhase.failed => Text(
        failure == AlarmFailure.exactAlarmDenied
            ? ErrorStrings.exactAlarmDenied
            : ErrorStrings.unknown,
        style: ReveilleType.body.copyWith(color: colors.rust),
      ),
    };
  }
}
