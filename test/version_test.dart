import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shenavar/ui/changes.dart';
import 'package:shenavar/version.dart';

void main() {
  test('the version in the code is pubspec.yaml\'s', () {
    final line = File('pubspec.yaml').readAsLinesSync().firstWhere((l) => l.startsWith('version:'));
    expect(line.substring('version:'.length).trim(), '$appVersion+$appBuild');
  });

  test('the changelog reads into versions, sections and lines', () {
    final versions = parseChanges(File('CHANGELOG.md').readAsStringSync());
    expect(versions, isNotEmpty);
    // Before a release the newest heading is «نسخه بعد»; once released, this version's own.
    if (versions.first.title != 'این نسخه') {
      expect(changesFor(versions, appVersion), same(versions.first));
    }
    // A version may have only fixes, so its first group isn't always «تازه‌ها».
    expect(['تازه‌ها', 'بهبودها', 'رفع اشکال', 'اصلاح‌ها'], contains(versions.first.sections.first.title));
    expect(versions.first.sections.first.lines, isNotEmpty);
    // A released heading is found by its version, Latin or Persian digits.
    final released = parseChanges(
      '## نسخه بعد\n\n### تازه‌ها\n- یک\n\n## 0.1.0 — 1405/09/20\n\n### تازه‌ها\n- دو\n  ادامه\n',
    );
    expect(released, hasLength(2));
    expect(changesFor(released, '0.1.0')?.sections.single.lines.single, 'دو ادامه');
    expect(changesFor(released, '0.2.0'), isNull);
  });
}
