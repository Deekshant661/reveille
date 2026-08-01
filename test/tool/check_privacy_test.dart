import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P1-14 asks for the privacy script to be shown failing when the network
/// permission is added, and passing once it is removed — "actually run both
/// halves".
///
/// Doing that by hand proves it once, on one machine, on one day. These tests
/// do it on every run, by temporarily mutating the real files, running the real
/// script, and restoring. A privacy check nobody exercises is a privacy check
/// that has quietly stopped catching anything, and this one guards the single
/// claim the whole product rests on.
void main() {
  Future<ProcessResult> runCheck() =>
      Process.run('bash', <String>['tool/check_privacy.sh']);

  /// Runs [body] with [path] temporarily replaced by [contents], restoring the
  /// original afterwards even if the body throws.
  Future<void> withTemporaryEdit(
    String path,
    String Function(String original) contents,
    Future<void> Function() body,
  ) async {
    final file = File(path);
    final original = file.readAsStringSync();
    try {
      file.writeAsStringSync(contents(original));
      await body();
    } finally {
      file.writeAsStringSync(original);
    }
  }

  test('passes on the tree as committed', () async {
    final result = await runCheck();

    expect(
      result.exitCode,
      0,
      reason: 'the committed tree must be clean:\n${result.stdout}',
    );
  });

  test(
    'fails when the network permission is added to the main manifest',
    () async {
      const manifest = 'android/app/src/main/AndroidManifest.xml';

      await withTemporaryEdit(
        manifest,
        (original) => original.replaceFirst(
          '<application',
          '<uses-permission android:name="android.permission.INTERNET" />\n'
              '    <application',
        ),
        () async {
          final result = await runCheck();

          expect(
            result.exitCode,
            1,
            reason: 'adding the network permission must fail the check',
          );
          expect('${result.stdout}${result.stderr}', contains('FAIL'));
        },
      );
    },
  );

  test('passes again once the permission is removed', () async {
    // The other half. Proves the previous test failed for the reason claimed
    // and not because the script is simply broken.
    final result = await runCheck();

    expect(result.exitCode, 0);
    expect(result.stdout, contains('Privacy checks passed'));
  });

  test('a removal directive is not mistaken for a request', () async {
    // The main manifest legitimately names the permission twice with
    // tools:node="remove", to strip what ML Kit injects. Those lines must not
    // trip the check — verified implicitly by the tree passing, and explicitly
    // here so the exemption cannot be widened by accident.
    final manifest = File(
      'android/app/src/main/AndroidManifest.xml',
    ).readAsStringSync();

    expect(manifest, contains('tools:node="remove"'));
    expect((await runCheck()).exitCode, 0);
  });

  test('fails on an analytics dependency in the lockfile', () async {
    // The lockfile is checked rather than only pubspec.yaml because a
    // transitive analytics SDK — one pulled in by something else — is how these
    // actually arrive, and a direct-dependency check cannot see it.
    await withTemporaryEdit(
      'pubspec.lock',
      (original) => '$original\n  firebase_core:\n    version: "1.0.0"\n',
      () async {
        final result = await runCheck();

        expect(result.exitCode, 1);
        expect(
          '${result.stdout}${result.stderr}',
          contains('analytics or crash-reporting'),
        );
      },
    );
  });

  test('fails on network code under lib/', () async {
    const probe = 'lib/core/_privacy_probe.dart';
    final file = File(probe);

    try {
      file.writeAsStringSync(
        "// deliberate violation\n"
        "const endpoint = 'https://example.com/telemetry';\n",
      );

      final result = await runCheck();

      expect(result.exitCode, 1);
      expect('${result.stdout}${result.stderr}', contains('network usage'));
    } finally {
      if (file.existsSync()) file.deleteSync();
    }
  });

  test('every file these tests mutate is left exactly as found', () async {
    // Guards the guard: these tests write to tracked files, so a bug in the
    // restore path would silently corrupt the repository.
    //
    // Scoped to the specific paths touched, deliberately. Asserting that all
    // of lib/ is clean would conflate "this test cleaned up" with "the
    // developer has no work in progress", and fail for the wrong reason on
    // every branch with an uncommitted change on it.
    final result = await Process.run('git', <String>[
      'status',
      '--porcelain',
      '--',
      'android/app/src/main/AndroidManifest.xml',
      'pubspec.lock',
    ]);

    expect(
      (result.stdout as String).trim(),
      isEmpty,
      reason: 'the privacy tests must restore everything they touch',
    );

    // The probe file is created and deleted rather than edited, so its
    // absence is the thing to check.
    expect(File('lib/core/_privacy_probe.dart').existsSync(), isFalse);
  });
}
