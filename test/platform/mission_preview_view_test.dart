import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/platform/mission_preview_view.dart';
import 'package:reveille/ui/theme/colors.dart';

import '../support/pump.dart';

/// What can be checked without a camera.
///
/// The preview surface itself is device-only and is marked BLOCKED-DEVICE in
/// PROGRESS.md. What is testable here is the contract around it: the view type
/// string, the fallback when no native implementation exists, and that the
/// preview does not swallow the gestures the abort control needs.
void main() {
  test('the view type matches the native registration', () {
    // MissionPreviewFactory.VIEW_TYPE in Kotlin, and the iOS registration in
    // P3-5. A mismatch fails at runtime with an error that does not name it.
    expect(MissionPreviewView.viewType, 'dev.reveille/preview');
  });

  testWidgets('falls back to ink where there is no native preview', (
    tester,
  ) async {
    // Rendering ink rather than throwing is what keeps the mission screen
    // testable at all, and on a device where the view genuinely fails it
    // leaves the counter and abort control readable over a dark background.
    MissionPreviewView.suppressForTesting = true;
    addTearDown(() => MissionPreviewView.suppressForTesting = false);

    await pumpInApp(tester, const MissionPreviewView());

    expect(tester.takeException(), isNull);

    final boxes = tester.widgetList<ColoredBox>(find.byType(ColoredBox));
    expect(
      boxes.any((b) => b.color == ReveilleColors.inkValue),
      isTrue,
      reason: 'a failed preview must leave the overlay readable, not crash',
    );
  });

  testWidgets('does not throw on any target platform', (tester) async {
    // Guards the switch: a platform added later without a branch would throw
    // at runtime on the mission screen, with the alarm ringing.
    MissionPreviewView.suppressForTesting = true;

    try {
      for (final platform in TargetPlatform.values) {
        debugDefaultTargetPlatformOverride = platform;
        await pumpInApp(tester, const MissionPreviewView());
        expect(tester.takeException(), isNull, reason: platform.name);
      }
    } finally {
      debugDefaultTargetPlatformOverride = null;
      MissionPreviewView.suppressForTesting = false;
    }
  });

  testWidgets('creates a real platform view on Android when not suppressed', (
    tester,
  ) async {
    // The other half: suppression must not be the only path, or the fallback
    // would be all this widget ever does and nobody would notice.
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    try {
      await pumpInApp(tester, const MissionPreviewView());
      expect(find.byType(AndroidView), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });
}
