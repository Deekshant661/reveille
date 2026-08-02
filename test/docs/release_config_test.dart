/// P4-3's release hardening, asserted against the build config.
///
/// Building a release APK takes two minutes and needs a JDK, so it is not part
/// of `flutter test`. What *is* checkable in a second is that the config which
/// produces that APK still says what it said when the artefact was measured.
/// Every check below corresponds to something that fails **only in release** —
/// the failure shape where the debug build stays green and the alarm dies on a
/// user's phone at 6am.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The non-comment, non-blank lines of a ProGuard rules file.
List<String> _directives(String rules) => rules
    .split('\n')
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty && !l.startsWith('#'))
    .toList();

void main() {
  final gradle = File('android/app/build.gradle.kts').readAsStringSync();
  final rules = File('android/app/proguard-rules.pro').readAsStringSync();
  final gitignore = File('.gitignore').readAsStringSync();

  group('R8 is on', () {
    test('minification and resource shrinking are enabled for release', () {
      expect(gradle, contains('isMinifyEnabled = true'));
      expect(gradle, contains('isShrinkResources = true'));
    });

    test('the rules file is wired in, not just present on disk', () {
      // A proguard-rules.pro that nothing references is the most convincing
      // kind of dead file: it reads as protection and provides none.
      expect(gradle, contains('proguard-rules.pro'));
      expect(gradle, contains('getDefaultProguardFile'));
    });

    test('obfuscation is not disabled', () {
      // -dontobfuscate would keep symbol names in the shipped binary and undo
      // part of what makes "no debug logging in release" true.
      //
      // Checked against directives only, not the whole file: the rules file
      // discusses this directive in a comment, and a check that trips on its
      // own documentation is a check people delete.
      expect(_directives(rules), isNot(contains('-dontobfuscate')));
    });
  });

  group('the keep rules cover what breaks silently', () {
    test('ML Kit, which resolves its models reflectively', () {
      // Without these, PoseDetection.getClient() throws
      // ClassNotFoundException the moment the camera starts — in release only.
      expect(rules, contains('com.google.mlkit'));
      expect(rules, contains('com.google.mlkit.vision.pose'));
    });

    test('sqlite3 and SQLCipher, which bind through FFI', () {
      expect(rules, contains('org.sqlite'));
      expect(rules, contains('net.zetetic'));
    });

    test('the alarm chain, which the manifest reaches by name', () {
      // R8 keeps manifest-referenced components on its own. These are kept
      // explicitly anyway: a stripped alarm receiver is a missed alarm with no
      // error anywhere, which is the single worst outcome this app has.
      expect(rules, contains('dev.reveille.alarm'));
      expect(rules, contains('dev.reveille.mission'));
    });

    test('CameraX, which resolves implementations from metadata', () {
      expect(rules, contains('androidx.camera'));
    });

    test('every rule says what it protects', () {
      // A keep rule with no stated reason is one nobody can safely delete, so
      // it never gets deleted and the file only grows. Enforced loosely: each
      // block of rules must be preceded by a comment somewhere above it.
      final lines = rules.split('\n');
      var sawCommentSinceLastBlank = false;

      for (final line in lines) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) {
          sawCommentSinceLastBlank = false;
          continue;
        }
        if (trimmed.startsWith('#')) {
          sawCommentSinceLastBlank = true;
          continue;
        }
        if (trimmed.startsWith('-keep') || trimmed.startsWith('-dontwarn')) {
          expect(
            sawCommentSinceLastBlank,
            isTrue,
            reason: 'undocumented rule: $trimmed',
          );
        }
      }
    });
  });

  group('no analytics keep rule exists', () {
    test('because no analytics dependency exists', () {
      // If a rule for one ever appears here, a dependency was added in
      // violation of the privacy rules. check_privacy.sh should catch it
      // first; this is the second net.
      for (final sdk in <String>[
        'com.google.firebase',
        'com.crashlytics',
        'io.sentry',
        'com.amplitude',
        'com.mixpanel',
        'com.google.android.gms.ads',
      ]) {
        expect(
          rules,
          isNot(contains(sdk)),
          reason: 'a keep rule for "$sdk" implies the dependency was added',
        );
      }
    });
  });

  group('signing', () {
    test('release signing reads key.properties', () {
      expect(gradle, contains('key.properties'));
      expect(gradle, contains('keyAlias'));
      expect(gradle, contains('storeFile'));
    });

    test('no signing material can be committed', () {
      for (final pattern in <String>['key.properties', '*.jks', '*.keystore']) {
        expect(
          gitignore,
          contains(pattern),
          reason: '"$pattern" is not gitignored',
        );
      }
    });

    test('no keystore or key.properties is in the tree right now', () {
      // The gitignore is only protection if it went in before the mistake.
      final offenders = Directory('.')
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .map((f) => f.path)
          .where(
            (p) =>
                !p.contains('/build/') &&
                !p.contains('/.dart_tool/') &&
                (p.endsWith('.jks') ||
                    p.endsWith('.keystore') ||
                    p.endsWith('key.properties')),
          );

      expect(offenders, isEmpty, reason: 'signing material found in the tree');
    });

    test('the debug fallback is deliberate and warns', () {
      // Falling back lets a fresh clone check the release size. It cannot ship
      // by accident, because Play rejects debug-signed uploads — but it must
      // say so rather than pass silently.
      expect(gradle, contains('logger.warn'));
      expect(gradle, contains('DEBUG keys'));
    });
  });

  group('the measured size is recorded', () {
    test('PERF_BASELINE.md carries a real artefact-size row', () {
      // P4-3's verify line asks for the release APK size to land here. The
      // other three baseline readings need a device; this one does not, so
      // there is no excuse for it being blank.
      final perf = File('docs/PERF_BASELINE.md').readAsStringSync();

      expect(perf, contains('arm64-v8a'));
      expect(
        RegExp(r'\d+\.\d+ MB').hasMatch(perf),
        isTrue,
        reason: 'no measured size in the baseline',
      );
    });
  });
}
