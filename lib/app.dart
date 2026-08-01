import 'package:flutter/material.dart';

import 'ui/theme/colors.dart';
import 'ui/theme/theme.dart';

/// Root of the application.
///
/// Routing arrives in P1-10; for now this is a blank themed surface, which is
/// deliberately not the Flutter counter demo — the build plan is explicit that
/// the scaffold must not ship template code.
class ReveilleApp extends StatelessWidget {
  const ReveilleApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Reveille',
        debugShowCheckedModeBanner: false,
        theme: buildReveilleTheme(),
        home: const _Placeholder(),
      );
}

class _Placeholder extends StatelessWidget {
  const _Placeholder();

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: ReveilleColors.of(context).ink,
        child: const SizedBox.expand(),
      );
}
