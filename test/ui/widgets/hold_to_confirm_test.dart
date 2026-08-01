import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/motion.dart';
import 'package:reveille/ui/widgets/hold_to_confirm.dart';

import '../../support/pump.dart';

/// The abort control is the one piece of UI in this app with a safety
/// requirement attached, so it gets the most attention of any component.
/// Two behaviours must hold absolutely: it fires only after the full hold, and
/// an early release forfeits all progress.
void main() {
  const hold = Duration(seconds: 10);

  /// Presses and holds, then pumps far enough for the tap recogniser to clear
  /// its deadline and the hold to actually begin.
  ///
  /// Without this the timing reads wrong: `startGesture` only queues the
  /// pointer, `onTapDown` does not fire until the recogniser's 100ms deadline
  /// elapses, and the animation ticker takes its baseline from the first frame
  /// after that. Elapsed hold time is therefore measured from here, not from
  /// the gesture.
  Future<TestGesture> armAndHold(WidgetTester tester) async {
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(HoldToConfirm)),
    );
    await tester.pump(const Duration(milliseconds: 250));
    return gesture;
  }

  Future<int Function()> pumpControl(
    WidgetTester tester, {
    Duration duration = hold,
    bool disableAnimations = false,
  }) async {
    var fired = 0;
    await pumpInApp(
      tester,
      HoldToConfirm(
        label: 'hold to abort',
        duration: duration,
        onConfirmed: () => fired++,
      ),
      disableAnimations: disableAnimations,
    );
    return () => fired;
  }

  testWidgets('does not fire before the full duration has elapsed', (
    tester,
  ) async {
    final fired = await pumpControl(tester);
    final gesture = await armAndHold(tester);

    // Walk right up to the boundary. 9.9 seconds of a 10 second hold is still
    // not an abort.
    await tester.pump(const Duration(milliseconds: 9900));
    expect(fired(), 0, reason: 'fired early — the safety delay is not real');

    await tester.pump(const Duration(milliseconds: 300));
    expect(fired(), 1, reason: 'did not fire after the full hold');

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('releasing early cancels and fires nothing', (tester) async {
    final fired = await pumpControl(tester);
    final gesture = await armAndHold(tester);

    await tester.pump(const Duration(seconds: 9));
    await gesture.up();
    await tester.pump(const Duration(seconds: 5));

    expect(fired(), 0);
  });

  testWidgets('progress is forfeited — three short holds do not add up', (
    tester,
  ) async {
    // The failure this guards against: a user tapping repeatedly and
    // accumulating enough total contact time to silence the alarm without ever
    // making the deliberate ten-second commitment.
    final fired = await pumpControl(tester);

    for (var i = 0; i < 3; i++) {
      final gesture = await armAndHold(tester);
      await tester.pump(const Duration(seconds: 4));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
    }

    expect(fired(), 0, reason: '12s of contact must not equal a 10s hold');
  });

  testWidgets('a cancelled gesture also forfeits progress', (tester) async {
    final fired = await pumpControl(tester);
    final gesture = await armAndHold(tester);

    await tester.pump(const Duration(seconds: 5));
    await gesture.cancel();
    await tester.pump(const Duration(seconds: 10));

    expect(fired(), 0);
  });

  testWidgets('fires exactly once, not repeatedly, while still held', (
    tester,
  ) async {
    final fired = await pumpControl(tester);
    final gesture = await armAndHold(tester);

    await tester.pump(hold + const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 5));

    expect(fired(), 1);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('the hold is NOT shortened when animations are disabled', (
    tester,
  ) async {
    // Deliberate divergence from every other component. Reduce-motion must not
    // turn a ten-second safety delay into an instant one — see the class doc.
    final fired = await pumpControl(tester, disableAnimations: true);
    final gesture = await armAndHold(tester);

    await tester.pump(const Duration(milliseconds: 500));
    expect(
      fired(),
      0,
      reason: 'reduce-motion must not bypass the safety delay',
    );

    await tester.pump(hold);
    expect(fired(), 1);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('respects a custom duration from settings', (tester) async {
    final fired = await pumpControl(
      tester,
      duration: const Duration(seconds: 3),
    );
    final gesture = await armAndHold(tester);

    await tester.pump(const Duration(milliseconds: 2800));
    expect(fired(), 0);
    await tester.pump(const Duration(milliseconds: 400));
    expect(fired(), 1);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('defaults to the ten second product constant', (tester) async {
    await pumpInApp(
      tester,
      HoldToConfirm(label: 'hold to abort', onConfirmed: () {}),
    );

    final widget = tester.widget<HoldToConfirm>(find.byType(HoldToConfirm));
    expect(widget.duration, Motion.abortHold);
    expect(widget.duration, const Duration(seconds: 10));
  });

  testWidgets('meets the minimum tap target and exposes a hold hint', (
    tester,
  ) async {
    await pumpInApp(
      tester,
      HoldToConfirm(label: 'hold to abort', onConfirmed: () {}),
    );

    expect(
      tester.getSize(find.byType(HoldToConfirm)).height,
      greaterThanOrEqualTo(48),
    );

    // A screen reader cannot convey "hold", so the hint has to say it.
    final semantics = tester.getSemantics(find.byType(HoldToConfirm));
    expect(semantics.hint, contains('hold'));
    expect(semantics.hint, contains('10'));
  });
}
