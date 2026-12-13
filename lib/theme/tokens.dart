/// The artboards' tokens (docs/ui/mobile, the `.ph` and `.ph.dark` variables), light and dark,
/// as they are, and the skins' variants of them (`skins.dart`). Status colors are semantic and
/// shared by every screen; they never change with the skin or its accent.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import 'skins.dart';

class Tokens {
  const Tokens._({
    required this.dark,
    required this.bg,
    required this.cell,
    required this.label,
    required this.label2,
    required this.label3,
    required this.sep,
    required this.fill,
    required this.fill2,
    required this.glass,
    required this.glassBorder,
    required this.glassRing,
    required this.glassShadow,
    required this.hi,
    required this.lens,
    required this.sheet,
    required this.sheetCell,
    required this.scrim,
    required this.accent,
    required this.tint,
    required this.button,
    required this.green,
    required this.yellow,
    required this.red,
    required this.orange,
    required this.blue,
    required this.purple,
    required this.teal,
    required this.gray,
    required this.badge,
    this.skin = 'default',
    this.onButton = const Color(0xFFFFFFFF),
    this.round = 1,
    this.glows = const [],
    this.fx = Fx.none,
  });

  final bool dark;
  final Color bg, cell, label, label2, label3, sep, fill, fill2;
  final Color glass, glassBorder, glassRing, hi, lens, sheet, sheetCell, scrim;
  final List<BoxShadow> glassShadow;
  final Color accent, tint, button;
  final Color green, yellow, red, orange, blue, purple, teal, gray, badge;

  /// The skin these come from («سبک», `skins.dart`).
  final String skin;

  /// Text and icons on [button] (white, or near-black on a light accent).
  final Color onButton;

  /// How round corners are: 1 as the artboards, 0 square (the old Windows skins).
  final double round;

  /// The skin's glows on the page, and what moves on it.
  final List<Glow> glows;
  final Fx fx;

  /// A corner radius in this skin.
  double r(double radius) => radius * round;

  Tokens copyWith({
    String? skin,
    Color? bg,
    Color? cell,
    Color? label,
    Color? label2,
    Color? label3,
    Color? sep,
    Color? fill,
    Color? fill2,
    Color? glass,
    Color? glassBorder,
    Color? hi,
    Color? sheet,
    Color? sheetCell,
    Color? accent,
    Color? tint,
    Color? button,
    Color? onButton,
    double? round,
    List<Glow>? glows,
    Fx? fx,
  }) => Tokens._(
    dark: dark,
    bg: bg ?? this.bg,
    cell: cell ?? this.cell,
    label: label ?? this.label,
    label2: label2 ?? this.label2,
    label3: label3 ?? this.label3,
    sep: sep ?? this.sep,
    fill: fill ?? this.fill,
    fill2: fill2 ?? this.fill2,
    glass: glass ?? this.glass,
    glassBorder: glassBorder ?? this.glassBorder,
    glassRing: glassRing,
    glassShadow: glassShadow,
    hi: hi ?? this.hi,
    lens: lens,
    sheet: sheet ?? this.sheet,
    sheetCell: sheetCell ?? this.sheetCell,
    scrim: scrim,
    accent: accent ?? this.accent,
    tint: tint ?? this.tint,
    button: button ?? this.button,
    green: green,
    yellow: yellow,
    red: red,
    orange: orange,
    blue: blue,
    purple: purple,
    teal: teal,
    gray: gray,
    badge: badge,
    skin: skin ?? this.skin,
    onButton: onButton ?? this.onButton,
    round: round ?? this.round,
    glows: glows ?? this.glows,
    fx: fx ?? this.fx,
  );

  static const light = Tokens._(
    dark: false,
    bg: Color(0xFFF2F2F7),
    cell: Color(0xFFFFFFFF),
    label: Color(0xE6000000),
    label2: Color(0xDB3C3C43),
    label3: Color(0xC73C3C43),
    sep: Color(0x333C3C43),
    fill: Color(0x29787880),
    fill2: Color(0x1A787880),
    glass: Color(0x99FFFFFF),
    glassBorder: Color(0xCCFFFFFF),
    glassRing: Color(0x12000000),
    glassShadow: [
      BoxShadow(color: Color(0x1F000000), blurRadius: 30, offset: Offset(0, 8)),
      BoxShadow(color: Color(0x0F000000), blurRadius: 3, offset: Offset(0, 1)),
    ],
    hi: Color(0xF2FFFFFF),
    lens: Color(0x12000000),
    sheet: Color(0xD1F8F8FA),
    sheetCell: Color(0xE6FFFFFF),
    scrim: Color(0x38000000),
    accent: Color(0xFF007AFF),
    tint: Color(0xFF0062CC),
    button: Color(0xFF0062CC),
    green: Color(0xFF34C759),
    yellow: Color(0xFFFFCC00),
    red: Color(0xFFFF3B30),
    orange: Color(0xFFFF9500),
    blue: Color(0xFF007AFF),
    purple: Color(0xFFAF52DE),
    teal: Color(0xFF30B0C7),
    gray: Color(0xFF8E8E93),
    badge: Color(0xFFD70015),
  );

  static const darkTheme = Tokens._(
    dark: true,
    bg: Color(0xFF000000),
    cell: Color(0xFF1C1C1E),
    label: Color(0xF0FFFFFF),
    label2: Color(0xBDEBEBF5),
    label3: Color(0x99EBEBF5),
    sep: Color(0xA6545458),
    fill: Color(0x5C787880),
    fill2: Color(0x3D787880),
    glass: Color(0x942A2A2C),
    glassBorder: Color(0x21FFFFFF),
    glassRing: Color(0x80000000),
    glassShadow: [BoxShadow(color: Color(0x8C000000), blurRadius: 30, offset: Offset(0, 8))],
    hi: Color(0x29FFFFFF),
    lens: Color(0x24FFFFFF),
    sheet: Color(0xD6222224),
    sheetCell: Color(0x14FFFFFF),
    scrim: Color(0x80000000),
    accent: Color(0xFF0A84FF),
    tint: Color(0xFF409CFF),
    button: Color(0xFF0071E3),
    green: Color(0xFF30D158),
    yellow: Color(0xFFFFD60A),
    red: Color(0xFFFF453A),
    orange: Color(0xFFFF9F0A),
    blue: Color(0xFF0A84FF),
    purple: Color(0xFFBF5AF2),
    teal: Color(0xFF40C8E0),
    gray: Color(0xFF98989D),
    badge: Color(0xFFFF453A),
  );

  /// The tokens for here: light or dark (the phone's, or the one picked in «ظاهر»), in the skin
  /// picked there.
  static Tokens of(BuildContext context) {
    final dark = CupertinoTheme.brightnessOf(context) == Brightness.dark;
    final skin = LookScope.maybeOf(context)?.skin;
    if (skin == null || skin == 'default') return dark ? darkTheme : light;
    return skinTokens(skin, dark);
  }
}

/// The status a dot, a bar or a tile draws in (the artboards' `d-*` classes).
enum Tone {
  ok, // approved, complete: green
  wait, // pending, leave: yellow
  bad, // rejected: red
  none, // missing: dashed gray
  leave,
  holiday,
  remote,
  remoteNoted, // teal with a dashed ring
  deficit, // orange
  coreDeficit, // red with a halo
  today, // accent
  presence, // blue
  off, // gray
  noted, // dashed gray, tinted
  hidden,
}

extension ToneColor on Tone {
  Color color(Tokens t) => switch (this) {
    Tone.ok => t.green,
    Tone.wait || Tone.leave => t.yellow,
    Tone.bad || Tone.coreDeficit => t.red,
    Tone.holiday => t.purple,
    Tone.remote || Tone.remoteNoted => t.teal,
    Tone.deficit => t.orange,
    Tone.today => t.accent,
    Tone.presence => t.blue,
    Tone.none || Tone.off || Tone.noted => t.gray,
    Tone.hidden => const Color(0x00000000),
  };
}

/// Type sizes from the artboards (17 body, 34 large title, 13 caption…), in Vazirmatn.
class Type {
  static const family = 'Vazirmatn';
  static TextStyle body(Tokens t, {double size = 17, FontWeight w = FontWeight.w400, Color? c}) => TextStyle(
    fontFamily: family,
    fontSize: size,
    fontWeight: w,
    height: 1.45,
    color: c ?? t.label,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
  static TextStyle largeTitle(Tokens t) => body(t, size: 34, w: FontWeight.w800).copyWith(height: 1.3);
  static TextStyle sub(Tokens t) => body(t, size: 15, c: t.label2);
  static TextStyle cap(Tokens t) => body(t, size: 13, w: FontWeight.w600, c: t.label2);
  static TextStyle note(Tokens t) => body(t, size: 13, c: t.label2).copyWith(height: 1.55);
}
