import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'router.dart';
import 'ui/theme/theme.dart';

/// Root of the application.
///
/// [initialLocation] exists because the native ring activity boots Flutter
/// straight onto `/ring/<id>` rather than onto the alarm list — see
/// `RingActivity.getInitialRoute()`. Flutter reads that as the initial route,
/// so nothing else has to be wired for the alarm path to work.
class ReveilleApp extends StatelessWidget {
  ReveilleApp({super.key, String initialLocation = Routes.alarmList})
    : _router = buildRouter(initialLocation: initialLocation);

  final GoRouter _router;

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Reveille',
    debugShowCheckedModeBanner: false,
    theme: buildReveilleTheme(),
    routerConfig: _router,
  );
}
