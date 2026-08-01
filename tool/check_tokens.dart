// Fails if any widget under lib/ui/ hardcodes a value that belongs in the
// design system. Run by tool/verify.sh; see task P0-9.
//
// The rule this enforces, from CLAUDE.md: "No hardcoded colors, sizes,
// durations, or text styles in widgets. Everything comes from the token files."
// The point is not tidiness. A raw `Colors.red` or a bare `16` is a value that
// Phase 5 tuning and the accessibility pass in P1-16 cannot reach, and it is
// how a design system rots one widget at a time.
//
// lib/ui/theme/ is exempt, because that is where the literals are supposed to
// live — it is the one place a hex value or a bare TextStyle is correct.

import 'dart:io';

/// Directories whose contents define the tokens and may therefore contain
/// literals. Everything else under lib/ui/ must read from them.
///
/// Matched as a path fragment rather than an absolute prefix so the checker
/// behaves identically when pointed at a test fixture tree.
const List<String> _exemptPathFragments = <String>['/theme/'];

/// Numbers that are never a spacing decision, so are not worth flagging.
/// 0 and 1 are structural (zero insets, single flex, hairline weights).
const Set<String> _benignNumbers = <String>{'0', '0.0', '1', '1.0'};

class Violation {
  Violation(this.file, this.line, this.rule, this.text);

  final String file;
  final int line;
  final String rule;
  final String text;

  @override
  String toString() => '$file:$line  [$rule]  ${text.trim()}';
}

void main(List<String> args) {
  // The directory is an argument so the checker can be pointed at a fixture
  // and tested. A lint nobody tests is a lint that quietly stops catching
  // things — P0-9 requires proving it catches a planted `Colors.red`, and
  // test/tool/check_tokens_test.dart does exactly that on every run.
  final rootPath = args.isNotEmpty ? args.first : 'lib/ui';
  final root = Directory(rootPath);
  if (!root.existsSync()) {
    stderr.writeln('$rootPath does not exist — nothing to check.');
    exit(0);
  }

  final violations = <Violation>[];

  final files =
      root
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))
          .where((f) => !_isExempt(f.path))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));

  for (final file in files) {
    final lines = file.readAsLinesSync();
    for (var i = 0; i < lines.length; i++) {
      final raw = lines[i];
      final code = _stripCommentsAndStrings(raw);
      if (code.trim().isEmpty) continue;
      if (_hasIgnoreComment(raw)) continue;

      for (final v in _scan(code)) {
        violations.add(Violation(file.path, i + 1, v, raw));
      }
    }
  }

  if (violations.isEmpty) {
    stdout.writeln(
      'Token check passed (${files.length} files under $rootPath).',
    );
    exit(0);
  }

  stderr.writeln('FAIL: hardcoded design values found under $rootPath.\n');
  for (final v in violations) {
    stderr.writeln('  $v');
  }
  stderr.writeln(
    '\n${violations.length} violation(s). '
    'Use the tokens in lib/ui/theme/ instead:\n'
    '  colours   ReveilleColors.of(context).sodium\n'
    '  text      ReveilleType.body / Theme.of(context).textTheme\n'
    '  spacing   Space.s4, Radii.lg, Sizes.minTarget\n'
    '  motion    Motion.standard, Motion.respecting(context, ...)\n',
  );
  exit(1);
}

bool _isExempt(String path) {
  final normalised = path.replaceAll(r'\', '/');
  return _exemptPathFragments.any(normalised.contains);
}

/// Escape hatch for the rare genuinely-justified literal. Deliberately verbose
/// so it shows up in review rather than being reached for casually.
bool _hasIgnoreComment(String line) =>
    line.contains('design-token-ignore:') ||
    line.contains('coverage:ignore-line');

/// Removes `//` comments and the contents of string literals, so that prose in
/// a doc comment or a user-facing string cannot trip the scanner. This is what
/// stops the checker from flagging its own error messages.
String _stripCommentsAndStrings(String line) {
  final buffer = StringBuffer();
  String? quote;

  for (var i = 0; i < line.length; i++) {
    final ch = line[i];

    if (quote != null) {
      if (ch == r'\') {
        i++; // skip the escaped character
        continue;
      }
      if (ch == quote) quote = null;
      continue;
    }

    if (ch == "'" || ch == '"') {
      quote = ch;
      continue;
    }

    if (ch == '/' && i + 1 < line.length && line[i + 1] == '/') break;

    buffer.write(ch);
  }

  return buffer.toString();
}

final RegExp _rawColor = RegExp(r'Color\(\s*0x');
final RegExp _materialColors = RegExp(r'\bColors\.');
final RegExp _bareTextStyle = RegExp(r'(?<![A-Za-z0-9_.])TextStyle\s*\(');
final RegExp _rawDuration = RegExp(
  r'Duration\s*\(\s*(milliseconds|seconds)\s*:',
);

/// `EdgeInsets.all(16)`, `EdgeInsets.symmetric(horizontal: 12)`, and friends.
final RegExp _edgeInsets = RegExp(r'EdgeInsets(?:\.\w+)?\s*\(([^)]*)\)');

/// `SizedBox(width: 24, height: 8)`.
final RegExp _sizedBox = RegExp(r'SizedBox\s*\(([^)]*)\)');

/// A bare numeric literal, not attached to an identifier.
final RegExp _numberLiteral = RegExp(r'(?<![\w.])\d+(?:\.\d+)?(?![\w.])');

List<String> _scan(String code) {
  final found = <String>[];

  if (_rawColor.hasMatch(code)) found.add('raw Color(0x...)');
  if (_materialColors.hasMatch(code)) found.add('Material Colors.*');
  if (_bareTextStyle.hasMatch(code)) found.add('bare TextStyle(');
  if (_rawDuration.hasMatch(code)) found.add('raw Duration(...)');

  for (final match in _edgeInsets.allMatches(code)) {
    if (_containsRawNumber(match.group(1)!)) {
      found.add('numeric literal in EdgeInsets — use Space.*');
    }
  }

  for (final match in _sizedBox.allMatches(code)) {
    if (_containsRawNumber(match.group(1)!)) {
      found.add('numeric literal in SizedBox — use Space.*');
    }
  }

  return found;
}

bool _containsRawNumber(String args) => _numberLiteral
    .allMatches(args)
    .any((m) => !_benignNumbers.contains(m.group(0)));
