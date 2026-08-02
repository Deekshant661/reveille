/// P4-1's verification: **every required field has an answer, not a
/// placeholder.**
///
/// A compliance document is exactly the kind of file that rots — written once,
/// read by a human under deadline pressure, and copied into a web form months
/// later. These checks are cheap, and they turn "we filled it in" into
/// something the build can state.
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The rows of the per-category Data Safety table, and nothing else.
List<String> _categoryTableRows(String listing) {
  final lines = listing.split('\n');
  final start = lines.indexWhere((l) => l.startsWith('| Category |'));
  if (start < 0) return const <String>[];

  final rows = <String>[];
  // Skip the header and its separator.
  for (var i = start + 2; i < lines.length; i++) {
    if (!lines[i].trimLeft().startsWith('|')) break;
    rows.add(lines[i]);
  }
  return rows;
}

void main() {
  final listing = File('docs/STORE_LISTING.md').readAsStringSync();

  group('the document is answered', () {
    test('every Data Safety category has a row', () {
      // Google's fourteen top-level categories. A missing row is a field that
      // gets improvised at submission time.
      for (final category in <String>[
        'Location',
        'Personal info',
        'Financial info',
        'Health and fitness',
        'Photos and videos',
        'Audio files',
        'Files and docs',
        'Calendar',
        'Contacts',
        'App activity',
        'Web browsing',
        'App info and performance',
        'Device or other IDs',
        'Messages',
      ]) {
        expect(
          listing,
          contains('| $category |'),
          reason: 'Data Safety category "$category" has no row',
        );
      }
    });

    test('each required Play declaration is present', () {
      for (final section in <String>[
        'Play Console — Data Safety',
        'Play Console — Full-screen intent declaration',
        'Play Console — Camera permission justification',
      ]) {
        expect(listing, contains(section), reason: section);
      }
    });

    test('no unanswered field is left in the document', () {
      // The literal failure mode P4-1 names.
      for (final marker in <String>[
        'TODO',
        'TBD',
        'FIXME',
        'XXX',
        '<fill',
        'Lorem ipsum',
        '???',
      ]) {
        expect(
          listing.toLowerCase(),
          isNot(contains(marker.toLowerCase())),
          reason: 'the listing still contains "$marker"',
        );
      }
    });

    test('no table cell is left empty', () {
      // An empty cell reads as "not applicable" to a hurried author and as
      // "not answered" to a reviewer. The pre-submission checklist is exempt:
      // its boxes are meant to be unticked here and ticked at submission.
      final lines = listing.split('\n');
      var inChecklist = false;

      for (var i = 0; i < lines.length; i++) {
        final line = lines[i];
        if (line.startsWith('## ')) {
          inChecklist = line.toLowerCase().contains('checklist');
        }
        if (inChecklist || !line.trimLeft().startsWith('|')) continue;
        if (RegExp(r'^[\s|:-]+$').hasMatch(line)) continue;

        final cells = line.split('|')
          ..removeAt(0)
          ..removeLast();
        for (final cell in cells) {
          expect(
            cell.trim(),
            isNotEmpty,
            reason: 'empty cell on line ${i + 1}: $line',
          );
        }
      }
    });
  });

  group('the answers match what the app actually does', () {
    test('every data category is answered "not collected"', () {
      // If this ever has to change, the app changed — and that is the moment
      // to notice, not at submission.
      //
      // Scoped to the category table rather than grepping the whole file:
      // prose elsewhere legitimately contains the word "collected", and a
      // check that trips on its own explanatory text is a check people delete.
      final rows = _categoryTableRows(listing);

      expect(rows, hasLength(14));
      for (final row in rows) {
        expect(
          row.toLowerCase(),
          contains('not collected'),
          reason: 'a category is declared as collected: $row',
        );
      }
    });

    test('the network claim matches the manifest', () {
      // The listing tells users the permission is absent. It has to be, and it
      // has to be absent by explicit removal rather than by omission — a
      // library can merge a permission back in.
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(manifest, contains('android.permission.INTERNET'));
      expect(manifest, contains('tools:node="remove"'));
    });

    test('the permissions the declarations justify are the ones declared', () {
      final manifest = File(
        'android/app/src/main/AndroidManifest.xml',
      ).readAsStringSync();

      expect(manifest, contains('android.permission.CAMERA'));
      expect(manifest, contains('USE_FULL_SCREEN_INTENT'));
    });

    test('the short description fits the 80-character store limit', () {
      // Play truncates silently rather than rejecting, which is worse.
      final match = RegExp(
        r'\*\*Short description\*\*[^\n]*\n\n> (.+)',
      ).firstMatch(listing);

      expect(match, isNotNull, reason: 'no short description found');
      expect(match!.group(1)!.trim().length, lessThanOrEqualTo(80));
    });

    test('the stated character count is the real one', () {
      // A stale count is how a description ends up two characters over.
      final desc = RegExp(
        r'\*\*Short description\*\*[^\n]*\n\n> (.+)',
      ).firstMatch(listing)!.group(1)!.trim();
      final claimed = RegExp(r'\*\((\d+) characters\.\)\*').firstMatch(listing);

      expect(claimed, isNotNull);
      expect(int.parse(claimed!.group(1)!), desc.length);
    });
  });

  group('scope', () {
    test('it is scoped to Play, with Apple explicitly stubbed', () {
      // v1 is Android-only. A listing that silently omitted Apple would read
      // as an oversight rather than a decision.
      expect(listing, contains('Google Play only'));
      expect(listing, contains('Apple — stub'));
    });

    test('the Apple stub says what is still owed', () {
      expect(listing, contains('Privacy Nutrition Label'));
      expect(listing, contains('NSCameraUsageDescription'));
    });
  });
}
