import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/theme/colors.dart';

/// The native camera preview, composited into the Flutter tree.
///
/// **Frames never cross the bridge.** This widget is a hole in the Flutter
/// layer through which the platform's own preview surface shows; the pixels
/// are drawn by CameraX on Android and AVFoundation on iOS and are never seen
/// by Dart. That is the central architectural decision of the project — see
/// docs/02_ARCHITECTURE.md — and it is why the mission can hit its framerate
/// budget on low-end hardware.
///
/// Everything the UI draws on top (the counter, the tally, the skeleton
/// overlay) is a normal Flutter widget stacked over this one.
class MissionPreviewView extends StatelessWidget {
  const MissionPreviewView({super.key});

  /// Registered natively as this view type. Must match
  /// `MissionPreviewFactory.VIEW_TYPE` in Kotlin and the iOS registration in
  /// P3-5, or the platform view fails to create at runtime with an error that
  /// does not name the mismatch.
  static const String viewType = 'dev.reveille/preview';

  @override
  Widget build(BuildContext context) {
    // In a widget test, and on any platform without a native implementation,
    // there is nothing to composite. Rendering ink rather than throwing keeps
    // the mission screen testable without a camera — and, on a device where
    // the view genuinely fails, leaves the counter and abort control readable
    // over a dark background instead of over a crash.
    if (!_hasNativeImplementation) {
      return ColoredBox(
        color: ReveilleColors.of(context).ink,
        child: const SizedBox.expand(),
      );
    }

    return switch (defaultTargetPlatform) {
      TargetPlatform.android => const AndroidView(
        viewType: viewType,
        // The preview must not eat gestures: the abort control sits over it,
        // and at 5am a user pressing slightly off-target must still hit it.
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{},
        creationParamsCodec: StandardMessageCodec(),
      ),
      TargetPlatform.iOS => const UiKitView(
        viewType: viewType,
        gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{},
        creationParamsCodec: StandardMessageCodec(),
      ),
      _ => const SizedBox.expand(),
    };
  }

  /// Whether a native preview exists on this platform.
  ///
  /// `kIsWeb` is checked first because `defaultTargetPlatform` reports the
  /// host OS on web, which would otherwise try to create an Android view in a
  /// browser.
  static bool get _hasNativeImplementation {
    if (kIsWeb) return false;
    // A widget test has no native side registered, so creating the platform
    // view would fail. Suppressing it there is what lets the mission screen be
    // tested at all; on a real device this is false and the view is created.
    if (suppressForTesting) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
  }

  /// Set by widget tests that pump a screen containing the preview.
  ///
  /// Deliberately explicit rather than sniffing for a test binding: a screen
  /// test asserting on the counter and the abort control should not silently
  /// depend on how the preview decides where it is running.
  @visibleForTesting
  static bool suppressForTesting = false;
}
