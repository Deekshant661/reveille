import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/mission.dart';
import 'stats_screen.dart';

/// Loads session history and renders [StatsScreen].
///
/// `StatsScreen` is a pure function of its inputs — it computes the streak and
/// completion rate from the list it is handed — so everything that needs a
/// database lives here.
class StatsRoute extends ConsumerWidget {
  const StatsRoute({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sessions =
        ref.watch(sessionsProvider).value ?? const <MissionSession>[];

    // An empty list while loading is the right thing to show: it is also what
    // a first-run user genuinely has, and the screen already handles it
    // (0 streak, 0%) rather than dividing by zero.
    return StatsScreen(sessions: sessions, now: DateTime.now());
  }
}
