import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/models/mission.dart';
import 'package:reveille/l10n/strings.dart';
import 'package:reveille/ui/format.dart';
import 'package:reveille/ui/theme/typography.dart';
import 'package:reveille/ui/widgets/clock_text.dart';

import '../support/pump.dart';

/// The UI defects a real device showed, pinned so they cannot come back.
void main() {
  group('the hero clock', () {
    testWidgets('never wraps, however narrow the screen', (tester) async {
      // `clockHero` is 104sp in an expanded face, so "21:21" is wider than a
      // phone. The home screen rendered it as "21:2" with a lone "1" beneath,
      // which is the signature element of the app breaking on its most-seen
      // screen.
      await pumpInApp(
        tester,
        const SizedBox(width: 200, child: ClockText('21:21')),
      );

      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.byType(Text));
      expect(text.maxLines, 1);
      expect(text.softWrap, isFalse);
      expect(
        find.byType(FittedBox),
        findsOneWidget,
        reason: 'it scales down rather than overflowing',
      );
    });

    testWidgets('still honours the caller\'s style', (tester) async {
      await pumpInApp(
        tester,
        const ClockText('06:30', style: ReveilleType.displaySm),
      );

      final text = tester.widget<Text>(find.byType(Text));
      expect(text.style!.fontSize, ReveilleType.displaySm.fontSize);
    });
  });

  group('an alarm row', () {
    test('does not print the schedule twice', () {
      // The card already shows the repeat beside the time, so an unlabelled
      // alarm read "21:21 Once" above "Once · 20 pushups".
      final subtitle = AlarmListStrings.alarmRowSubtitle(
        missionSummary: '20 pushups',
      );

      expect(subtitle, '20 pushups');
      expect(subtitle, isNot(contains(AlarmEditStrings.repeatOnce)));
    });

    test('leads with the label when there is one', () {
      expect(
        AlarmListStrings.alarmRowSubtitle(
          missionSummary: '20 pushups',
          label: 'Gym',
        ),
        'Gym · 20 pushups',
      );
    });
  });

  group('placement copy', () {
    test('every exercise says where the phone goes', () {
      // The editor and the calibration screen read the same mapping. A
      // variant with no placement line would leave someone choosing between
      // "Pushups" and "Pushups, phone flat" with nothing to go on.
      for (final type in ExerciseType.values) {
        final (title, body, _) = Fmt.placement(type);
        expect(title, isNotEmpty, reason: type.name);
        expect(body, contains('1. '), reason: '${type.name} needs steps');
      }
    });

    test('the two pushup placements are told apart', () {
      final (flat, _, _) = Fmt.placement(ExerciseType.floorPushup);
      final (propped, _, _) = Fmt.placement(ExerciseType.pushup);

      expect(flat, isNot(propped));
    });
  });
}
