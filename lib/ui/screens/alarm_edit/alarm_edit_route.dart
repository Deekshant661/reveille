import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../core/log.dart';
import '../../../data/providers.dart';
import '../../../domain/models/alarm.dart';
import '../../../domain/scheduling/next_occurrence.dart';
import '../../../platform/alarm_channel.dart';
import '../../../router.dart';
import 'alarm_edit_screen.dart';

/// Loads an alarm for editing, and persists **and schedules** the result.
///
/// Split from the screen for the same reason as `SettingsRoute` and
/// `RingRoute`: the screen is a pure function of its inputs, and everything
/// that needs a database, a navigator or a platform channel lives out here.
///
/// The save path does two things, in this order:
///
/// 1. **Write it to the database.** If this fails there is nothing to schedule.
/// 2. **Register it with `AlarmManager`.** A row in the database that the OS
///    does not know about is an alarm that never rings — which is worse than a
///    failed save, because the list shows it as set.
///
/// A failed *schedule* is logged and left to the reconciler, which re-registers
/// anything missing on the next foreground (P1-9). That is deliberate: the
/// permission may simply not be granted yet, and refusing the save would lose
/// the user's input over something recoverable.
class AlarmEditRoute extends ConsumerWidget {
  const AlarmEditRoute({
    super.key,
    this.alarmId,
    this.channel = const AlarmChannel(),
  });

  /// Null for a new alarm.
  final int? alarmId;

  final AlarmChannel channel;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(alarmsProvider).value ?? const <Alarm>[];
    final existing = alarmId == null
        ? null
        : alarms.where((a) => a.id == alarmId).firstOrNull;

    // An edit route for an id that no longer exists — deleted from another
    // screen, or a stale deep link. Falling back to a new alarm is friendlier
    // than an error page and cannot corrupt anything: it saves as an insert.
    if (alarmId != null && existing == null) {
      AppLog.warn(
        'Alarm $alarmId not found; editing a new one', // copy-ignore: log
        name: 'edit',
      );
    }

    return AlarmEditScreen(
      initial: existing ?? _blankAlarm(),
      isNew: existing == null,
      onCancel: () => context.pop(),
      onPractice: (mission) => context.push(Routes.practice, extra: mission),
      onDelete: existing == null
          ? null
          : () async {
              await _delete(ref, existing.id);
              if (context.mounted) context.pop();
            },
      onSave: (alarm) async {
        await _save(ref, alarm, isNew: existing == null);
        if (context.mounted) context.pop();
      },
    );
  }

  Future<void> _save(WidgetRef ref, Alarm alarm, {required bool isNew}) async {
    final repository = ref.read(alarmRepositoryProvider);
    final Alarm saved;
    if (isNew) {
      saved = await repository.add(alarm);
    } else {
      await repository.update(alarm);
      saved = alarm;
    }

    if (!saved.enabled) {
      // A disabled alarm is deliberately not registered with the OS. Toggling
      // it back on goes through the list, which schedules it then.
      await channel.cancel(saved.id);
      return;
    }

    // Null when the alarm can never fire — a repeat with no days selected.
    // Nothing to register, and no error either.
    final next = nextOccurrence(saved, DateTime.now(), tz.local);
    if (next == null) {
      await channel.cancel(saved.id);
      return;
    }

    final result = await channel.schedule(saved, next);
    if (result.isErr) {
      // Not fatal, and not silently swallowed either: the reconciler
      // re-registers anything missing on the next foreground, and the most
      // likely cause is a permission the user has not granted yet.
      AppLog.warn(
        'Alarm ${saved.id} saved but not scheduled', // copy-ignore: log
        name: 'edit',
      );
    }
  }

  /// A new alarm's starting point: 07:00, one-off, enabled, with the app's
  /// default mission. `id: 0` marks it as unsaved — the DAO assigns the real
  /// one on insert.
  static Alarm _blankAlarm() => const Alarm(id: 0, hour: 7, minute: 0);

  Future<void> _delete(WidgetRef ref, int id) async {
    // Cancel first. A deleted row whose registration survives is an alarm the
    // user can no longer turn off from the app, which is worse than one that
    // fails to ring.
    await channel.cancel(id);
    await ref.read(alarmRepositoryProvider).delete(id);
  }
}
