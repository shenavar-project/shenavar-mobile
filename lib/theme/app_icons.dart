/// The app icons (asked 1405/09/17, the skin-matched ones; 1405/09/21, a choice of any in Settings): «آیکون
/// برنامه», the main one, any skin's, or «هم‌رنگ سبک» (the skin's, following it). The colors are
/// `scripts/skin-icons.json`'s (`make icons` draws the launcher icons from it; `test/app_icons_test.dart`
/// keeps this table equal to it). The icon itself is switched by the platform: an alternate icon set on
/// iOS, an activity-alias on Android 8+ (applied when the app leaves the screen).
library;

import 'package:flutter/services.dart';

import '../state/prefs.dart';

/// Skin id → (tile top, tile bottom, glyph). A skin not here (the default) has the main icon.
const skinIcons = <String, (Color, Color, Color)>{
  'lotus': (Color(0xFFE0508F), Color(0xFFB8306A), Color(0xFFFFFFFF)),
  'violet': (Color(0xFF8A6CFF), Color(0xFF5A3EE0), Color(0xFFFFFFFF)),
  'green': (Color(0xFF14B07A), Color(0xFF0B7A50), Color(0xFFFFFFFF)),
  'spring': (Color(0xFF8EDB6A), Color(0xFF2E9E4F), Color(0xFFFFFFFF)),
  'summer': (Color(0xFFFFC04D), Color(0xFFF07800), Color(0xFFFFFFFF)),
  'fall': (Color(0xFFF28A3C), Color(0xFFA8401A), Color(0xFFFFFFFF)),
  'winter': (Color(0xFF9AD2FF), Color(0xFF2D74C8), Color(0xFFFFFFFF)),
  'xmas': (Color(0xFFE5483C), Color(0xFF9E1F1A), Color(0xFFFFFFFF)),
  'love': (Color(0xFFFF7AA8), Color(0xFFD9336A), Color(0xFFFFFFFF)),
  'sparkle': (Color(0xFFFF8CC6), Color(0xFFE03C86), Color(0xFFFFFFFF)),
  'chromehearts': (Color(0xFF55585F), Color(0xFF121214), Color(0xFFE3E6EB)),
  'gta6': (Color(0xFF8B3DFF), Color(0xFFFF6A5C), Color(0xFFFFFFFF)),
  'win98': (Color(0xFF0A9A9A), Color(0xFF007373), Color(0xFFFFFFFF)),
  'winxp': (Color(0xFF4A97FF), Color(0xFF1F55CF), Color(0xFFFFFFFF)),
  'win7': (Color(0xFF62B5F2), Color(0xFF1D5DA8), Color(0xFFFFFFFF)),
  'terminal': (Color(0xFF141414), Color(0xFF000000), Color(0xFF3DFF7A)),
};

/// Christmas's Santa Claus hat (asked 1405/09/21: "for xmas, add Santa Claus hat too"), in the icon's 512
/// grid: `skin-icons.json`'s `hat` (the test keeps the two equal), drawn by `MarkPainter` here and by
/// `make-icons.py` on the launcher icons.
class IconHat {
  const IconHat({
    required this.body,
    required this.brim,
    required this.pompom,
    required this.red,
    required this.fur,
    required this.edge,
  });

  /// A start point, then cubic segments: the two control points and the end, six numbers each.
  final List<List<double>> body;

  /// The fur band, a stadium: its center x and y, width, height, and turn in degrees.
  final (double, double, double, double, double) brim;

  /// The pompom: x, y, radius.
  final (double, double, double) pompom;

  /// The body's red, and the fur's white that also edges the body.
  final Color red, fur;
  final double edge;
}

/// Skin id → its hat, for the icons that wear one.
const skinHats = <String, IconHat>{
  'xmas': IconHat(
    body: [
      [180, 96],
      [188, 44, 246, 6, 316, 12],
      [366, 16, 398, 48, 406, 88],
      [386, 72, 364, 68, 348, 74],
      [346, 82, 344, 90, 340, 98],
    ],
    brim: (258, 104, 204, 50, 4),
    pompom: (406, 94, 27),
    red: Color(0xFFD7261E),
    fur: Color(0xFFFFFFFF),
    edge: 9,
  ),
};

/// The icons to pick from (asked 1405/09/21: "add icon selection in the settings too … icons for all
/// themes"): `skin` follows the skin («هم‌رنگ سبک»), `default` is Shenavar's own, then every skin's, in
/// the skins' order.
final iconChoices = ['skin', 'default', ...skinIcons.keys];

/// The icon the settings ask for: the one picked, or with «هم‌رنگ سبک» the skin's (the main one for the
/// default skin).
String wantedIcon(Prefs p) {
  final pick = p.appIcon;
  final id = pick == 'skin' ? p.skin : pick;
  return skinIcons.containsKey(id) ? id : 'default';
}

class AppIcons {
  AppIcons._();
  static const _ch = MethodChannel('shenavar/platform');

  /// Whether the phone can change the app's icon (iOS; Android 8+).
  static Future<bool> supported() async =>
      await _ch.invokeMethod<bool>('icons_supported').catchError((_) => false) ?? false;

  /// The icon set now (or, on Android, waiting for the app to leave the screen).
  static Future<String> current() async =>
      await _ch.invokeMethod<String>('icon').catchError((_) => 'default') ?? 'default';

  /// Sets the icon the settings ask for, if it isn't already. iOS shows its own message for it.
  static Future<void> apply() async {
    final want = wantedIcon(Prefs.instance);
    if (!await supported() || await current() == want) return;
    await _ch.invokeMethod<bool>('set_icon', {'id': want}).catchError((_) => false);
  }
}
