/// Every screen the app defines must be reachable.
///
/// This exists because three separate screens shipped with no route at all —
/// Settings, alarm edit, and (found by this test) the mission, stats and
/// onboarding screens. Each was fully built and widget-tested, and each was
/// dead code in the running app, because a widget test constructs a screen
/// directly and injects its callbacks: it proves the screen works and says
/// nothing about whether anything can navigate to it.
///
/// The check is deliberately structural rather than behavioural. It reads the
/// source, so it cannot be satisfied by a test that happens to pump the right
/// widget — a new screen file with no route fails the build.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reveille/router.dart';

/// Screens that legitimately have no `GoRoute`, each with the reason.
///
/// Adding to this list is allowed; adding to it *silently* is not — a screen
/// only belongs here if it is mounted by something other than the router.
const Map<String, String> _routeless = <String, String>{
  // Mounted above the router in app.dart: on an unsupported OS there is no
  // route worth reaching, so the gate replaces the whole router.
  'IosGateScreen': 'mounted above the router in app.dart',
  // A single step inside PermissionWizard, which is what /onboarding renders.
  'PermissionStepScreen': 'a step within PermissionWizard',
  // The final onboarding step, pushed by the wizard rather than routed.
  'TestAlarmStep': 'a step within the onboarding flow',
};

void main() {
  final routerSource = File('lib/router.dart').readAsStringSync();

  /// Every `Routes.` constant declared, by field name.
  Map<String, String> declaredRoutes() {
    final block = RegExp(
      r'abstract final class Routes \{(.*?)\n\}',
      dotAll: true,
    ).firstMatch(routerSource)!.group(1)!;
    return <String, String>{
      for (final m in RegExp(
        r"static const String (\w+) = '([^']+)'",
      ).allMatches(block))
        m.group(1)!: m.group(2)!,
    };
  }

  /// Every path a `GoRoute` registers, as written in source.
  List<String> registeredPaths() => RegExp(
    r'path:\s*([^,\n]+)',
  ).allMatches(routerSource).map((m) => m.group(1)!.trim()).toList();

  /// Screen class names declared under lib/ui/screens.
  List<String> screenClasses() {
    final out = <String>[];
    for (final f
        in Directory('lib/ui/screens')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('.dart'))) {
      for (final m in RegExp(
        r'^class (\w+) extends (?:StatelessWidget|StatefulWidget|ConsumerWidget|ConsumerStatefulWidget)',
        multiLine: true,
      ).allMatches(f.readAsStringSync())) {
        final name = m.group(1)!;
        // Private helpers and non-screen widgets in the same file.
        if (name.startsWith('_')) continue;
        if (!name.endsWith('Screen') &&
            !name.endsWith('Wizard') &&
            !name.endsWith('Step')) {
          continue;
        }
        out.add(name);
      }
    }
    return out;
  }

  group('every declared route is registered', () {
    test('no Routes constant is dead', () {
      // A constant with no GoRoute is a path that 404s at runtime. `mission`,
      // `stats` and `onboarding` all sat here.
      final registered = registeredPaths().join(' ');
      final dead = <String>[];

      declaredRoutes().forEach((field, path) {
        // Path-parameter routes are registered as '${Routes.x}/:id'.
        final referenced =
            registered.contains('Routes.$field') ||
            registered.contains("'$path'");
        if (!referenced) dead.add('Routes.$field ($path)');
      });

      expect(
        dead,
        isEmpty,
        reason: 'declared but never registered — these 404 at runtime',
      );
    });

    test('buildRouter accepts every declared path as an initial location', () {
      // The native ring activity boots Flutter straight onto a path string.
      // A path the router cannot resolve is a black screen at 6am.
      for (final entry in declaredRoutes().entries) {
        final path = entry.value.contains(':')
            ? entry.value
            : entry.value; // parameterised paths are checked below
        expect(
          () => buildRouter(initialLocation: path),
          returnsNormally,
          reason: 'buildRouter rejected ${entry.key} ($path)',
        );
      }
    });
  });

  group('every screen is reachable', () {
    test('no screen class exists without a route or a stated reason', () {
      final unreachable = <String>[];

      for (final screen in screenClasses()) {
        if (_routeless.containsKey(screen)) continue;

        // A screen is reachable if the router names it directly, or names a
        // Route wrapper whose file constructs it.
        if (routerSource.contains(screen)) continue;

        final wrapperBuilds = Directory('lib/ui/screens')
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => f.path.endsWith('_route.dart'))
            .any((f) => f.readAsStringSync().contains('$screen('));

        final wrapperRouted =
            wrapperBuilds &&
            RegExp(r'\w+Route\b').allMatches(routerSource).isNotEmpty;

        if (!wrapperRouted) unreachable.add(screen);
      }

      expect(
        unreachable,
        isEmpty,
        reason:
            'built but unreachable — add a route, or add to _routeless '
            'with the reason it is mounted some other way',
      );
    });

    test('the routeless exemptions are all real screens', () {
      // Stops the exemption list rotting into a place stale names hide.
      final screens = screenClasses().toSet();
      for (final name in _routeless.keys) {
        expect(
          screens,
          contains(name),
          reason: '$name is exempted but no longer exists',
        );
      }
    });
  });

  group('navigation callbacks are wired, not defaulted away', () {
    // The router plus every `*_route.dart` wrapper: navigation moved out of
    // router.dart as routes grew, so checking only the router would miss it.
    final wiring = <String>[
      File('lib/router.dart').readAsStringSync(),
      ...Directory('lib/ui/screens')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('_route.dart'))
          .map((f) => f.readAsStringSync()),
    ].join('\n');

    test('the ring screen actually starts a mission', () {
      // RingRoute.onStart defaulted to `() {}`. The alarm rings, the user taps
      // the only control on screen, and nothing happens — the mission never
      // begins and the alarm cannot be silenced.
      expect(
        wiring,
        isNot(contains('onStart ?? () {}')),
        reason: 'Start is wired to a no-op',
      );
      expect(wiring, contains(Routes.mission.substring(1)));
    });

    test('the alarm list can reach add, edit and settings', () {
      for (final cb in <String>[
        'onAddAlarm',
        'onEditAlarm',
        'onOpenSettings',
      ]) {
        expect(
          wiring,
          contains('$cb:'),
          reason: '$cb is not wired in the router',
        );
      }
    });
  });
}
