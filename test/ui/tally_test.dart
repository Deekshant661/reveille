import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/ui/theme/colors.dart';
import 'package:reveille/ui/widgets/tally.dart';

import '../support/pump.dart';

/// Records what a painter actually drew, so the tally's output can be asserted
/// rather than only photographed.
///
/// A golden alone would prove the pixels have not changed without proving they
/// were ever right; counting strokes pins the behaviour that matters — how
/// many marks, in which colour.
class _RecordingCanvas implements Canvas {
  final List<({Offset from, Offset to, Color color, double width})> lines = [];

  @override
  void drawLine(Offset p1, Offset p2, Paint paint) {
    lines.add((from: p1, to: p2, color: paint.color, width: paint.strokeWidth));
  }

  @override
  void noSuchMethod(Invocation invocation) {}
}

void main() {
  const size = Size(300, 60);

  ({int earned, int pending}) countMarks({
    required int completed,
    required int target,
    int seed = 7,
    double flash = 0,
  }) {
    final canvas = _RecordingCanvas();
    TallyPainter(
      completed: completed,
      target: target,
      seed: seed,
      flash: flash,
      earned: ReveilleColors.chalkValue,
      pending: ReveilleColors.sodiumDimValue,
      celebrate: ReveilleColors.mossValue,
    ).paint(canvas, size);

    var earned = 0;
    var pending = 0;
    for (final line in canvas.lines) {
      if (line.color.a > 0.5) {
        earned++;
      } else {
        pending++;
      }
    }
    return (earned: earned, pending: pending);
  }

  group('mark counts', () {
    for (final completed in <int>[0, 1, 4, 5, 6, 20]) {
      test('$completed of 20 draws $completed earned marks', () {
        final counts = countMarks(completed: completed, target: 20);

        expect(counts.earned, completed);
        expect(
          counts.earned + counts.pending,
          20,
          reason: 'the full target is always drawn, earned or pending',
        );
      });
    }

    test('the remaining target is pre-drawn so the user can see the goal', () {
      final counts = countMarks(completed: 0, target: 20);

      expect(counts.pending, 20);
      expect(counts.earned, 0);
    });

    test('a completed set draws every mark as earned', () {
      final counts = countMarks(completed: 20, target: 20);

      expect(counts.earned, 20);
      expect(counts.pending, 0);
    });

    test('overshooting the target does not draw extra marks', () {
      // The engine stops at the target, but the widget must not be the thing
      // that breaks if it ever does not.
      final counts = countMarks(completed: 25, target: 20);

      expect(counts.earned + counts.pending, 20);
    });

    test('a zero target draws nothing rather than dividing by zero', () {
      final counts = countMarks(completed: 0, target: 0);

      expect(counts.earned + counts.pending, 0);
    });
  });

  group('the seed produces identical output across rebuilds', () {
    List<({Offset from, Offset to, Color color, double width})> render(
      int seed,
    ) {
      final canvas = _RecordingCanvas();
      TallyPainter(
        completed: 7,
        target: 20,
        seed: seed,
        earned: ReveilleColors.chalkValue,
        pending: ReveilleColors.sodiumDimValue,
        celebrate: ReveilleColors.mossValue,
      ).paint(canvas, size);
      return canvas.lines;
    }

    test('the same seed draws the same wall twice', () {
      // Without this the jitter would re-randomise on every frame and the
      // whole wall would crawl — beside a 128px counter, nauseating.
      final a = render(42);
      final b = render(42);

      expect(a.length, b.length);
      for (var i = 0; i < a.length; i++) {
        expect(a[i].from, b[i].from, reason: 'stroke $i start');
        expect(a[i].to, b[i].to, reason: 'stroke $i end');
        expect(a[i].width, b[i].width, reason: 'stroke $i width');
      }
    });

    test('different seeds draw different walls', () {
      // Otherwise the jitter is not doing anything and every session looks
      // machine-printed.
      final a = render(1);
      final b = render(2);

      expect(
        List<Offset>.generate(a.length, (i) => a[i].from),
        isNot(List<Offset>.generate(b.length, (i) => b[i].from)),
      );
    });

    test('a mark does not move as the count rises', () {
      // Jitter is consumed for every mark whether earned or not, so mark 3
      // sits in the same place at 1 rep as at 15.
      final canvasEarly = _RecordingCanvas();
      final canvasLate = _RecordingCanvas();

      TallyPainter(
        completed: 1,
        target: 20,
        seed: 9,
        earned: ReveilleColors.chalkValue,
        pending: ReveilleColors.sodiumDimValue,
        celebrate: ReveilleColors.mossValue,
      ).paint(canvasEarly, size);

      TallyPainter(
        completed: 15,
        target: 20,
        seed: 9,
        earned: ReveilleColors.chalkValue,
        pending: ReveilleColors.sodiumDimValue,
        celebrate: ReveilleColors.mossValue,
      ).paint(canvasLate, size);

      expect(canvasEarly.lines[3].from, canvasLate.lines[3].from);
    });
  });

  group('colour', () {
    test('earned marks are chalk, pending are dim and translucent', () {
      final canvas = _RecordingCanvas();
      TallyPainter(
        completed: 3,
        target: 10,
        seed: 3,
        earned: ReveilleColors.chalkValue,
        pending: ReveilleColors.sodiumDimValue,
        celebrate: ReveilleColors.mossValue,
      ).paint(canvas, size);

      final earned = canvas.lines.where((l) => l.color.a > 0.5).toList();
      final pending = canvas.lines.where((l) => l.color.a <= 0.5).toList();

      expect(earned, hasLength(3));
      for (final line in earned) {
        expect(line.color.toARGB32(), ReveilleColors.chalkValue.toARGB32());
      }
      for (final line in pending) {
        expect(line.color.a, closeTo(0.2, 0.01));
      }
    });

    test('the completion flash tints earned marks towards moss', () {
      final canvas = _RecordingCanvas();
      TallyPainter(
        completed: 5,
        target: 5,
        seed: 3,
        flash: 1,
        earned: ReveilleColors.chalkValue,
        pending: ReveilleColors.sodiumDimValue,
        celebrate: ReveilleColors.mossValue,
      ).paint(canvas, size);

      expect(
        canvas.lines.first.color.toARGB32(),
        ReveilleColors.mossValue.toARGB32(),
      );
    });
  });

  group('repaint', () {
    TallyPainter painter({int completed = 3, int seed = 1, double flash = 0}) =>
        TallyPainter(
          completed: completed,
          target: 10,
          seed: seed,
          flash: flash,
          earned: ReveilleColors.chalkValue,
          pending: ReveilleColors.sodiumDimValue,
          celebrate: ReveilleColors.mossValue,
        );

    test('repaints when the count, seed or flash changes', () {
      expect(painter().shouldRepaint(painter(completed: 4)), isTrue);
      expect(painter().shouldRepaint(painter(seed: 2)), isTrue);
      expect(painter().shouldRepaint(painter(flash: 0.5)), isTrue);
    });

    test('does not repaint when nothing changed', () {
      expect(painter().shouldRepaint(painter()), isFalse);
    });
  });

  group('the widget', () {
    testWidgets('renders without exception at every count', (tester) async {
      for (final completed in <int>[0, 1, 5, 20]) {
        await pumpInApp(
          tester,
          SizedBox(
            width: 300,
            height: 60,
            child: Tally(completed: completed, target: 20),
          ),
        );
        expect(tester.takeException(), isNull, reason: '$completed');
      }
    });

    testWidgets('settles instantly under reduced motion', (tester) async {
      await pumpInApp(
        tester,
        const SizedBox(
          width: 300,
          height: 60,
          child: Tally(completed: 1, target: 20),
        ),
        disableAnimations: true,
      );

      // pumpAndSettle completes only if nothing animates indefinitely.
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('animates a new mark on without throwing', (tester) async {
      await pumpInApp(
        tester,
        const SizedBox(
          width: 300,
          height: 60,
          child: Tally(completed: 1, target: 20),
        ),
      );

      await pumpInApp(
        tester,
        const SizedBox(
          width: 300,
          height: 60,
          child: Tally(completed: 2, target: 20),
        ),
      );
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('golden', () {
    testWidgets('a completed five-bar gate', (tester) async {
      await tester.pumpWidget(
        const MediaQuery(
          data: MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: ColoredBox(
              color: ReveilleColors.inkValue,
              child: Center(
                child: SizedBox(
                  width: 300,
                  height: 60,
                  child: Tally(completed: 5, target: 10, seed: 11),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(
        find.byType(ColoredBox).first,
        matchesGoldenFile('goldens/tally_complete_gate.png'),
      );
    });
  });
}
