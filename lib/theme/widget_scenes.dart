/// The home-screen widgets in the skin (asked 1405/09/28: "apply themes to widgets too, for example,
/// if it's winter theme, use snow and tree on the snow and snowman, or for windows xp, use windows xp
/// official wallpaper and etc."): a scene behind each widget and the skin's colors on it.
///
/// Painted here, once per skin and mode, square (the small widgets) and wide (the medium one), and
/// handed to the native widgets as pictures ([renderWidgetScene], `Store.publishWidgetScene`); they
/// only show them. Drawn, never a photograph, a logo or a game's art (`skins.dart`'s rule): Windows
/// XP's is a green hill under a blue sky, the wallpaper's look, not Microsoft's photograph. The busy
/// art keeps to the edges and the bottom band; the middle, where the ring and the lines sit, stays
/// calm, and the screens test measures the ink's contrast there.
library;

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'skins.dart';
import 'tokens.dart';

/// Raised when a scene's drawing changes: the app sends the scenes again after an update.
const sceneRevision = 2;

/// The scenes' size in points: the small widgets' square and the medium one's width (iOS's on a
/// 390-point phone, about Android's 2×2 and 4×2), drawn at [sceneScale].
const sceneSquare = Size(170, 170), sceneWide = Size(364, 170);
const sceneScale = 3.0;

/// Whether a skin dresses the widgets (the default keeps their plain look).
bool hasScene(String skin) => skin != 'default' && skins.any((s) => s.id == skin);

/// What the widgets write and draw in, over a skin's scene.
class WidgetLook {
  const WidgetLook({
    required this.label,
    required this.label2,
    required this.accent,
    required this.track,
    required this.button,
    required this.onButton,
    required this.deficit,
    required this.overtime,
    required this.light,
    this.veil = const Color(0x00000000),
  });

  /// The text, and its second level.
  final Color label, label2;

  /// The ring's worked share and today's mark; the ring's track under it.
  final Color accent, track;

  /// «یادداشت خروج» and its words.
  final Color button, onButton;

  /// The balance's figure: in deficit (orange) or ahead (green), the status colors of the ink's side.
  final Color deficit, overtime;

  /// Light ink on a dark scene: the week's status icons take their dark-mode colors.
  final bool light;

  /// Inside the ring, over the scene: whatever a launcher's shape puts behind the ring (a tree, a
  /// window), the worked time on it reads. Transparent on the plain look.
  final Color veil;

  Map<String, Object> toMap() => {
    'label': label.toARGB32(),
    'label2': label2.toARGB32(),
    'accent': accent.toARGB32(),
    'track': track.toARGB32(),
    'button': button.toARGB32(),
    'on_button': onButton.toARGB32(),
    'deficit': deficit.toARGB32(),
    'overtime': overtime.toARGB32(),
    'light': light,
    'veil': veil.toARGB32(),
  };
}

const _white = Color(0xFFFFFFFF), _black = Color(0xFF000000);

Color _o(Color c, double a) => c.withValues(alpha: a);

/// White on a dark color, near-black on a light one.
Color _on(Color c) => c.computeLuminance() > .45 ? const Color(0xFF111114) : _white;

/// The look over a skin's scene in one mode.
WidgetLook widgetLook(String skin, bool dark) {
  final t = skinTokens(skin, dark);
  WidgetLook make(Color label, Color accent, {Color? label2, Color? button, bool? light, Color? track}) {
    final isLight = light ?? label.computeLuminance() > .4;
    final b = button ?? accent;
    return WidgetLook(
      label: label,
      label2: label2 ?? _o(label, .8),
      accent: accent,
      track: track ?? _o(label, isLight ? .26 : .16),
      button: b,
      onButton: _on(b),
      deficit: isLight ? const Color(0xFFFF9F0A) : const Color(0xFFC93400),
      overtime: isLight ? const Color(0xFF30D158) : const Color(0xFF248A3D),
      light: isLight,
      veil: isLight ? _o(_black, .3) : _o(_white, .6),
    );
  }

  return switch (skin) {
    // The wallpaper's sky and hill (by night, the same hill under the stars): white ink.
    'winxp' => make(
      _white,
      _white,
      label2: _o(_white, .88),
      button: dark ? const Color(0xFF2E8B37) : const Color(0xFF3C9E3A),
      track: _o(_white, .3),
    ),
    // Aero's blue: white ink, a white button with Aero's blue words.
    'win7' when !dark => make(_white, _white, label2: _o(_white, .88), button: _white, track: _o(_white, .3)),
    // A window's gray face (high contrast black at night): its own ink and the navy (or yellow) accent.
    'win98' =>
      dark
          ? make(_white, const Color(0xFFFFD400), button: const Color(0xFFFFD400))
          : make(_black, const Color(0xFF000080), label2: const Color(0xFF1C1C1C)),
    _ => make(t.label, t.accent, label2: t.label2),
  };
}

/// Paints a skin's scene into [size] (a widget's whole face; it is cropped to fill a widget of
/// another shape, so nothing that matters sits at the very edge).
void paintWidgetScene(Canvas c, Size size, String skin, bool dark) {
  final w = size.width, h = size.height;
  // Seeded from the skin's name (not `hashCode`, which may differ between runs), so a scene is the same
  // picture every time it is painted.
  final seed = skin.codeUnits.fold(17, (a, b) => (a * 31 + b) & 0x3fffffff) ^ (w > h ? 7 : 3);
  final s = _Scene(c, w, h, dark, math.Random(seed));
  final skinDef = skinById(skin);
  if (skinDef.tint != null) {
    s.tinted(skinTokens(skin, dark));
    return;
  }
  switch (skin) {
    case 'spring':
      s.spring();
    case 'summer':
      s.summer();
    case 'fall':
      s.fall();
    case 'winter':
      s.winter();
    case 'xmas':
      s.xmas();
    case 'love':
      s.love();
    case 'sparkle':
      s.sparkle();
    case 'chromehearts':
      s.chrome();
    case 'gta6':
      s.sunset();
    case 'win98':
      s.win98();
    case 'winxp':
      s.winxp();
    case 'win7':
      s.win7();
    case 'terminal':
      s.terminal();
    default:
      c.drawRect(Offset.zero & size, Paint()..color = skinTokens(skin, dark).cell);
  }
}

/// A scene as a PNG, [sceneScale] pixels a point.
Future<Uint8List> renderWidgetScene(String skin, bool dark, {required bool wide}) async {
  final size = wide ? sceneWide : sceneSquare;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..scale(sceneScale);
  paintWidgetScene(c, size, skin, dark);
  final picture = rec.endRecording();
  final image = await picture.toImage((size.width * sceneScale).round(), (size.height * sceneScale).round());
  picture.dispose();
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  image.dispose();
  return bytes!.buffer.asUint8List();
}

/// The pieces the scenes are made of. Sizes go by the height (the same for both shapes); things on
/// the left or right are placed from their edge, so the wide scene only has more room between.
class _Scene {
  _Scene(this.c, this.w, this.h, this.dark, this.rnd);
  final Canvas c;
  final double w, h;
  final bool dark;
  final math.Random rnd;

  bool get wide => w > h * 1.3;
  Rect get all => Rect.fromLTWH(0, 0, w, h);

  double r(double a, double b) => a + rnd.nextDouble() * (b - a);

  /// Where the widgets write, read right to left: a small widget's ring, its line and the balance's
  /// lines (the right and the middle); a medium one's lines (the right) and its ring and button (the
  /// left). Props stay out of it; scattered things mostly do.
  Rect get calm =>
      wide ? Rect.fromLTRB(w * .04, h * .1, w * .97, h * .9) : Rect.fromLTRB(w * .2, h * .08, w * .97, h * .92);

  /// The free room for a prop on the ground: a small widget's lower left corner, a medium one's gap
  /// between its ring (16 to 80 points from the left) and its lines (right-aligned, reaching about 45%
  /// of the width). Launchers make the medium narrower than the scene (about 1.7:1, where 2.1:1 is
  /// drawn), and the crop keeps the left: the gap is then a fifth to a third of the scene's width.
  double get propX => wide ? w * .27 : h * .16;

  /// A random point between [top] and [bottom] (fractions of the height), mostly outside [calm].
  Offset spot(double top, double bottom, {double keep = .22}) {
    for (var i = 0; i < 8; i++) {
      final p = Offset(r(0, w), r(top, bottom) * h);
      if (!calm.contains(p) || rnd.nextDouble() < keep) return p;
    }
    return Offset(r(0, w * .15), r(top, bottom) * h);
  }

  /// A vertical gradient over the whole face (or [area]).
  void sky(List<Color> colors, [List<double>? stops, Rect? area]) {
    final a = area ?? all;
    c.drawRect(a, Paint()..shader = ui.Gradient.linear(a.topCenter, a.bottomCenter, colors, stops));
  }

  void glow(Offset at, double radius, Color color) =>
      c.drawCircle(at, radius, Paint()..shader = ui.Gradient.radial(at, radius, [color, _o(color, 0)]));

  /// A ground line from left to right through [ys] (heights at evenly spaced points), filled down.
  Path ground(List<double> ys) {
    final p = Path()..moveTo(-2, ys.first);
    final n = ys.length - 1;
    for (var i = 0; i < n; i++) {
      final x0 = w * i / n, x1 = w * (i + 1) / n, xm = (x0 + x1) / 2;
      p.cubicTo(xm, ys[i], xm, ys[i + 1], x1 + (i == n - 1 ? 2 : 0), ys[i + 1]);
    }
    return p
      ..lineTo(w + 2, h + 2)
      ..lineTo(-2, h + 2)
      ..close();
  }

  void fill(Path p, List<Color> colors, {double top = .6, double bottom = 1}) =>
      c.drawPath(p, Paint()..shader = ui.Gradient.linear(Offset(0, h * top), Offset(0, h * bottom), colors));

  void stars(int n, {double top = 0, double bottom = .55, Color color = _white}) {
    for (var i = 0; i < n; i++) {
      final at = spot(top, bottom, keep: .5);
      final big = rnd.nextDouble() < .15 && !calm.contains(at);
      c.drawCircle(at, big ? h * .009 : h * r(.003, .006), Paint()..color = _o(color, r(.45, .95)));
      if (big) glow(at, h * .03, _o(color, .35));
    }
  }

  void moon(Offset at, double radius, Color color) {
    glow(at, radius * 3.2, _o(color, .22));
    final disc = Path()..addOval(Rect.fromCircle(center: at, radius: radius));
    final bite = Path()
      ..addOval(Rect.fromCircle(center: at + Offset(radius * .48, -radius * .22), radius: radius * .86));
    c.drawPath(Path.combine(PathOperation.difference, disc, bite), Paint()..color = color);
  }

  void cloud(Offset at, double width, Color color, {double blur = 1.2}) {
    final p = Paint()
      ..color = color
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
    final u = width / 4;
    for (final (dx, dy, rr) in [(-1.3, .25, .8), (-.4, -.25, 1.15), (.6, -.05, .95), (1.4, .3, .7), (0.0, .45, .9)]) {
      c.drawCircle(at + Offset(dx * u, dy * u), rr * u, p);
    }
  }

  void flakes(int n, Color color, {double top = 0, double bottom = 1, double size = 1}) {
    final dot = Paint()..color = color;
    final line = Paint()
      ..color = color
      ..strokeWidth = h * .006 * size
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < n; i++) {
      final at = spot(top, bottom);
      if (rnd.nextDouble() < .12 && !calm.contains(at)) {
        // A six-armed flake.
        final rr = h * .02 * size;
        for (var k = 0; k < 3; k++) {
          final a = k * math.pi / 3 + .3;
          final d = Offset(math.cos(a), math.sin(a)) * rr;
          c.drawLine(at - d, at + d, line);
        }
      } else {
        c.drawCircle(at, h * r(.004, .011) * size, dot..color = _o(color, r(.55, 1) * color.a));
      }
    }
  }

  /// A pine on the ground at [x], [base]: three tiers, a trunk and, in winter, snow on each.
  void pine(double x, double base, double height, Color green, {Color? snow}) {
    final trunk = Paint()..color = dark ? const Color(0xFF2A1C14) : const Color(0xFF6B4A33);
    c.drawRect(Rect.fromLTWH(x - height * .05, base - height * .14, height * .1, height * .14), trunk);
    for (var k = 0; k < 3; k++) {
      final top = base - height * (1 - k * .24);
      final bottom = base - height * (.1 + (2 - k) * .2);
      final half = height * (.2 + k * .09);
      final tier = Path()
        ..moveTo(x, top)
        ..lineTo(x + half, bottom)
        ..lineTo(x - half, bottom)
        ..close();
      c.drawPath(tier, Paint()..color = Color.lerp(green, _black, k * .08)!);
      if (snow != null) {
        // Snow on the tier's top, with a scalloped edge.
        final drop = (bottom - top) * .42;
        final hw = half * .42;
        final cap = Path()
          ..moveTo(x, top)
          ..lineTo(x + hw, top + drop)
          ..quadraticBezierTo(x + hw * .5, top + drop * 1.25, x, top + drop * .95)
          ..quadraticBezierTo(x - hw * .5, top + drop * 1.25, x - hw, top + drop)
          ..close();
        c.drawPath(cap, Paint()..color = snow);
        c.drawLine(
          Offset(x - half * .85, bottom - h * .004),
          Offset(x + half * .85, bottom - h * .004),
          Paint()
            ..color = _o(snow, .9)
            ..strokeWidth = h * .012
            ..strokeCap = StrokeCap.round,
        );
      }
    }
  }

  void snowman(double x, double base, double size) {
    final body = dark ? const Color(0xFFC9D6EA) : _white;
    final shade = dark ? const Color(0xFF7F93B5) : const Color(0xFFC8D9EE);
    Paint ball(Offset at, double rr) =>
        Paint()..shader = ui.Gradient.radial(at - Offset(rr * .35, rr * .4), rr * 1.5, [body, shade]);
    final r1 = size * .22, r2 = size * .16, r3 = size * .115;
    final b1 = Offset(x, base - r1), b2 = Offset(x, base - r1 * 2 - r2 * .7), b3 = Offset(x, b2.dy - r2 - r3 * .75);
    // Its shadow on the snow, then the arms behind the middle.
    c.drawOval(
      Rect.fromCenter(center: Offset(x + r1 * .3, base), width: r1 * 2.6, height: r1 * .4),
      Paint()..color = _o(dark ? _black : const Color(0xFF9DB6D3), .35),
    );
    final twig = Paint()
      ..color = dark ? const Color(0xFF4A3424) : const Color(0xFF6B4A33)
      ..strokeWidth = size * .018
      ..strokeCap = StrokeCap.round;
    for (final side in [-1.0, 1.0]) {
      final from = b2 + Offset(side * r2 * .8, -r2 * .1);
      final to = from + Offset(side * size * .2, -size * .12);
      c.drawLine(from, to, twig);
      c.drawLine(to - Offset(side * size * .05, size * .03), to + Offset(side * size * .02, -size * .05), twig);
    }
    c.drawCircle(b1, r1, ball(b1, r1));
    c.drawCircle(b2, r2, ball(b2, r2));
    c.drawCircle(b3, r3, ball(b3, r3));
    final coal = Paint()..color = const Color(0xFF23262B);
    for (var k = 0; k < 3; k++) {
      c.drawCircle(b2 + Offset(0, -r2 * .45 + k * r2 * .45), size * .013, coal);
    }
    c.drawCircle(b3 + Offset(-r3 * .35, -r3 * .15), size * .014, coal);
    c.drawCircle(b3 + Offset(r3 * .35, -r3 * .15), size * .014, coal);
    // The carrot, pointing to the reading side.
    c.drawPath(
      Path()
        ..moveTo(b3.dx, b3.dy + r3 * .05)
        ..lineTo(b3.dx - r3 * 1.05, b3.dy + r3 * .25)
        ..lineTo(b3.dx, b3.dy + r3 * .32)
        ..close(),
      Paint()..color = const Color(0xFFF07A1E),
    );
    // A red scarf with its end hanging.
    final scarf = Paint()..color = dark ? const Color(0xFFB8322B) : const Color(0xFFD83A31);
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, b3.dy + r3 * .95), width: r3 * 2.1, height: r3 * .42),
        Radius.circular(r3 * .2),
      ),
      scarf,
    );
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x + r3 * .35, b3.dy + r3 * .95, r3 * .42, r3 * 1.1),
        Radius.circular(r3 * .15),
      ),
      scarf,
    );
    // A top hat.
    final hat = Paint()..color = const Color(0xFF1E2126);
    c.drawRect(Rect.fromCenter(center: Offset(x, b3.dy - r3 * .82), width: r3 * 2.1, height: r3 * .2), hat);
    c.drawRect(Rect.fromLTWH(x - r3 * .68, b3.dy - r3 * 1.75, r3 * 1.36, r3 * .95), hat);
    c.drawRect(
      Rect.fromLTWH(x - r3 * .68, b3.dy - r3 * 1.08, r3 * 1.36, r3 * .2),
      Paint()..color = const Color(0xFFD83A31),
    );
  }

  void leaf(Offset at, double length, double angle, Color color) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    final l = length / 2;
    c.drawPath(
      Path()
        ..moveTo(-l, 0)
        ..quadraticBezierTo(0, -l * .85, l, 0)
        ..quadraticBezierTo(0, l * .85, -l, 0)
        ..close(),
      Paint()..color = color,
    );
    c.drawLine(
      Offset(-l * 1.15, 0),
      Offset(l * .8, 0),
      Paint()
        ..color = _o(Color.lerp(color, _black, .35)!, .7)
        ..strokeWidth = length * .05,
    );
    c.restore();
  }

  void blossom(Offset at, double radius, Color petal, Color heart) {
    final p = Paint()..color = petal;
    for (var k = 0; k < 5; k++) {
      final a = k * 2 * math.pi / 5 - math.pi / 2;
      c.drawCircle(at + Offset(math.cos(a), math.sin(a)) * radius * .55, radius * .5, p);
    }
    c.drawCircle(at, radius * .28, Paint()..color = heart);
  }

  Path heartPath(Offset at, double size) {
    final x = at.dx, y = at.dy, s = size;
    return Path()
      ..moveTo(x, y + s * .38)
      ..cubicTo(x - s * .62, y - s * .02, x - s * .36, y - s * .56, x, y - s * .2)
      ..cubicTo(x + s * .36, y - s * .56, x + s * .62, y - s * .02, x, y + s * .38)
      ..close();
  }

  void sparkleStar(Offset at, double radius, Color color, {Color? halo}) {
    if (halo != null) glow(at, radius * 2.2, halo);
    c.drawPath(
      Path()
        ..moveTo(at.dx, at.dy - radius)
        ..quadraticBezierTo(at.dx, at.dy, at.dx + radius, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + radius)
        ..quadraticBezierTo(at.dx, at.dy, at.dx - radius, at.dy)
        ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - radius)
        ..close(),
      Paint()..color = color,
    );
  }

  Path starPath(Offset at, double radius) {
    final p = Path();
    for (var k = 0; k < 10; k++) {
      final a = -math.pi / 2 + k * math.pi / 5;
      final rr = k.isEven ? radius : radius * .45;
      final pt = at + Offset(math.cos(a), math.sin(a)) * rr;
      k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  /// A palm leaning toward [lean] (-1 left, 1 right), its fronds drooping.
  void palm(double x, double base, double height, Color color, {double lean = 1}) {
    final top = Offset(x + lean * height * .22, base - height);
    final trunk = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = height * .055
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(x, base)
        ..quadraticBezierTo(x + lean * height * .02, base - height * .55, top.dx, top.dy),
      trunk,
    );
    for (final a in [-2.75, -2.3, -1.85, -1.3, -.85, -.4]) {
      final dir = Offset(math.cos(a), math.sin(a));
      final tip = top + dir * height * .42 + Offset(0, height * .14);
      final mid = top + dir * height * .26 - Offset(0, height * .04);
      final side = Offset(-dir.dy, dir.dx) * height * .05;
      c.drawPath(
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(mid.dx + side.dx, mid.dy + side.dy, tip.dx, tip.dy)
          ..quadraticBezierTo(mid.dx - side.dx, mid.dy - side.dy, top.dx, top.dy)
          ..close(),
        Paint()..color = color,
      );
    }
  }

  // MARK: The scenes

  /// The plain tinted skins: the page in the accent's tint, soft glows and a few blurred circles.
  void tinted(Tokens t) {
    final base = dark ? const Color(0xFF1C1C1E) : _white;
    sky([Color.lerp(base, t.accent, dark ? .16 : .1)!, Color.lerp(base, t.accent, dark ? .06 : .03)!]);
    glow(Offset(0, h * .05), h * .75, _o(t.accent, dark ? .3 : .22));
    glow(Offset(w, h * 1.05), h * .7, _o(t.accent, dark ? .2 : .14));
    final blur = Paint()..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    for (final (x, y, rr, o) in [(.06, .8, .16, .1), (.12, .12, .1, .12), (.0, .45, .07, .14)]) {
      c.drawCircle(Offset(x * h, y * h), rr * h, blur..color = _o(t.accent, o));
    }
    if (wide) c.drawCircle(Offset(w * .42, h * .85), h * .1, blur..color = _o(t.accent, .1));
  }

  void spring() {
    if (dark) {
      sky([const Color(0xFF0A1710), const Color(0xFF12291A)]);
      glow(Offset(h * .1, 0), h * .6, const Color(0x29FF96C3));
    } else {
      sky([const Color(0xFFF6FCEE), const Color(0xFFE2F3D2)]);
      glow(Offset(h * .1, 0), h * .65, const Color(0x52FFB2D2));
    }
    fill(
      ground([h * .84, h * .8, h * .86, h * .82, h * .85]),
      dark ? [const Color(0xFF16351E), const Color(0xFF0F2516)] : [const Color(0xFFBFE6A4), const Color(0xFFA6DB86)],
      top: .8,
    );
    fill(
      ground([h * .91, h * .88, h * .92, h * .9]),
      dark ? [const Color(0xFF1C4426), const Color(0xFF14321C)] : [const Color(0xFF8FD36F), const Color(0xFF74C255)],
      top: .88,
    );
    // Flowers in the grass.
    for (var i = 0; i < (wide ? 9 : 5); i++) {
      final at = Offset(r(.04, .96) * w, r(.92, .98) * h);
      blossom(
        at,
        h * .016,
        dark ? const Color(0xFF8C7A99) : [_white, const Color(0xFFFFD1E1), const Color(0xFFFFF0A8)][i % 3],
        dark ? const Color(0xFFB59A3C) : const Color(0xFFF2B630),
      );
    }
    // A blossom branch from the top left corner, down its side.
    final wood = Paint()
      ..color = dark ? const Color(0xFF3B2A22) : const Color(0xFF7A4E3A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .026
      ..strokeCap = StrokeCap.round;
    c.drawPath(
      Path()
        ..moveTo(-h * .02, h * .06)
        ..quadraticBezierTo(h * .16, h * .1, h * .2, h * .3),
      wood,
    );
    c.drawLine(Offset(h * .1, h * .08), Offset(h * .2, h * .04), wood..strokeWidth = h * .015);
    final petal = dark ? const Color(0xFFB97A97) : const Color(0xFFFFB7D0);
    final heart = dark ? const Color(0xFF9E4A6E) : const Color(0xFFE8578E);
    for (final (x, y, rr) in [(.04, .05, .05), (.13, .1, .045), (.2, .04, .04), (.19, .2, .045), (.21, .31, .038)]) {
      blossom(Offset(x * h, y * h), rr * h, petal, heart);
    }
    for (var i = 0; i < (wide ? 9 : 5); i++) {
      leaf(spot(.1, .85), h * .03, r(0, math.pi), _o(petal, .75));
    }
    if (dark) {
      for (var i = 0; i < (wide ? 12 : 7); i++) {
        final at = spot(.35, .88);
        glow(at, h * .035, const Color(0x66D9FF7A));
        c.drawCircle(at, h * .006, Paint()..color = const Color(0xFFEFFFB0));
      }
    }
  }

  void summer() {
    final sea = h * .7, sand = h * .82;
    final sun = Offset(h * .14, h * .14);
    if (dark) {
      sky([const Color(0xFF061019), const Color(0xFF0E2A3D)], null, Rect.fromLTWH(0, 0, w, sea));
      stars(wide ? 26 : 14, bottom: .6);
      moon(sun, h * .06, const Color(0xFFFFF1C9));
    } else {
      sky([const Color(0xFF63BFF2), const Color(0xFFBCE7FF)], null, Rect.fromLTWH(0, 0, w, sea));
      glow(sun, h * .28, const Color(0x99FFE9A0));
      c.drawCircle(sun, h * .075, Paint()..color = const Color(0xFFFFD24D));
      final gull = Paint()
        ..color = const Color(0xFF3D5A73)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .008
        ..strokeCap = StrokeCap.round;
      for (final (x, y) in [(h * .3, h * .1), (h * .38, h * .16)]) {
        c.drawPath(
          Path()
            ..moveTo(x - h * .03, y)
            ..quadraticBezierTo(x - h * .015, y - h * .02, x, y)
            ..quadraticBezierTo(x + h * .015, y - h * .02, x + h * .03, y),
          gull,
        );
      }
    }
    sky(
      dark ? [const Color(0xFF0B2E40), const Color(0xFF082331)] : [const Color(0xFF2FA4D8), const Color(0xFF55C1E8)],
      null,
      Rect.fromLTWH(0, sea, w, sand - sea + 2),
    );
    final wave = Paint()
      ..color = _o(_white, dark ? .18 : .55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .007
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < (wide ? 10 : 5); i++) {
      final x = r(0, w), y = r(sea + h * .02, sand - h * .02);
      c.drawLine(Offset(x, y), Offset(x + h * r(.05, .1), y), wave);
    }
    if (dark) {
      // The moon's path on the water.
      for (var i = 0; i < 4; i++) {
        final y = sea + (sand - sea) * (i + .5) / 4;
        c.drawLine(
          Offset(sun.dx - h * (.03 + i * .015), y),
          Offset(sun.dx + h * (.03 + i * .015), y),
          wave..color = const Color(0x80FFE7A8),
        );
      }
    }
    fill(
      ground([sand, sand - h * .015, sand + h * .01, sand - h * .01]),
      dark ? [const Color(0xFF3A3122), const Color(0xFF2A2418)] : [const Color(0xFFF8E2B2), const Color(0xFFEFCB86)],
      top: .82,
    );
    // A beach umbrella in the free corner, a starfish at the other end.
    final ux = wide ? propX : h * .09, ub = h * .99, us = wide ? 1.0 : .8;
    c.drawLine(
      Offset(ux, ub),
      Offset(ux - h * .015, ub - h * .24 * us),
      Paint()
        ..color = dark ? const Color(0xFF6E6658) : const Color(0xFF8A7A66)
        ..strokeWidth = h * .011,
    );
    final canopy = Rect.fromCenter(
      center: Offset(ux - h * .015, ub - h * .24 * us),
      width: h * .24 * us,
      height: h * .16 * us,
    );
    for (var k = 0; k < 4; k++) {
      c.drawArc(
        canopy,
        math.pi + k * math.pi / 4,
        math.pi / 4,
        true,
        Paint()
          ..color = k.isEven
              ? (dark ? const Color(0xFF9E3B33) : const Color(0xFFE5483C))
              : (dark ? const Color(0xFFB9B2A6) : _white),
      );
    }
    c.save();
    c.translate(wide ? propX + h * .2 : w - h * .08, h * .95);
    c.drawPath(
      starPath(Offset.zero, h * .035),
      Paint()..color = dark ? const Color(0xFF9A5A3A) : const Color(0xFFF08A4B),
    );
    c.restore();
  }

  void fall() {
    if (dark) {
      sky([const Color(0xFF150D09), const Color(0xFF25160E)]);
      moon(Offset(wide ? propX : h * .3, h * .12), h * .05, const Color(0xFFF6E3D0));
    } else {
      sky([const Color(0xFFFFF4E6), const Color(0xFFF6DCC0)]);
      glow(Offset(0, 0), h * .7, const Color(0x40E67828));
    }
    final colors = dark
        ? [const Color(0xFF8A3E1A), const Color(0xFFA8571F), const Color(0xFF6E2E16), const Color(0xFF9C6A1E)]
        : [const Color(0xFFE07A2E), const Color(0xFFC0531A), const Color(0xFFE9A53B), const Color(0xFFB8462A)];
    // A tree at the left edge, half out of the frame (in the medium widget, in the gap too).
    void tree(double tx, double base, double size) {
      c.drawPath(
        Path()
          ..moveTo(tx - size * .07, base)
          ..lineTo(tx - size * .04, base - size * .6)
          ..lineTo(tx + size * .04, base - size * .6)
          ..lineTo(tx + size * .07, base)
          ..close(),
        Paint()..color = dark ? const Color(0xFF3A2414) : const Color(0xFF6B3E22),
      );
      for (var i = 0; i < 14; i++) {
        final at = Offset(tx + r(-.28, .28) * size, base - size * r(.6, 1));
        c.drawCircle(at, size * r(.11, .18), Paint()..color = _o(colors[i % 4], .92));
      }
    }

    tree(h * .04, h * .92, h * .6);
    if (wide) tree(propX, h * .94, h * .42);
    fill(
      ground([h * .92, h * .9, h * .93, h * .91]),
      dark ? [const Color(0xFF3A2314), const Color(0xFF2A190E)] : [const Color(0xFFE7B98A), const Color(0xFFD9A06E)],
      top: .9,
    );
    for (var i = 0; i < (wide ? 18 : 10); i++) {
      leaf(Offset(r(0, w), r(.92, 1) * h), h * .04, r(0, math.pi), colors[i % 4]);
    }
    for (var i = 0; i < (wide ? 12 : 6); i++) {
      leaf(spot(.05, .85), h * r(.035, .05), r(0, math.pi * 2), _o(colors[i % 4], .85));
    }
  }

  void winter() {
    if (dark) {
      sky([const Color(0xFF060B17), const Color(0xFF13254A)]);
      stars(wide ? 28 : 15, bottom: .55);
      moon(Offset(wide ? propX : h * .24, h * .13), h * .05, const Color(0xFFE8F1FF));
    } else {
      sky([const Color(0xFFC9DFF6), const Color(0xFFEEF6FF)]);
      glow(Offset(w * .5, 0), h * .8, const Color(0x40FFFFFF));
    }
    // Hills of snow behind, then the pines, then the ground.
    fill(
      ground([h * .78, h * .74, h * .8, h * .75, h * .79]),
      dark ? [const Color(0xFF2A3B5C), const Color(0xFF223250)] : [const Color(0xFFE6F0FA), const Color(0xFFD8E6F5)],
      top: .74,
    );
    final green = dark ? const Color(0xFF0E2A24) : const Color(0xFF2F6B4F);
    final snow = dark ? const Color(0xFF9DB0CF) : _white;
    final light = Color.lerp(green, _white, dark ? .05 : .14)!;
    pine(wide ? h * .03 : 0, h * .9, wide ? h * .52 : h * .44, green, snow: snow);
    if (wide) {
      pine(propX - h * .14, h * .9, h * .36, light, snow: snow);
      pine(propX + h * .16, h * .91, h * .26, light, snow: snow);
    }
    fill(
      ground([h * .9, h * .88, h * .91, h * .89]),
      dark ? [const Color(0xFF34486C), const Color(0xFF26385A)] : [_white, const Color(0xFFE2ECF7)],
      top: .88,
    );
    snowman(wide ? propX : h * .1, h * .975, wide ? h * .32 : h * .2);
    flakes(wide ? 46 : 26, dark ? const Color(0xCCFFFFFF) : _white, size: 1.1);
  }

  void xmas() {
    if (dark) {
      sky([const Color(0xFF07120C), const Color(0xFF0F2418)]);
    } else {
      sky([const Color(0xFFFFF8F1), const Color(0xFFF6E3DE)]);
    }
    // A string of lights hung from the top left, over the side the lines don't reach.
    final wire = Paint()
      ..color = dark ? const Color(0xFF2E3B33) : const Color(0x993A2A22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = h * .006;
    final bulbs = [const Color(0xFFE23B30), const Color(0xFF1E9C52), const Color(0xFFF2B63B), const Color(0xFF2F7BD8)];
    final span = wide ? w * .5 : w * .55;
    const hooks = 2;
    var n = 0;
    for (var k = 0; k < hooks; k++) {
      final x0 = span * k / hooks, x1 = span * (k + 1) / hooks, y = h * .015, sag = h * .045;
      c.drawPath(
        Path()
          ..moveTo(x0, y)
          ..quadraticBezierTo((x0 + x1) / 2, y + sag * 2, x1, y),
        wire,
      );
      for (final tt in [.2, .4, .6, .8]) {
        final x = x0 + (x1 - x0) * tt;
        final yy = y + sag * 2 * 2 * tt * (1 - tt);
        final col = bulbs[n++ % 4];
        if (dark) glow(Offset(x, yy + h * .022), h * .05, _o(col, .55));
        c.drawRect(
          Rect.fromCenter(center: Offset(x, yy + h * .005), width: h * .012, height: h * .012),
          Paint()..color = const Color(0xFF6B6B6B),
        );
        c.drawOval(
          Rect.fromCenter(center: Offset(x, yy + h * .024), width: h * .022, height: h * .034),
          Paint()..color = col,
        );
      }
    }
    fill(
      ground([h * .92, h * .9, h * .93, h * .91]),
      dark ? [const Color(0xFF2A3B34), const Color(0xFF1F2E28)] : [_white, const Color(0xFFEDEFF3)],
      top: .9,
    );
    // The tree in the free corner, presents beside it.
    final tx = wide ? propX : h * .1, base = h * .93, th = wide ? h * .56 : h * .36;
    c.drawRect(
      Rect.fromLTWH(tx - h * .022, base - h * .05, h * .044, h * .05),
      Paint()..color = const Color(0xFF5A3A26),
    );
    final green = dark ? const Color(0xFF1B5E3A) : const Color(0xFF1E7A45);
    for (var k = 0; k < 4; k++) {
      final top = base - th + k * th * .2;
      final bottom = base - h * .045 - (3 - k) * th * .14;
      final half = th * (.12 + k * .065);
      c.drawPath(
        Path()
          ..moveTo(tx, top)
          ..lineTo(tx + half, bottom)
          ..lineTo(tx - half, bottom)
          ..close(),
        Paint()..color = Color.lerp(green, _black, k * .06)!,
      );
    }
    for (var i = 0; i < 12; i++) {
      final yy = r(.2, .9);
      final at = Offset(tx + r(-1, 1) * th * (.08 + yy * .26), base - th + yy * th * .9);
      final col = bulbs[i % 4];
      if (dark) glow(at, h * .03, _o(col, .6));
      c.drawCircle(at, h * .011, Paint()..color = col);
    }
    final starAt = Offset(tx, base - th - h * .01);
    glow(starAt, h * .07, const Color(0x99FFD54A));
    c.drawPath(starPath(starAt, h * .04), Paint()..color = const Color(0xFFFFC928));
    void present(Rect box, Color color, Color ribbon) {
      c.drawRect(box, Paint()..color = color);
      c.drawRect(
        Rect.fromCenter(center: box.center, width: box.width * .2, height: box.height),
        Paint()..color = ribbon,
      );
      c.drawRect(
        Rect.fromCenter(center: box.center, width: box.width, height: box.height * .18),
        Paint()..color = ribbon,
      );
      c.drawCircle(box.topCenter, box.width * .14, Paint()..color = ribbon);
    }

    final px = tx + th * .3;
    present(Rect.fromLTWH(px, base - h * .07, h * .08, h * .07), const Color(0xFFD23A30), const Color(0xFFF2C94C));
    present(
      Rect.fromLTWH(px + h * .085, base - h * .05, h * .065, h * .05),
      const Color(0xFF2E8F55),
      const Color(0xFFE23B30),
    );
    flakes(wide ? 30 : 16, dark ? const Color(0xB3FFFFFF) : const Color(0xFFC5D3E3), top: .15, bottom: .88, size: .9);
  }

  void love() {
    if (dark) {
      sky([const Color(0xFF1A0B12), const Color(0xFF2E1020)]);
      glow(Offset(h * .1, 0), h * .7, const Color(0x40FF5A8C));
    } else {
      sky([const Color(0xFFFFF1F6), const Color(0xFFFFD9E6)]);
      glow(Offset(h * .1, 0), h * .7, const Color(0x52FF8CB4));
    }
    final base = dark ? const Color(0xFFFF6FA1) : const Color(0xFFE6457A);
    void heart(Offset at, double size, double o) {
      if (dark) glow(at, size, _o(base, o * .5));
      c.drawPath(heartPath(at, size), Paint()..color = _o(base, o));
    }

    heart(Offset(h * .03, h * .94), h * .4, dark ? .32 : .22);
    heart(Offset(h * .12, h * .14), h * .18, dark ? .3 : .22);
    if (wide) heart(Offset(propX, h * .82), h * .24, dark ? .34 : .24);
    for (var i = 0; i < (wide ? 12 : 7); i++) {
      heart(spot(.12, .95, keep: .12), h * r(.04, .08), r(.25, .5));
    }
  }

  void sparkle() {
    if (dark) {
      sky([const Color(0xFF170A15), const Color(0xFF2A1035)]);
      glow(Offset(h * .1, 0), h * .7, const Color(0x40FF50AA));
      glow(Offset(w, h), h * .7, const Color(0x388C46FF));
    } else {
      sky([const Color(0xFFFFE8F4), const Color(0xFFF5D3F1)]);
      glow(Offset(h * .1, 0), h * .7, const Color(0x52FF78B9));
      glow(Offset(w, h), h * .7, const Color(0x40C864FF));
    }
    final glitter = dark ? [_white, const Color(0xFFFF9ED1)] : [_white, const Color(0xFFFF8CC6)];
    for (var i = 0; i < (wide ? 70 : 40); i++) {
      c.drawCircle(spot(0, 1, keep: .35), h * r(.003, .007), Paint()..color = _o(glitter[i % 2], r(.5, .95)));
    }
    for (var i = 0; i < (wide ? 10 : 6); i++) {
      sparkleStar(
        spot(.04, .96, keep: .05),
        h * r(.025, .055),
        _white,
        halo: dark ? const Color(0x99FF7AB8) : const Color(0xB3FF8CC6),
      );
    }
  }

  void chrome() {
    c.drawRect(
      all,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset.zero,
          Offset(w, h),
          dark
              ? [const Color(0xFF060607), const Color(0xFF17171B), const Color(0xFF0A0A0C)]
              : [const Color(0xFFF7F7F9), const Color(0xFFD2D4D9), const Color(0xFFE9EAEE)],
          [0, .55, 1],
        ),
    );
    // Brushed-metal sheen.
    final sheen = Paint()
      ..color = _o(_white, dark ? .05 : .35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    for (final x in [.2, .55, .9]) {
      c.drawPath(
        Path()
          ..moveTo(w * x, -10)
          ..lineTo(w * x + h * .12, -10)
          ..lineTo(w * x - h * .3, h + 10)
          ..lineTo(w * x - h * .42, h + 10)
          ..close(),
        sheen,
      );
    }
    void chromeHeart(Offset at, double size) {
      final path = heartPath(at, size);
      final bounds = path.getBounds();
      c.drawPath(
        path,
        Paint()
          ..shader = ui.Gradient.linear(
            bounds.topLeft,
            bounds.bottomRight,
            dark
                ? [const Color(0xFFF2F2F4), const Color(0xFF6E727A), const Color(0xFFC9CCD2), const Color(0xFF55585F)]
                : [_white, const Color(0xFF9EA2AA), const Color(0xFFE6E7EA), const Color(0xFF7E828A)],
            [0, .4, .7, 1],
          ),
      );
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * .025
          ..color = dark ? const Color(0xFF8A8E96) : const Color(0xFF6B6F77),
      );
    }

    chromeHeart(Offset(h * .04, h * .9), h * .36);
    chromeHeart(Offset(h * .12, h * .13), h * .17);
    if (wide) chromeHeart(Offset(propX, h * .86), h * .2);
    for (var i = 0; i < (wide ? 6 : 3); i++) {
      sparkleStar(spot(.05, .95, keep: .05), h * .02, _o(_white, dark ? .8 : .95));
    }
  }

  void sunset() {
    final horizon = h * .84;
    if (dark) {
      sky(
        [const Color(0xFF120A24), const Color(0xFF3A1450), const Color(0xFFB8406A)],
        [0, .62, 1],
        Rect.fromLTWH(0, 0, w, horizon),
      );
      stars(wide ? 18 : 10, bottom: .45);
    } else {
      sky(
        [const Color(0xFFFFC2D6), const Color(0xFFFFD3BC), const Color(0xFFFFE2A8)],
        [0, .6, 1],
        Rect.fromLTWH(0, 0, w, horizon),
      );
    }
    // A striped sun sinking behind the city, on the free side.
    final sun = Offset(wide ? propX : h * .16, horizon);
    final sr = h * (wide ? .22 : .17);
    c.save();
    c.clipRect(Rect.fromLTWH(0, 0, w, horizon));
    glow(sun, sr * 1.7, dark ? const Color(0x66FF7A3C) : const Color(0x80FFB070));
    c.drawCircle(
      sun,
      sr,
      Paint()
        ..shader = ui.Gradient.linear(
          sun - Offset(0, sr),
          sun,
          dark
              ? [const Color(0xFFFFB45A), const Color(0xFFFF4F8B)]
              : [const Color(0xFFFFE08A), const Color(0xFFFF8FA3)],
        ),
    );
    final cut = Paint()..color = dark ? const Color(0xFF8C2C5E) : const Color(0xFFFFDCB2);
    for (var k = 0; k < 4; k++) {
      final y = horizon - sr * (.12 + k * .17);
      c.drawRect(Rect.fromLTWH(sun.dx - sr, y, sr * 2, sr * (.06 - k * .01)), cut);
    }
    c.restore();
    // The skyline, low, lit at night.
    final city = dark ? const Color(0xFF1A0F2E) : const Color(0xFFC9A3DB);
    var x = -h * .02;
    final windows = [const Color(0xFFFFD27A), const Color(0xFFFF5FA2), const Color(0xFF5FE1FF)];
    while (x < w) {
      final bw = h * r(.06, .11), bh = h * (rnd.nextDouble() < .15 ? r(.13, .18) : r(.05, .1));
      final rect = Rect.fromLTWH(x, horizon - bh + h * .03, bw, bh + h);
      c.drawRect(rect, Paint()..color = city);
      if (dark) {
        for (var yy = rect.top + h * .015; yy < h; yy += h * .028) {
          for (var xx = rect.left + h * .012; xx < rect.right - h * .015; xx += h * .022) {
            if (rnd.nextDouble() < .3) {
              c.drawRect(Rect.fromLTWH(xx, yy, h * .008, h * .011), Paint()..color = _o(windows[rnd.nextInt(3)], .8));
            }
          }
        }
      }
      x += bw + h * r(0, .015);
    }
    final palmColor = dark ? const Color(0xFF0B0616) : const Color(0xFF8E6BB0);
    palm(h * .02, h * 1.02, h * .58, palmColor, lean: 1);
    if (wide) palm(propX + h * .22, h * 1.02, h * .4, palmColor, lean: -1);
  }

  void win98() {
    final face = dark ? _black : const Color(0xFFC0C0C0);
    c.drawRect(all, Paint()..color = face);
    final u = h * .01;
    // The raised edge: light at the top and start, shadow at the bottom and end.
    final hi = Paint()..color = dark ? const Color(0xFFC0C0C0) : _white;
    final hi2 = Paint()..color = dark ? const Color(0xFF808080) : const Color(0xFFDFDFDF);
    final lo = Paint()..color = dark ? const Color(0xFFC0C0C0) : _black;
    final lo2 = Paint()..color = const Color(0xFF808080);
    c.drawRect(Rect.fromLTWH(0, 0, w, u), hi);
    c.drawRect(Rect.fromLTWH(0, 0, u, h), hi);
    c.drawRect(Rect.fromLTWH(u, u, w - 2 * u, u), hi2);
    c.drawRect(Rect.fromLTWH(u, u, u, h - 2 * u), hi2);
    c.drawRect(Rect.fromLTWH(0, h - u, w, u), lo);
    c.drawRect(Rect.fromLTWH(w - u, 0, u, h), lo);
    c.drawRect(Rect.fromLTWH(u, h - 2 * u, w - 2 * u, u), lo2);
    c.drawRect(Rect.fromLTWH(w - 2 * u, u, u, h - 2 * u), lo2);
    // A thin title bar, dark at the reading side (a right-to-left window), its buttons at the other;
    // above where the widgets begin to write.
    final bar = Rect.fromLTWH(2 * u, 2 * u, w - 4 * u, h * .062);
    c.drawRect(
      bar,
      Paint()
        ..shader = ui.Gradient.linear(
          bar.centerRight,
          bar.centerLeft,
          dark
              ? [const Color(0xFF800080), const Color(0xFFB040B0)]
              : [const Color(0xFF000080), const Color(0xFF1084D0)],
        ),
    );
    final b = bar.height * .74;
    for (var k = 0; k < 3; k++) {
      final box = Rect.fromLTWH(
        bar.left + u * 1.2 + k * (b * 1.1 + u * .4),
        bar.top + (bar.height - b) / 2,
        b * 1.1,
        b,
      );
      c.drawRect(box, Paint()..color = dark ? _black : const Color(0xFFC0C0C0));
      c.drawRect(Rect.fromLTWH(box.left, box.top, box.width, u * .5), hi);
      c.drawRect(Rect.fromLTWH(box.left, box.top, u * .5, box.height), hi);
      c.drawRect(Rect.fromLTWH(box.left, box.bottom - u * .5, box.width, u * .5), lo);
      c.drawRect(Rect.fromLTWH(box.right - u * .5, box.top, u * .5, box.height), lo);
      final ink = Paint()
        ..color = dark ? _white : _black
        ..strokeWidth = u * .6
        ..style = PaintingStyle.stroke;
      final g = box.deflate(b * .26);
      switch (k) {
        case 0: // close
          c.drawLine(g.topLeft, g.bottomRight, ink);
          c.drawLine(g.topRight, g.bottomLeft, ink);
        case 1: // maximize
          c.drawRect(g, ink);
        default: // minimize
          c.drawLine(g.bottomLeft, g.bottomRight, ink..strokeWidth = u * .9);
      }
    }
  }

  void winxp() {
    final horizon = h * .62;
    if (dark) {
      sky([const Color(0xFF040A1C), const Color(0xFF0C2550)], null, Rect.fromLTWH(0, 0, w, horizon + h * .1));
      stars(wide ? 30 : 16, bottom: .5);
      moon(Offset(h * .16, h * .14), h * .05, const Color(0xFFEAF1FF));
    } else {
      sky(
        [const Color(0xFF1655C4), const Color(0xFF2A73D6), const Color(0xFF4A8EE0)],
        [0, .55, 1],
        Rect.fromLTWH(0, 0, w, horizon + h * .1),
      );
      // Soft white clouds, as the wallpaper's: high, on the free side and over the gap.
      cloud(Offset(h * .2, h * .12), h * .24, const Color(0xDDFFFFFF), blur: 2.5);
      cloud(Offset(h * .04, h * .3), h * .14, const Color(0xAAFFFFFF), blur: 2);
      if (wide) {
        cloud(Offset(propX, h * .14), h * .2, const Color(0xBBFFFFFF), blur: 2.5);
        cloud(Offset(w - h * .1, h * .06), h * .12, const Color(0x66FFFFFF), blur: 2);
      }
    }
    // A hill behind at the end, then the green one, its crest toward the start.
    fill(
      ground([h * .7, h * .68, h * .64, h * .6]),
      dark ? [const Color(0xFF0C2A10), const Color(0xFF0A220C)] : [const Color(0xFF4E9E30), const Color(0xFF3C8424)],
      top: .6,
      bottom: .85,
    );
    final hill = Path()
      ..moveTo(-2, h * .66)
      ..cubicTo(w * .18, h * .52, w * .36, h * .54, w * .55, h * .66)
      ..cubicTo(w * .72, h * .76, w * .86, h * .8, w + 2, h * .8)
      ..lineTo(w + 2, h + 2)
      ..lineTo(-2, h + 2)
      ..close();
    c.drawPath(
      hill,
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(0, h * .55),
          Offset(0, h),
          dark
              ? [const Color(0xFF1B4E1E), const Color(0xFF0C2A0F)]
              : [const Color(0xFF4FAE2C), const Color(0xFF2C7A18)],
        ),
    );
    // Light along the crest.
    c.drawPath(
      Path()
        ..moveTo(0, h * .665)
        ..cubicTo(w * .18, h * .525, w * .36, h * .545, w * .55, h * .665),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .03
        ..color = dark ? const Color(0x264A8A3A) : const Color(0x557BD04A)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
  }

  void win7() {
    if (dark) {
      sky([const Color(0xFF0A1422), const Color(0xFF13243A), const Color(0xFF0B1626)], [0, .55, 1]);
    } else {
      sky([const Color(0xFF0B3F8C), const Color(0xFF1C66B8), const Color(0xFF15509E)], [0, .55, 1]);
      glow(Offset(h * .3, h * .2), h * .7, const Color(0x40BFE6FF));
    }
    // Light sweeping across from the lower left, as Aero's wallpapers, brightest where nothing is written.
    final light = dark ? const Color(0xFF4FA8E0) : _white;
    for (final (y0, y1, o) in [(1.1, -.1, .24), (1.25, .15, .14), (.95, -.3, .1)]) {
      final band = Path()
        ..moveTo(-w * .1, h * y0)
        ..cubicTo(w * .3, h * (y0 - .45), w * .6, h * (y1 + .5), w * 1.1, h * y1)
        ..lineTo(w * 1.1, h * (y1 + .12))
        ..cubicTo(w * .6, h * (y1 + .62), w * .3, h * (y0 - .33), -w * .1, h * (y0 + .12))
        ..close();
      c.drawPath(
        band,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset(0, h),
            Offset(w, 0),
            [_o(light, dark ? o * .6 : o), _o(light, dark ? o * .3 : o * .45), _o(light, 0)],
            [0, .45, 1],
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
  }

  void terminal() {
    if (dark) {
      c.drawRect(all, Paint()..color = const Color(0xFF020804));
      glow(Offset(w / 2, h / 2), w * .7, const Color(0x1A3DFF7A));
      final line = Paint()..color = const Color(0x59000000);
      for (var y = 0.0; y < h; y += 2) {
        c.drawRect(Rect.fromLTWH(0, y, w, .8), line);
      }
      // The screen's dark corners.
      c.drawRect(
        all,
        Paint()
          ..shader = ui.Gradient.radial(
            Offset(w / 2, h / 2),
            w * .75,
            [const Color(0x00000000), const Color(0x99000000)],
            [.55, 1],
          ),
      );
      // A prompt and its cursor in the free corner.
      final green = Paint()
        ..color = const Color(0xFF3DFF7A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * .014
        ..strokeCap = StrokeCap.square;
      final at = Offset(wide ? propX - h * .05 : h * .07, h * .9);
      glow(at + Offset(h * .06, 0), h * .12, const Color(0x333DFF7A));
      c.drawPath(
        Path()
          ..moveTo(at.dx, at.dy - h * .03)
          ..lineTo(at.dx + h * .03, at.dy)
          ..lineTo(at.dx, at.dy + h * .03),
        green,
      );
      c.drawRect(
        Rect.fromLTWH(at.dx + h * .06, at.dy + h * .018, h * .05, h * .014),
        Paint()..color = const Color(0xFF3DFF7A),
      );
    } else {
      c.drawRect(all, Paint()..color = const Color(0xFFF4F0DF));
      final bar = Paint()..color = const Color(0xFFDCEBD1);
      for (var y = h * .06; y < h; y += h * .24) {
        c.drawRect(Rect.fromLTWH(0, y, w, h * .12), bar);
      }
      // The tractor feed's holes and their perforated lines.
      final hole = Paint()..color = const Color(0xFFDDD6BC);
      final perf = Paint()
        ..color = const Color(0xFFC9C1A2)
        ..strokeWidth = h * .004;
      for (final x in [h * .045, w - h * .045]) {
        for (var y = h * .04; y < h; y += h * .09) {
          c.drawCircle(Offset(x, y), h * .016, hole);
        }
        final px = x < w / 2 ? x + h * .04 : x - h * .04;
        for (var y = 0.0; y < h; y += h * .03) {
          c.drawLine(Offset(px, y), Offset(px, y + h * .015), perf);
        }
      }
    }
  }
}
