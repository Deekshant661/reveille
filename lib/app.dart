import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'platform/ios_version.dart';
import 'router.dart';
import 'ui/screens/onboarding/ios_gate_screen.dart';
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
  Widget build(BuildContext context) {
    // Gated above the router, not inside it. There is no route worth reaching
    // on an unsupported OS — a deep link from a stale alarm registration would
    // otherwise land straight on the ring screen with no working alarm behind
    // it, which is a worse experience than the honest explanation.
    if (IosVersion.isUnsupported) {
      return MaterialApp(
        title: 'Reveille',
        debugShowCheckedModeBanner: false,
        theme: buildReveilleTheme(),
        home: const IosGateScreen(),
      );
    }

    return MaterialApp.router(
      title: 'Reveille',
      debugShowCheckedModeBanner: false,
      theme: buildReveilleTheme(),
      routerConfig: _router,
    );
  }
}
