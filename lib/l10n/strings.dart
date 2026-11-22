/// Every user-facing string in the app.
///
/// Voice, per docs/01_PRODUCT_SPEC.md: **plain, direct, awake.** Never chirpy —
/// nobody wants enthusiasm at 5am — and never sarcastic about the user's
/// failure either. Buttons say what happens (`Start squats`, not `Continue`).
/// Errors state the fix (`Step back so your feet are in frame`, not `Invalid`).
///
/// Nothing here is uppercased. The `UtilityLabel` widget uppercases at render
/// time, so these stay readable and stay translatable.
///
/// There is no localisation framework behind this yet and deliberately so —
/// one locale, no plugin, no deferred loading. Centralising the copy now is
/// what makes adding `intl` later a mechanical change rather than a hunt.
library;

/// Alarm list — the home screen.
abstract final class AlarmListStrings {
  static const String appName = 'Reveille';
  static const String nextAlarmLabel = 'Next alarm';
  static const String allAlarmsLabel = 'All alarms';
  static const String addAlarm = 'Add alarm';

  /// Debug-only practice entry. Never rendered in a release build.
  static const String practiceSemantics = 'Practice a mission';
  static const String addAlarmSemantics = 'Add a new alarm';
  static const String settingsSemantics = 'Settings';
  static const String statsSemantics = 'Stats and streaks';

  /// Shown when no alarms exist. Stated in the product spec verbatim.
  static const String emptyState =
      "No alarms yet. Add one and it'll wake you properly.";

  static const String noUpcomingAlarm = 'No alarm set';
  static const String alarmDisabled = 'Off';

  /// `in 7h 12m`. The next alarm is stated as a duration because that is what
  /// a user actually wants to know at 11pm.
  static String inDuration(String duration) => 'in $duration';

  static String enableAlarmSemantics(String time) => 'Enable the $time alarm';
  static String disableAlarmSemantics(String time) => 'Disable the $time alarm';
  static String editAlarmSemantics(String time) => 'Edit the $time alarm';

  /// The next-alarm hero's subtitle: `in 7h 12m · 20 squats`.
  static String nextAlarmSubtitle({
    required String gap,
    required String missionSummary,
  }) => '${inDuration(gap)} · $missionSummary';

  /// The secondary line on an alarm row. Joins whichever parts are present
  /// with a middot, so a labelled alarm reads `Gym · 20 squats` and an
  /// unlabelled one reads `Mon–Fri · 20 squats`.
  /// The second line of an alarm row: what it is for, and what it will ask
  /// of you.
  ///
  /// Deliberately does **not** repeat the schedule. The card already prints
  /// it beside the time, so an unlabelled alarm used to read "21:21 Once"
  /// above "Once · 20 pushups" — the same word twice, in the one place the
  /// eye lands when scanning a list.
  static String alarmRowSubtitle({
    required String missionSummary,
    String? label,
  }) => <String>[
    if (label != null && label.isNotEmpty) label,
    missionSummary,
  ].join(' · ');
}

/// Alarm create/edit.
abstract final class AlarmEditStrings {
  /// Swapping between the wheel and the keypad. Each says what you get, not
  /// what mode you are leaving.
  static const String pickByTyping = 'Type a time';
  static const String pickByScrolling = 'Scroll instead';
  static const String hourField = 'Hour';
  static const String minuteField = 'Minute';
  static const String timeSeparator = ':';

  static const String newAlarmTitle = 'New alarm';
  static const String editAlarmTitle = 'Edit alarm';

  static const String timeLabel = 'Time';
  static const String repeatLabel = 'Repeat';
  static const String labelLabel = 'Label';
  static const String labelHint = 'Optional';
  static const String exerciseLabel = 'Exercise';
  static const String repTargetLabel = 'Reps';
  static const String soundLabel = 'Sound';
  static const String volumeLabel = 'Volume';
  static const String vibrateLabel = 'Vibrate';

  static const String save = 'Save alarm';
  static const String cancel = 'Cancel';
  static const String delete = 'Delete alarm';

  static const String deleteConfirmTitle = 'Delete this alarm?';
  static const String deleteConfirmBody =
      'It will stop ringing and cannot be recovered.';
  static const String deleteConfirm = 'Delete';
  static const String deleteCancel = 'Keep it';

  static const String repeatOnce = 'Once';
  static const String repeatEveryDay = 'Every day';
  static const String repeatWeekdays = 'Mon–Fri';
  static const String repeatWeekends = 'Sat Sun';

  static const String practice = 'Try this exercise now';

  static const String moreReps = 'More reps';
  static const String fewerReps = 'Fewer reps';

  // Distinct per control: a screen reader announcing "Time up" twice on the
  // same screen gives the user no way to tell the two steppers apart.
  /// Fallback stepper labels, when a control does not supply its own.
  static String stepUp(String what) => 'Increase $what';
  static String stepDown(String what) => 'Decrease $what';

  // What a screen reader calls each time wheel.
  static const String hourLabel = 'Hour';
  static const String minuteLabel = 'Minute';
  static const String periodLabel = 'AM or PM';
  static const String am = 'AM';
  static const String pm = 'PM';
}

/// Weekday names for the repeat selector.
abstract final class WeekdayStrings {
  static const List<String> short = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const List<String> long = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
}

/// Exercise names, as shown in the picker and in mission summaries.
abstract final class ExerciseStrings {
  static const String squat = 'Squats';
  static const String jumpingJack = 'Jumping jacks';
  static const String pushup = 'Pushups';
  static const String kneePushup = 'Knee pushups';
  static const String inclinePushup = 'Incline pushups';
  static const String floorPushup = 'Pushups, phone flat';

  /// Appended in the picker when an exercise has not cleared its accuracy
  /// target in Phase 5. Being honest about a beta exercise is better than a
  /// user doing 30 reps because the counter missed 10.
  static const String betaSuffix = 'beta';

  /// `20 squats` — the mission summary on an alarm row.
  static String summary(int reps, String exercise) =>
      '$reps ${exercise.toLowerCase()}';

  /// `Start squats` — the ring screen's only button. Says what happens.
  static String startAction(String exercise) =>
      'Start ${exercise.toLowerCase()}';

  /// The ring screen's hero, read as "20 pushups" by a screen reader while
  /// being drawn as a numeral above a name.
  static String targetSemantics(int reps, String exercise) =>
      summary(reps, exercise);
}

/// Ring screen — what the alarm wakes you to.
abstract final class RingStrings {
  static const String timeToMove = 'Time to move';
  static const String holdToSkip = 'Hold 10s to skip';

  /// Notification copy. Kept short: it may be all a user sees if the
  /// full-screen intent is denied.
  static const String notificationTitle = 'Time to move';
  static const String notificationBody = 'Complete your reps to stop the alarm';
}

/// Mission screen — camera, counting, form feedback.
abstract final class MissionStrings {
  static const String toGo = 'To go';

  /// Spoken form of the counter. "12" alone is ambiguous read aloud; this
  /// gives a screen-reader user the same information a sighted one gets from
  /// the TO GO label beneath it.
  static String remainingSemantics(int remaining) =>
      remaining == 1 ? '1 rep to go' : '$remaining reps to go';
  static const String holdToAbort = 'Hold to abort';

  /// Screen-reader hint for any hold-to-confirm control. A screen reader
  /// cannot convey "hold" from the visual affordance, so it has to be said.
  static String holdHint(int seconds) => 'Press and hold for $seconds seconds';
  static const String getInPosition = 'Get in position';
  static const String recalibrate = 'Recalibrate';

  static const String completeTitle = 'Done';
  static const String abortedTitle = 'Aborted';
  static const String abortedBody = 'Streak broken.';

  static String repsCompleted(int reps) => reps == 1 ? '1 rep' : '$reps reps';
  static String duration(String formatted) => 'in $formatted';
  static String streak(int days) =>
      days == 1 ? '1 day streak' : '$days day streak';

  /// Placement guidance for the pushup calibration card.
  static const String propTitle = 'Stand your phone up beside you';
  static const String propBody =
      '1. Upright on the floor against a wall, screen facing you.\n'
      '2. Lie down side-on to it, about an arm’s length away.\n'
      '3. Your head, hips and feet must all be on screen.';
  static const String propSuggestion =
      'Rather lay the phone flat? Pick “Pushups, phone flat” instead.';

  /// Placement guidance for pushups counted with the phone lying down.
  static const String flatTitle = 'Lay your phone flat on the floor';
  static const String flatBody =
      '1. Screen up, facing the ceiling.\n'
      '2. Directly under your face, where your head comes down.\n'
      '3. Arms straight, and hold still.';
  static const String flatSuggestion =
      'Lower your face towards the screen on every rep.';

  /// Placement guidance for squats. Upright exercises used to get no advice
  /// at all, on the theory that standing in front of a camera is obvious. It
  /// is not: the camera has to see knees and ankles, and a phone at eye level
  /// three feet away sees a torso.
  static const String squatTitle = 'Stand your phone on the floor';
  static const String squatBody =
      '1. Upright against a wall, screen facing into the room.\n'
      '2. Face the phone and step back about three paces.\n'
      '3. Your head and feet must both be on screen.';
  static const String squatSuggestion =
      'Lean it on a book or a shoe if it will not stay upright.';

  /// Placement guidance for jumping jacks. Arms overhead is the half of the
  /// rep that leaves the frame first, so the framing test is the hands.
  static const String jackTitle = 'Stand your phone on the floor';
  static const String jackBody =
      '1. Upright against a wall, screen facing into the room.\n'
      '2. Face the phone and step back about four paces.\n'
      '3. Raise your arms — your hands must stay on screen.';
  static const String jackSuggestion =
      'Leave yourself room to jump without hitting anything.';

  /// Shown while the stable hold is counting down, and once it is satisfied.
  /// "Get in position" stops being useful the moment they are in position.
  static const String holdStill = 'Hold still';
  static const String inPosition = 'In position — starting';
}

/// Form hints.
///
/// The native engines emit a stable **key**, never display text — see
/// docs/05_NATIVE_CONTRACTS.md. Dart maps it here so all user-facing wording
/// lives in one place and the Kotlin and Swift ports never need translating.
///
/// Every hint states the fix rather than the fault. `Go lower` beats
/// `Invalid rep`.
abstract final class HintStrings {
  static const Map<String, String> byKey = <String, String>{
    // Framing and detection
    'out_of_frame': 'Step into frame',
    'no_person': 'Step in front of the camera',
    'low_light': 'Turn on a light',
    'get_into_position': 'Get into position',
    'feet_not_in_frame': "Step back — your feet aren't in frame",

    // Tempo
    'too_fast': 'Slow down',
    'too_slow': 'Keep moving',

    // Depth and form — squats
    'not_deep_enough': 'Go lower',
    'back_not_straight': 'Keep your back straight',

    // Jumping jacks
    'arms_not_up': 'Arms all the way up',
    'feet_not_apart': 'Feet wider',

    // Pushups
    'hips_sagging': 'Lift your hips',
    'hips_piking': 'Lower your hips',
    'signals_disagree': 'Adjust the phone so it can see you',
    'phone_too_low': 'Prop your phone higher',
    'phone_wrong_angle': 'Move the phone to your side',
  };

  /// Copy for [key], or null when the key is unrecognised.
  ///
  /// Returns null rather than a placeholder deliberately: a native build that
  /// emits an unknown key is a contract violation, and showing the raw key to a
  /// half-asleep user would be worse than showing nothing at all. Callers drop
  /// the hint and log it.
  static String? of(String? key) => key == null ? null : byKey[key];

  /// Keys the native contract defines. Used by the P0-11 test to prove the map
  /// is complete — a missing key means a silent hint on a device.
  static const List<String> contractKeys = <String>[
    'out_of_frame',
    'too_fast',
    'too_slow',
    'not_deep_enough',
    'back_not_straight',
    'low_light',
    'no_person',
    'arms_not_up',
    'feet_not_apart',
    'hips_sagging',
    'hips_piking',
    'signals_disagree',
    'phone_too_low',
    'phone_wrong_angle',
    'get_into_position',
    'feet_not_in_frame',
  ];
}

/// Onboarding and the permission wizard.
abstract final class OnboardingStrings {
  static const String welcomeTitle = 'Reveille';
  static const String welcomeBody =
      'An alarm that stops when you have done the reps. '
      'It needs a few permissions to do that properly.';
  static const String begin = 'Get started';

  static String stepLabel(int step, int total) => 'Step $step of $total';

  static const String next = 'Continue';
  static const String skip = 'Skip for now';
  static const String whyRequired = 'Why this is required';
  static const String openSettings = 'Open settings';
  static const String granted = 'Granted';
  static const String done = 'Done';

  // Camera
  static const String cameraTitle = 'Camera';
  static const String cameraBody =
      'Reveille watches you squat so it knows when to stop ringing.';
  static const String cameraPrivacy =
      'Nothing is recorded. Nothing leaves your phone. '
      'The app has no internet permission at all.';
  static const String cameraAllow = 'Allow camera';

  // Notifications
  static const String notificationsTitle = 'Notifications';
  static const String notificationsBody =
      'The alarm rings through a notification, the same way the built-in '
      'clock does.';
  static const String notificationsAllow = 'Allow notifications';

  // Exact alarm
  static const String exactAlarmTitle = 'Exact alarms';
  static const String exactAlarmBody =
      'So the alarm fires at 06:30, not somewhere near it. Android batches '
      'inexact alarms to save battery.';
  static const String exactAlarmAllow = 'Allow exact alarms';

  // Full-screen intent
  static const String fsiTitle = 'Full screen alarm';
  static const String fsiBody =
      'Lets the alarm take over the screen while your phone is locked, the way '
      'the built-in clock does.';
  static const String fsiAllow = 'Allow full screen';

  // Battery
  static const String batteryTitle = 'Battery';
  static const String batteryBody =
      'Android puts sleeping apps into a doze that can delay an alarm by '
      'hours. Exempting Reveille stops that.';
  static const String batteryAllow = 'Allow background running';

  // OEM autostart
  static const String oemTitle = 'Autostart';
  static const String oemGeneric =
      'Some manufacturers stop apps from restarting after a reboot. If your '
      'phone has an autostart or app-launch setting, allow Reveille there.';

  /// Per-manufacturer copy. Each names the actual setting the user is looking
  /// for, because "enable autostart" is useless advice when the menu calls it
  /// something else.
  static const Map<String, String> oemInstructions = <String, String>{
    'xiaomi':
        'On Xiaomi, open Settings → Apps → Manage apps → Reveille and turn on '
        '"Autostart". Then set Battery saver to "No restrictions".',
    'samsung':
        'On Samsung, open Settings → Battery → Background usage limits and make '
        'sure Reveille is not in "Sleeping apps" or "Deep sleeping apps".',
    'huawei':
        'On Huawei, open Settings → Battery → App launch, find Reveille, and '
        'switch it to "Manage manually" with all three toggles on.',
    'oppo':
        'On Oppo, open Settings → Battery → App battery management, find '
        'Reveille, and allow "Allow background running" and "Allow auto '
        'launch".',
    'vivo':
        'On Vivo, open Settings → Battery → Background power consumption '
        'management and allow Reveille to run in the background.',
    'oneplus':
        'On OnePlus, open Settings → Battery → Battery optimisation, set '
        'Reveille to "Don’t optimise", and turn off "Advanced '
        'optimisation" in Battery settings.',
    'realme':
        'On Realme, open Settings → Battery → App battery management, find '
        'Reveille, and enable "Allow auto launch".',
  };

  static String oemCopy(String profile) =>
      oemInstructions[profile] ?? oemGeneric;

  /// Per-step copy for the wizard, so a screen is a lookup rather than a
  /// switch statement duplicated across six widgets.
  static const Map<String, ({String title, String body, String action})>
  permissionCopy = <String, ({String title, String body, String action})>{
    'camera': (title: cameraTitle, body: cameraBody, action: cameraAllow),
    'notifications': (
      title: notificationsTitle,
      body: notificationsBody,
      action: notificationsAllow,
    ),
    'exactAlarm': (
      title: exactAlarmTitle,
      body: exactAlarmBody,
      action: exactAlarmAllow,
    ),
    'fullScreenIntent': (title: fsiTitle, body: fsiBody, action: fsiAllow),
    'batteryExemption': (
      title: batteryTitle,
      body: batteryBody,
      action: batteryAllow,
    ),
    'oemAutostart': (title: oemTitle, body: oemGeneric, action: openSettings),
  };

  /// Shown on the steps that are not strictly required, so a user who declines
  /// knows exactly what they are trading away rather than guessing.
  static const String consequenceNotifications =
      'Without this the alarm cannot reach you at all.';
  static const String consequenceExactAlarm =
      'Without this the alarm may fire late.';
  static const String consequenceFsi =
      'Without this the alarm rings, but does not take over the screen.';
  static const String consequenceBattery =
      'Without this the alarm may be delayed by hours.';
  static const String consequenceOem =
      'Without this the alarm may not survive a reboot.';
  static const String consequenceCamera =
      'Reveille cannot count reps without it, so the alarm could not be '
      'stopped. This one is required.';

  static const String allDoneTitle = 'Ready';

  // Test alarm
  static const String testAlarmTitle = 'Prove it works';
  static const String testAlarmBody =
      'Reveille will ring in 60 seconds. Complete three squats to stop it. '
      'Do not skip this — it is how you find out now rather than at 6am.';
  static const String testAlarmStart = 'Set the test alarm';
  static const String testAlarmWaiting = 'Ringing in';
  static const String testAlarmPassed = 'That is it. You are set up.';
}

/// Settings.
abstract final class SettingsStrings {
  static const String title = 'Settings';

  static const String defaultsSection = 'Defaults for new alarms';
  static const String defaultExercise = 'Exercise';
  static const String defaultRepTarget = 'Reps';
  static const String defaultSound = 'Sound';
  static const String defaultVibrate = 'Vibrate';

  static const String missionSection = 'Mission';
  static const String abortHoldDuration = 'Abort hold';
  static const String abortHoldExplanation =
      'How long to hold the abort control before the alarm stops.';
  static const String calibrationSection = 'Personal calibration';
  static const String calibrationBody =
      'Do three reps and Reveille learns your range of movement. More accurate '
      'than the built-in defaults.';
  static const String calibrationStart = 'Calibrate';
  static const String calibrationClear = 'Reset to defaults';

  static const String privacySection = 'Privacy';
  static const String privacyStatement =
      'Reveille has no internet permission, so nothing it sees can leave your '
      'phone even in principle. Camera frames are analysed as they arrive and '
      'are never written to storage. There are no accounts, no analytics and '
      'no crash reporting. Your alarms and session history live in an '
      'encrypted database on this device and are deleted when you uninstall.';
  static const String privacyPolicy = 'Privacy policy';

  static const String aboutSection = 'About';
  static const String version = 'Version';
  static String versionLine(String v) => 'Version $v';
  static const String licences = 'Open source licences';
}

/// The privacy policy, rendered in-app under Settings.
///
/// Copy lives here rather than in an asset for two reasons. It is user-facing
/// text, which `CLAUDE.md` requires be centralised; and it must be readable
/// with **no network permission and no hosting**, which rules out the usual
/// "link to our website" approach that every other app in this category uses.
///
/// `docs/PRIVACY_POLICY.md` carries the same text for the Play Console's
/// policy-URL field, and `test/docs/privacy_policy_test.dart` asserts the two
/// do not drift. A policy that says one thing in the store and another in the
/// app is worse than either.
abstract final class PrivacyStrings {
  static const String title = 'Privacy policy';

  /// Screen-reader label for the back control. Not visible text, but a
  /// screen-reader user hears it, so it belongs here with the rest of the copy.
  static const String back = 'Back';

  static const String updated = 'Last updated 2 August 2026';

  static const String summary =
      'Reveille collects nothing, sends nothing, and has no way to do either. '
      'This page explains what that means in practice.';

  static const String noNetworkHeading = 'It cannot reach the internet';
  static const String noNetworkBody =
      'Reveille does not request the internet permission on Android. This is '
      'not a promise about how we behave — it is a restriction the operating '
      'system enforces on the app. Without that permission there is no network '
      'access to misuse, no server to send anything to, and no way for a '
      'future update to quietly start collecting data without you seeing the '
      'permission change.';

  static const String cameraHeading = 'The camera';
  static const String cameraBody =
      'The camera runs only while an alarm is ringing and you are doing reps, '
      'and the preview is on screen the whole time it is on. Frames are '
      'analysed as they arrive and immediately discarded. Nothing is written '
      'to storage — not to a file, not to the photo library, not to a cache, '
      'not to a temporary file. The only thing taken from a frame is the '
      'position of your joints, as numbers, held in memory long enough to '
      'count a rep.';

  static const String storageHeading = 'What is stored on your phone';
  static const String storageBody =
      'Your alarms, your settings, and a history of completed sessions — the '
      'exercise, the rep count, how long it took, and whether you finished. '
      'These live in an encrypted database on this device. They are used for '
      'the stats screen and nothing else.';

  static const String noAccountsHeading = 'No accounts, no third parties';
  static const String noAccountsBody =
      'There is no sign-up and no login, because there is nothing to sign in '
      'to. No analytics, no crash reporting, no advertising, and no software '
      'from any other company that reports back to it.';

  static const String deletionHeading = 'Deleting your data';
  static const String deletionBody =
      'Uninstall the app. Everything goes with it. There is no copy anywhere '
      'else, so there is nothing to request and nobody to ask.';

  static const String contactHeading = 'Changes and contact';
  static const String contactBody =
      'If a future version ever collects anything, this page will say so '
      'before that version ships, and the app would have to request the '
      'internet permission — which you would be asked to approve.';

  /// Every section in order, so the screen and the exported document cannot
  /// disagree about what the policy contains.
  static const List<(String, String)> sections = <(String, String)>[
    (noNetworkHeading, noNetworkBody),
    (cameraHeading, cameraBody),
    (storageHeading, storageBody),
    (noAccountsHeading, noAccountsBody),
    (deletionHeading, deletionBody),
    (contactHeading, contactBody),
  ];
}

/// Stats and streaks.
abstract final class StatsStrings {
  static const String title = 'Stats';
  static const String currentStreak = 'Current streak';
  static const String completionRate = 'Completion rate';
  static const String sessionsSection = 'Recent sessions';
  static const String emptyState =
      'No sessions yet. They will show up here once an alarm has woken you.';

  static String days(int n) => n == 1 ? '1 day' : '$n days';
  static String percent(int n) => '$n%';
  static const String aborted = 'Aborted';
  static const String completed = 'Completed';

  /// A session row's secondary line: `12 reps · 1:14`.
  static String sessionSummary(String reps, String duration) =>
      '$reps · $duration';
}

/// Failure messages surfaced from the platform channels.
abstract final class ErrorStrings {
  static const String exactAlarmDenied =
      'Reveille cannot set exact alarms yet. Allow it in settings, or the '
      'alarm may fire late.';
  static const String fsiDenied =
      'Reveille cannot take over the screen. The alarm will still ring, but as '
      'a notification.';
  static const String cameraDenied =
      'Without the camera Reveille cannot count reps. Allow it in settings.';

  /// Shown when the camera never comes up. The alarm has already been
  /// silenced by then — a mission that cannot run must not leave the user with
  /// an alarm they have no way to stop — so the copy says so rather than
  /// telling them to abort something that is no longer ringing.
  static const String missionStartFailed =
      'The camera did not start, so the alarm has been switched off. Check '
      'camera permission in Settings before your next alarm.';
  static const String unknown = 'Something went wrong.';
}

/// The iOS version gate.
abstract final class IosGateStrings {
  static const String title = 'Reveille needs iOS 26';
  static const String body =
      'iOS 26 is the first version that lets an app other than Clock ring like '
      'a real alarm. On anything older Reveille would be a notification you '
      'could swipe away, which is exactly the problem it exists to fix. So it '
      'does not pretend.';
}
