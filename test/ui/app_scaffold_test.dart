import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/app.dart';
import 'package:reveille/ui/theme/colors.dart';

/// P0-1 asks for `flutter run` to show a blank themed screen with no counter.
/// There is no Android emulator or Xcode install on this machine, so these
/// assertions stand in for the manual run — and they are the stronger check,
/// because "no counter demo survived" is something a human eyeballing a screen
/// can miss and a test cannot.
void main() {
  testWidgets('boots to a blank screen painted in ink', (tester) async {
    await tester.pumpWidget(const ReveilleApp());

    final surfaces = tester.widgetList<ColoredBox>(find.byType(ColoredBox));
    expect(
      surfaces.any((b) => b.color == ReveilleColors.inkValue),
      isTrue,
      reason: 'the app background must be the ink token',
    );
  });

  testWidgets('no counter demo survives anywhere in the tree', (tester) async {
    await tester.pumpWidget(const ReveilleApp());

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(find.textContaining('counter'), findsNothing);
    expect(find.textContaining('Flutter Demo'), findsNothing);
    expect(find.byIcon(Icons.add), findsNothing);
  });

  testWidgets('theme is dark only and carries the Reveille tokens', (
    tester,
  ) async {
    await tester.pumpWidget(const ReveilleApp());

    final context = tester.element(find.byType(Navigator));
    final theme = Theme.of(context);

    expect(theme.brightness, Brightness.dark);
    expect(
      theme.extension<ReveilleColors>(),
      isNotNull,
      reason: 'widgets read tokens from the ThemeExtension, not from hex',
    );
    expect(ReveilleColors.of(context).sodium, ReveilleColors.sodiumValue);
  });
}
