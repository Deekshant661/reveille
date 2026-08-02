import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../domain/ports/settings_repository.dart';
import '../../../router.dart';
import 'settings_screen.dart';

/// Loads settings and renders [SettingsScreen].
///
/// Split from the screen for the same reason `RingRoute` is: the screen stays a
/// pure function of its inputs and can be widget-tested without a database,
/// while this file holds the two things that need a running app — the
/// repository and the navigator.
class SettingsRoute extends ConsumerWidget {
  const SettingsRoute({super.key, this.version = ''});

  final String version;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);

    // A settings screen that renders nothing while it loads would flash on
    // every open. Defaults are the right thing to show: they are what an
    // uninitialised install actually has.
    final current = settings.value ?? const AppSettings();

    return SettingsScreen(
      settings: current,
      version: version,
      onChanged: (updated) =>
          ref.read(settingsRepositoryProvider).save(updated),
      onOpenPrivacyPolicy: () => context.push(Routes.privacyPolicy),
    );
  }
}
