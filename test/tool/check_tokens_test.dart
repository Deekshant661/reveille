import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// P0-9 requires proving the token lint genuinely catches a deliberately
/// inserted `Colors.red` rather than merely exiting 0. Doing that by hand once
/// proves it once; doing it here proves it on every run, which is what stops
/// the lint from silently rotting into a no-op.
void main() {
  Future<ProcessResult> runChecker(String path) => Process.run('dart', <String>[
    'run',
    'tool/check_tokens.dart',
    path,
  ], workingDirectory: Directory.current.path);

  group('check_tokens.dart', () {
    test('passes on a compliant tree', () async {
      final result = await runChecker('test/fixtures/token_lint/clean');

      expect(
        result.exitCode,
        0,
        reason: 'compliant fixture should pass:\n${result.stderr}',
      );
      expect(result.stdout, contains('Token check passed'));
    });

    test('fails on a tree with hardcoded design values', () async {
      final result = await runChecker('test/fixtures/token_lint/dirty');

      expect(result.exitCode, 1);
    });

    test('catches each violation type by name', () async {
      final result = await runChecker('test/fixtures/token_lint/dirty');
      final out = '${result.stdout}${result.stderr}';

      expect(out, contains('Material Colors.*'));
      expect(out, contains('raw Color(0x...)'));
      expect(out, contains('bare TextStyle('));
      expect(out, contains('raw Duration(...)'));
      expect(out, contains('numeric literal in EdgeInsets'));
      expect(out, contains('numeric literal in SizedBox'));
    });

    test('does not flag design words in comments or string literals', () async {
      final result = await runChecker('test/fixtures/token_lint/dirty');
      final out = '${result.stdout}${result.stderr}';

      // The offender fixture has `Colors.red` in a comment on line 3 and in a
      // string on line 9. Neither should be reported.
      expect(out, isNot(contains('offender.dart:3')));
      expect(out, isNot(contains('offender.dart:9')));
    });

    test('exempts theme directories, where literals belong', () async {
      final result = await runChecker('test/fixtures/token_lint/dirty');
      final out = '${result.stdout}${result.stderr}';

      expect(
        out,
        isNot(contains('tokens.dart')),
        reason: 'the token definitions themselves must not be flagged',
      );
    });

    test('the real lib/ui tree is clean', () async {
      final result = await runChecker('lib/ui');

      expect(
        result.exitCode,
        0,
        reason: 'lib/ui has hardcoded design values:\n${result.stderr}',
      );
    });
  });
}
