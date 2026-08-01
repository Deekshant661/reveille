// Fails if a user-facing string literal appears in a screen or widget instead
// of coming from lib/l10n/strings.dart. See task P0-11.
//
// Why bother: copy that lives in a widget cannot be reviewed as a set, cannot
// be given a consistent voice, and cannot be translated without a hunt. The
// product spec is specific about tone — plain, direct, awake — and that is only
// checkable when all the copy sits in one file.
//
// This is heuristic by necessity. It looks for string literals that read like
// prose a human would see, and ignores the many literals that are not copy:
// asset paths, channel names, map keys, semantic role identifiers, and so on.

import 'dart:io';

const List<String> _scanDirs = <String>['lib/ui/screens', 'lib/ui/widgets'];

/// Literals that are plainly not user-facing copy.
bool _isNotCopy(String literal) {
  final s = literal.trim();

  if (s.isEmpty) return true;
  // Single words in snake_case or lowerCamelCase are keys and identifiers.
  if (RegExp(r'^[a-z][a-z0-9_]*$').hasMatch(s)) return true;
  // Paths, packages, channel names, mime types.
  if (s.contains('/') || s.contains('assets') || s.startsWith('dev.reveille')) {
    return true;
  }
  // Format placeholders and punctuation-only separators.
  if (RegExp(r'^[\s\p{P}\p{S}]+$', unicode: true).hasMatch(s)) return true;
  // Anything without a letter cannot be prose.
  if (!RegExp('[A-Za-z]').hasMatch(s)) return true;

  return false;
}

/// Copy is prose: it has a space, or it is a capitalised word.
bool _looksLikeCopy(String literal) {
  final s = literal.trim();
  if (_isNotCopy(s)) return false;
  return s.contains(' ') || RegExp(r'^[A-Z][a-z]').hasMatch(s);
}

void main(List<String> args) {
  final dirs = args.isNotEmpty ? args : _scanDirs;
  final offenders = <String>[];
  var scanned = 0;

  for (final dirPath in dirs) {
    final dir = Directory(dirPath);
    if (!dir.existsSync()) continue;

    final files = dir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'));

    for (final file in files) {
      scanned++;
      final lines = file.readAsLinesSync();

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        final trimmed = line.trimLeft();

        // Skip comments, imports and ignore-marked lines.
        if (trimmed.startsWith('//') || trimmed.startsWith('///')) continue;
        if (trimmed.startsWith('import ') || trimmed.startsWith('export ')) {
          continue;
        }
        if (line.contains('copy-ignore:')) continue;

        for (final match in _stringLiterals.allMatches(line)) {
          final literal = match.group(1) ?? match.group(2) ?? '';
          if (_looksLikeCopy(literal)) {
            offenders.add('${file.path}:${i + 1}  "$literal"');
          }
        }
      }
    }
  }

  if (offenders.isEmpty) {
    stdout.writeln('String check passed ($scanned files scanned).');
    exit(0);
  }

  stderr.writeln(
    'FAIL: user-facing copy found outside lib/l10n/strings.dart.\n',
  );
  for (final o in offenders) {
    stderr.writeln('  $o');
  }
  stderr.writeln(
    '\n${offenders.length} literal(s). Move the copy into '
    'lib/l10n/strings.dart and reference it from there.\n'
    'If a literal genuinely is not user-facing, append  // copy-ignore:  with '
    'a reason.\n',
  );
  exit(1);
}

/// Matches single- and double-quoted string literals.
final RegExp _stringLiterals = RegExp(
  '''r?'([^'\\\\]*(?:\\\\.[^'\\\\]*)*)'|r?"([^"\\\\]*(?:\\\\.[^"\\\\]*)*)"''',
);
