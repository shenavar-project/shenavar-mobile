import 'package:flutter_test/flutter_test.dart';
import 'package:shenavar/data/update.dart';
import 'package:shenavar/ui/update.dart';

void main() {
  test('versions compare number by number', () {
    expect(newer('0.2.0', '0.1.0'), isTrue);
    expect(newer('0.10.0', '0.9.3'), isTrue);
    expect(newer('1.0', '0.9.9'), isTrue);
    expect(newer('0.1.0', '0.1.0'), isFalse);
    expect(newer('0.1.0', '0.1.1'), isFalse);
    expect(newer('0.2.0+5', '0.2.0'), isFalse);
    expect(newer('0.2.1-beta', '0.2.0'), isTrue);
  });

  test('android.json is read leniently', () {
    final u = AppUpdate.fromJson({
      'version': ' 0.2.0 ',
      'notes': '### تازه‌ها\n- یک',
      'url': 'https://github.com/o/r/releases/download/v0.2.0/Shenavar_0.2.0_android.apk',
      'sha256': 'ABCDEF',
      'size': 1024,
    });
    expect((u.version, u.sha256, u.size), ('0.2.0', 'abcdef', 1024));
    expect(AppUpdate.fromJson({}).version, '');
  });

  test('only an Android release build checks', () async {
    expect(Updater(release: false, android: true).enabled, isFalse);
    expect(Updater(release: true, android: false).enabled, isFalse);
    expect(Updater(release: true, android: true).enabled, isTrue);
    final off = Updater(release: false, android: true);
    await off.check(force: true);
    expect((off.found, off.stage), (null, UpdateStage.idle));
  });

  test('the notes read as groups', () {
    final g = noteGroups('### تازه‌ها\n- یک\n  ادامه\n- دو\n\n### رفع اشکال\n- سه');
    expect(g.map((e) => e.$1).toList(), ['تازه‌ها', 'رفع اشکال']);
    expect(g.first.$2, ['یک ادامه', 'دو']);
    expect(megabytes(13 * 1024 * 1024 ~/ 2), '۶٫۵');
  });
}
