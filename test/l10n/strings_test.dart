import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/domain/rep/rep_state_machine.dart';
import 'package:reveille/l10n/strings.dart';

void main() {
  group('hint copy', () {
    test('every key in the native contract has copy', () {
      // A key with no copy is a hint the user never sees. The native engines
      // emit these, so a gap here is silent on a device and invisible in
      // review — which is exactly why it is asserted.
      for (final key in HintStrings.contractKeys) {
        expect(
          HintStrings.byKey[key],
          isNotNull,
          reason:
              'hint key "$key" from docs/05_NATIVE_CONTRACTS.md has no copy',
        );
        expect(HintStrings.byKey[key], isNotEmpty, reason: key);
      }
    });

    test('the map contains no keys the contract does not define', () {
      // Catches a typo'd key that would silently never fire.
      for (final key in HintStrings.byKey.keys) {
        expect(
          HintStrings.contractKeys,
          contains(key),
          reason: '"$key" is not in the native contract',
        );
      }
    });

    test('every key the engine can emit has copy', () {
      // Closes the loop the other way: HintStrings.contractKeys is
      // transcribed from the doc, Hint.all is what the code can actually
      // produce. If they diverge, a real hint goes silent on a device.
      for (final key in Hint.all) {
        expect(
          HintStrings.byKey[key],
          isNotNull,
          reason: 'the engine can emit "$key" but there is no copy for it',
        );
      }
      expect(Hint.all.toSet(), HintStrings.contractKeys.toSet());
    });

    test('all sixteen contract keys are covered', () {
      expect(HintStrings.contractKeys, hasLength(16));
      expect(HintStrings.byKey, hasLength(16));
    });

    test('lookup returns null for unknown and absent keys', () {
      // Deliberate: showing a raw key like `hips_piking` to a half-asleep user
      // is worse than showing nothing.
      expect(HintStrings.of(null), isNull);
      expect(HintStrings.of('not_a_real_key'), isNull);
      expect(HintStrings.of('too_fast'), 'Slow down');
    });

    test('hints state the fix, not the fault', () {
      // The product spec is explicit: "Go lower" beats "Invalid rep".
      const bannedWords = <String>['invalid', 'error', 'failed', 'wrong rep'];

      for (final entry in HintStrings.byKey.entries) {
        final lower = entry.value.toLowerCase();
        for (final banned in bannedWords) {
          expect(
            lower,
            isNot(contains(banned)),
            reason: '"${entry.key}" says what is wrong, not what to do',
          );
        }
      }
    });

    test('hints are short enough to read mid-rep', () {
      for (final entry in HintStrings.byKey.entries) {
        expect(
          entry.value.length,
          lessThanOrEqualTo(45),
          reason: '"${entry.key}" is too long to read while squatting',
        );
      }
    });
  });

  group('OEM instructions', () {
    test('every manufacturer in the contract has bespoke copy', () {
      const profiles = <String>[
        'xiaomi',
        'samsung',
        'huawei',
        'oppo',
        'vivo',
        'oneplus',
        'realme',
      ];

      for (final profile in profiles) {
        final copy = OnboardingStrings.oemCopy(profile);
        expect(
          copy,
          isNot(OnboardingStrings.oemGeneric),
          reason: '$profile falls back to generic copy',
        );
        expect(copy.length, greaterThan(40), reason: profile);
      }
    });

    test('unknown manufacturers get the generic path', () {
      expect(
        OnboardingStrings.oemCopy('nothing'),
        OnboardingStrings.oemGeneric,
      );
      expect(
        OnboardingStrings.oemCopy('generic'),
        OnboardingStrings.oemGeneric,
      );
    });

    test('each OEM names the setting the user is hunting for', () {
      // "Enable autostart" is useless when the menu calls it something else.
      expect(OnboardingStrings.oemCopy('xiaomi'), contains('Autostart'));
      expect(OnboardingStrings.oemCopy('samsung'), contains('Sleeping apps'));
      expect(OnboardingStrings.oemCopy('huawei'), contains('App launch'));
      expect(OnboardingStrings.oemCopy('oppo'), contains('auto launch'));
      expect(OnboardingStrings.oemCopy('vivo'), contains('background'));
      expect(OnboardingStrings.oemCopy('oneplus'), contains('optimis'));
      expect(OnboardingStrings.oemCopy('realme'), contains('auto launch'));
    });
  });

  group('voice', () {
    test('the empty state is the spec copy verbatim', () {
      expect(
        AlarmListStrings.emptyState,
        "No alarms yet. Add one and it'll wake you properly.",
      );
    });

    test('the primary action says what happens', () {
      // "Start squats", not "Continue".
      expect(ExerciseStrings.startAction('Squats'), 'Start squats');
      expect(
        ExerciseStrings.startAction('Jumping jacks'),
        'Start jumping jacks',
      );
    });

    test('the counter counts down remaining, not up completed', () {
      expect(MissionStrings.toGo, 'To go');
    });

    test('the next alarm is stated as a duration', () {
      expect(AlarmListStrings.inDuration('7h 12m'), 'in 7h 12m');
    });

    test('no copy shouts at the user', () {
      final all = <String>[
        AlarmListStrings.emptyState,
        RingStrings.timeToMove,
        MissionStrings.getInPosition,
        OnboardingStrings.cameraBody,
        SettingsStrings.privacyStatement,
        ...HintStrings.byKey.values,
      ];

      for (final s in all) {
        expect(s, isNot(contains('!')), reason: 'no exclamation marks at 5am');
      }
    });
  });

  group('pluralisation', () {
    test('rep counts read correctly at one and many', () {
      expect(MissionStrings.repsCompleted(1), '1 rep');
      expect(MissionStrings.repsCompleted(20), '20 reps');
    });

    test('streak days read correctly at one and many', () {
      expect(StatsStrings.days(1), '1 day');
      expect(StatsStrings.days(3), '3 days');
      expect(MissionStrings.streak(1), '1 day streak');
      expect(MissionStrings.streak(9), '9 day streak');
    });

    test('mission summaries lowercase the exercise', () {
      expect(ExerciseStrings.summary(20, 'Squats'), '20 squats');
    });
  });

  group('weekdays', () {
    test('there are seven of each, Monday first', () {
      expect(WeekdayStrings.short, hasLength(7));
      expect(WeekdayStrings.long, hasLength(7));
      expect(WeekdayStrings.short.first, 'Mon');
      expect(WeekdayStrings.long.last, 'Sunday');
    });
  });

  group('privacy copy is truthful', () {
    test('states no network, no recording, no analytics', () {
      final s = SettingsStrings.privacyStatement.toLowerCase();

      expect(s, contains('no internet permission'));
      expect(s, contains('never written to storage'));
      expect(s, contains('no analytics'));
      expect(s, contains('encrypted'));
    });

    test('the onboarding camera screen makes the same promise', () {
      expect(
        OnboardingStrings.cameraPrivacy.toLowerCase(),
        contains('no internet permission'),
      );
    });
  });
}
