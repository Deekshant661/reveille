import 'package:timezone/timezone.dart' as tz;

import '../core/log.dart';
import '../domain/ports/alarm_repository.dart';
import '../domain/scheduling/next_occurrence.dart';
import '../platform/alarm_channel.dart';

/// What a reconciliation pass found and did.
///
/// Returned rather than only logged so the caller — and the tests — can see
/// what happened. The counts are also the app's only telemetry for OEM alarm
/// killers, and they stay on the device.
class ReconcileReport {
  const ReconcileReport({
    this.expected = 0,
    this.alreadyScheduled = 0,
    this.reregistered = 0,
    this.failed = 0,
    this.cancelledStale = 0,
    this.channelUnavailable = false,
  });

  /// Enabled alarms the database says should be registered.
  final int expected;

  final int alreadyScheduled;

  /// Alarms the OS had lost and we put back. **Any non-zero value here is a
  /// finding**: on a healthy device this should always be zero after the first
  /// pass, so a device that repeatedly re-registers is one whose manufacturer
  /// is dropping our alarms.
  final int reregistered;

  final int failed;

  /// Ids the OS held that the database no longer knows about.
  final int cancelledStale;

  /// The channel could not be reached, so nothing was changed.
  final bool channelUnavailable;

  bool get foundDiscrepancy => reregistered > 0 || cancelledStale > 0;

  @override
  String toString() =>
      'expected=$expected ok=$alreadyScheduled reregistered=$reregistered '
      'failed=$failed stale=$cancelledStale unavailable=$channelUnavailable';
}

/// Compares what the database believes against what the OS actually holds, and
/// repairs the difference.
///
/// Run on every app foreground. This is the main defence against manufacturer
/// battery managers silently dropping alarms — there is no callback for "your
/// alarm was cancelled by the system", so the only way to find out is to ask.
class AlarmReconciler {
  const AlarmReconciler({
    required AlarmRepository repository,
    required AlarmChannel channel,
    required tz.Location location,
  }) : this._(repository, channel, location);

  const AlarmReconciler._(this._repository, this._channel, this._location);

  final AlarmRepository _repository;
  final AlarmChannel _channel;
  final tz.Location _location;

  Future<ReconcileReport> reconcile(DateTime now) async {
    final idsResult = await _channel.scheduledIds();

    // A failed query is NOT an empty list. Treating it as one would mean
    // re-registering every alarm on any transient channel error, and Huawei's
    // PowerGenie restricts apps it sees scheduling frequently. Do nothing and
    // try again on the next foreground.
    if (idsResult.isErr) {
      AppLog.warn(
        'Reconciliation skipped: could not read scheduled ids',
        name: 'reconcile',
      );
      return const ReconcileReport(channelUnavailable: true);
    }

    final scheduled = idsResult.valueOrNull!.toSet();
    final enabled = await _repository.getEnabled();

    var alreadyScheduled = 0;
    var reregistered = 0;
    var failed = 0;

    for (final alarm in enabled) {
      if (scheduled.contains(alarm.id)) {
        alreadyScheduled++;
        continue;
      }

      final next = nextOccurrence(alarm, now, _location);
      if (next == null) {
        // An enabled alarm with no next occurrence is a corrupted row. Skip it
        // rather than throwing; one bad alarm must not stop the rest being
        // repaired.
        AppLog.warn(
          'Alarm ${alarm.id} is enabled but has no next occurrence',
          name: 'reconcile',
        );
        failed++;
        continue;
      }

      final result = await _channel.schedule(alarm, next);
      if (result.isOk) {
        reregistered++;
      } else {
        failed++;
        AppLog.warn(
          'Could not re-register alarm ${alarm.id}: '
          '${result.errorOrNull?.name}',
          name: 'reconcile',
        );
      }
    }

    // The other direction: ids the OS holds that we no longer want. Left in
    // place these fire an alarm the user has deleted, which is worse than a
    // missed one — it is an alarm they cannot turn off from the app.
    final wanted = enabled.map((a) => a.id).toSet();
    final stale = scheduled.difference(wanted);
    var cancelledStale = 0;
    for (final id in stale) {
      final result = await _channel.cancel(id);
      if (result.isOk) cancelledStale++;
    }

    final report = ReconcileReport(
      expected: enabled.length,
      alreadyScheduled: alreadyScheduled,
      reregistered: reregistered,
      failed: failed,
      cancelledStale: cancelledStale,
    );

    if (report.foundDiscrepancy) {
      // Deliberately a warning, not info. A discrepancy means the OS and our
      // database disagreed, which on a healthy device should never happen
      // twice — this line is the breadcrumb that identifies a hostile OEM
      // during the Phase 5 reliability run.
      AppLog.warn(
        'Reconciliation repaired a discrepancy: $report',
        name: 'reconcile',
      );
    } else {
      AppLog.debug('Reconciliation clean: $report', name: 'reconcile');
    }

    return report;
  }
}

/// Convenience for the app-foreground hook.
Future<ReconcileReport> reconcileNow({
  required AlarmRepository repository,
  required AlarmChannel channel,
  required tz.Location location,
  DateTime? now,
}) => AlarmReconciler(
  repository: repository,
  channel: channel,
  location: location,
).reconcile(now ?? DateTime.now());
