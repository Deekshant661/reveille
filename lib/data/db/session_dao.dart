import 'package:drift/drift.dart';

import '../../domain/models/mission.dart';
import 'database.dart';

part 'session_dao.g.dart';

/// Reads and writes mission sessions, and derives the streak.
@DriftAccessor(tables: [MissionSessions])
class SessionDao extends DatabaseAccessor<ReveilleDatabase>
    with _$SessionDaoMixin {
  SessionDao(super.db);

  /// Most recent first, which is how the stats screen lists them.
  Stream<List<MissionSession>> watchRecent({int limit = 50}) =>
      (select(missionSessions)
            ..orderBy([
              (s) => OrderingTerm(
                expression: s.startedAt,
                mode: OrderingMode.desc,
              ),
            ])
            ..limit(limit))
          .watch()
          .map((rows) => rows.map((r) => r.toDomain()).toList());

  Future<List<MissionSession>> getAll() async {
    final rows =
        await (select(missionSessions)..orderBy([
              (s) => OrderingTerm(
                expression: s.startedAt,
                mode: OrderingMode.desc,
              ),
            ]))
            .get();
    return rows.map((r) => r.toDomain()).toList();
  }

  Future<MissionSession> insert(MissionSession session) async {
    final id = await into(missionSessions).insert(sessionToCompanion(session));
    return session.copyWith(id: id);
  }

  /// Proportion of sessions that were completed rather than aborted or failed.
  /// Returns 0 when there is nothing to average, rather than NaN.
  Future<double> completionRate() async {
    final all = await getAll();
    if (all.isEmpty) return 0;
    final done = all.where((s) => s.completed).length;
    return done / all.length;
  }
}

/// Consecutive days, ending today or yesterday, on which a mission was
/// completed.
///
/// Pure so it can be tested without a database — the streak rule has more edge
/// cases than it looks like it does, and they are all about day boundaries.
///
/// Rules, and why:
/// - Only completed sessions count. An abort deliberately breaks the streak;
///   that is the whole point of making the abort unpleasant.
/// - Days are counted in **local** time, because a streak is a human thing
///   about mornings, not a UTC-midnight thing.
/// - A streak survives until the end of today. If you completed yesterday and
///   it is now 09:00 today, the streak is intact — you have not failed until
///   the day is out. Ending the streak at midnight would punish someone for
///   checking the app before their alarm.
int currentStreak(List<MissionSession> sessions, DateTime now) {
  final completedDays = sessions
      .where((s) => s.completed)
      .map((s) => _dayOf(s.startedAt.toLocal()))
      .toSet();

  if (completedDays.isEmpty) return 0;

  final today = _dayOf(now);
  final yesterday = _dayOf(now.subtract(const Duration(days: 1)));

  // Anchor on today if there is a session today, otherwise on yesterday. If
  // neither, the streak has already lapsed.
  DateTime cursor;
  if (completedDays.contains(today)) {
    cursor = today;
  } else if (completedDays.contains(yesterday)) {
    cursor = yesterday;
  } else {
    return 0;
  }

  var streak = 0;
  while (completedDays.contains(cursor)) {
    streak++;
    cursor = _dayOf(cursor.subtract(const Duration(days: 1)));
  }
  return streak;
}

/// Midnight local on the day containing [t]. Constructed from calendar fields
/// so a DST transition cannot shift the day boundary.
DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
