import 'dart:convert';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shenavar/theme/app_icons.dart';
import 'package:shenavar/theme/skins.dart';

void main() {
  test('the preview\'s colors are the launcher icons\' (scripts/skin-icons.json)', () {
    final icons = (jsonDecode(File('scripts/skin-icons.json').readAsStringSync())['icons'] as List)
        .cast<Map<String, dynamic>>();
    Color c(String hex) => Color(int.parse('FF$hex', radix: 16));
    expect(skinIcons.keys.toList(), [for (final i in icons) i['id']]);
    for (final i in icons) {
      expect(skinIcons[i['id']], (c(i['top']), c(i['bottom']), c(i['glyph'])), reason: i['id']);
    }
  });

  test('the preview\'s hats are the launcher icons\' (scripts/skin-icons.json)', () {
    final icons = (jsonDecode(File('scripts/skin-icons.json').readAsStringSync())['icons'] as List)
        .cast<Map<String, dynamic>>();
    Color c(String hex) => Color(int.parse('FF$hex', radix: 16));
    List<double> nums(Object? l) => [for (final n in l as List) (n as num).toDouble()];
    final hats = {
      for (final i in icons)
        if (i['hat'] != null) i['id'] as String: i['hat'] as Map<String, dynamic>,
    };
    expect(skinHats.keys.toSet(), hats.keys.toSet());
    expect(hats.keys, contains('xmas'));
    for (final MapEntry(key: id, value: h) in hats.entries) {
      final mine = skinHats[id]!;
      expect(mine.body, [for (final seg in h['body'] as List) nums(seg)], reason: id);
      final b = nums(h['brim']), pp = nums(h['pompom']);
      expect(mine.brim, (b[0], b[1], b[2], b[3], b[4]), reason: id);
      expect(mine.pompom, (pp[0], pp[1], pp[2]), reason: id);
      expect(mine.red, c(h['red']), reason: id);
      expect(mine.fur, c(h['fur']), reason: id);
      expect(mine.edge, (h['edge'] as num).toDouble(), reason: id);
    }
  });

  test('every icon is a choice: the skin\'s, the main one, each skin\'s', () {
    expect(iconChoices, ['skin', 'default', ...skinIcons.keys]);
  });

  test('every skin but the default has an icon, and the manifest an entry for it', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    for (final s in skins) {
      if (s.id == 'default') continue;
      expect(skinIcons, contains(s.id));
      expect(manifest, contains('android:name=".Icon_${s.id}"'));
      expect(Directory('ios/Runner/Assets.xcassets/AppIcon-${s.id}.appiconset').existsSync(), isTrue);
    }
  });
}
