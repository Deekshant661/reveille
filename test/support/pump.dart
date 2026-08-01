import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/theme.dart';

/// Pumps [child] inside the real app theme.
///
/// Every widget test goes through here rather than building its own
/// `MaterialApp`, so a component is always exercised against the theme it will
/// actually run under. A test that supplies its own bare theme can pass while
/// the component is broken in the app.
Future<void> pumpInApp(
  WidgetTester tester,
  Widget child, {
  bool disableAnimations = false,
  double textScale = 1.0,
  Size? surfaceSize,
}) async {
  if (surfaceSize != null) {
    await tester.binding.setSurfaceSize(surfaceSize);
    addTearDown(() => tester.binding.setSurfaceSize(null));
  }

  await tester.pumpWidget(
    MaterialApp(
      theme: buildReveilleTheme(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: disableAnimations,
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(body: Center(child: child)),
        ),
      ),
    ),
  );
}
