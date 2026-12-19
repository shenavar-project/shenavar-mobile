// The home-screen widgets' scenes (lib/theme/widget_scenes.dart): every skin's, light and dark,
// square and wide, painted; the ink is checked for contrast against the scene where the widgets
// write (the ring and the line under it in a small widget, the lines in a medium one). With SHOTS=1
// it also writes each skin's three widgets, mocked over their scenes, to build/shots/widgets/.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shenavar/theme/skins.dart';
import 'package:shenavar/theme/widget_scenes.dart';

final _shots = Platform.environment['SHOTS'] == '1';

/// WCAG's contrast ratio of two opaque colors.
double _contrast(Color a, Color b) {
  final la = a.computeLuminance(), lb = b.computeLuminance();
  final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
  return (hi + .05) / (lo + .05);
}

/// The scene's pixels, at one point a pixel.
Future<(ByteData, int, int)> _pixels(String skin, bool dark, bool wide) async {
  final size = wide ? sceneWide : sceneSquare;
  final rec = ui.PictureRecorder();
  paintWidgetScene(Canvas(rec), size, skin, dark);
  final image = await rec.endRecording().toImage(size.width.round(), size.height.round());
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  return (data, image.width, image.height);
}

/// The ink's worst contrast over a zone (fractions of the face): each pixel's against the label,
/// the darkest tenth or the lightest tenth (whichever is nearer the ink) taken as the zone's color,
/// so a few bright flakes don't fail it but a band of them would. [veil]: laid over the scene first
/// (inside the ring).
double _zoneContrast((ByteData, int, int) px, Rect zone, Color ink, {Color? veil}) {
  final (data, w, h) = px;
  final ratios = <double>[];
  for (var y = (zone.top * h).round(); y < (zone.bottom * h).round(); y += 2) {
    for (var x = (zone.left * w).round(); x < (zone.right * w).round(); x += 2) {
      final i = (y * w + x) * 4;
      var c = Color.fromARGB(255, data.getUint8(i), data.getUint8(i + 1), data.getUint8(i + 2));
      if (veil != null) c = Color.alphaBlend(veil, c);
      ratios.add(_contrast(c, ink));
    }
  }
  ratios.sort();
  return ratios[(ratios.length * .1).floor()];
}

void main() {
  testWidgets('every skin\'s scene reads under its ink', (tester) async {
    final low = <String>[];
    await tester.runAsync(() async {
      for (final s in skins.where((s) => hasScene(s.id))) {
        for (final dark in [false, true]) {
          final look = widgetLook(s.id, dark);
          final mode = dark ? 'dark' : 'light';
          final square = await _pixels(s.id, dark, false);
          final wide = await _pixels(s.id, dark, true);
          for (final (name, px, zone, veiled) in [
            ('ring', square, const Rect.fromLTRB(.3, .25, .7, .6), true),
            ('line', square, const Rect.fromLTRB(.25, .8, .75, .9), false),
            ('lines', wide, const Rect.fromLTRB(.5, .15, .92, .62), false),
            // The medium's ring, at the left whatever the launcher's shape (2.1:1 or 1.7:1).
            ('medium ring', wide, const Rect.fromLTRB(.06, .3, .19, .52), true),
          ]) {
            final ratio = _zoneContrast(px, zone, look.label, veil: veiled ? look.veil : null);
            if (ratio < 3) low.add('${s.id} $mode $name ${ratio.toStringAsFixed(2)}');
          }
        }
      }
    });
    expect(low, isEmpty, reason: 'the ink must read over the scene where the widgets write');
  });

  testWidgets('a scene renders as a PNG of its size', (tester) async {
    await tester.runAsync(() async {
      final png = await renderWidgetScene('winter', false, wide: true);
      final codec = await ui.instantiateImageCodec(png);
      final frame = await codec.getNextFrame();
      expect(frame.image.width, (sceneWide.width * sceneScale).round());
      expect(frame.image.height, (sceneWide.height * sceneScale).round());
    });
    expect(hasScene('default'), isFalse);
    expect(hasScene('winxp'), isTrue);
    expect(hasScene('nonsense'), isFalse);
  });

  if (_shots) {
    testWidgets('the widgets in every skin (shots)', (tester) async {
      final font = FontLoader('Vazirmatn');
      for (final w in ['Regular', 'Bold']) {
        font.addFont(rootBundle.load('assets/fonts/Vazirmatn-$w.ttf'));
      }
      await font.load();
      tester.view.physicalSize = const Size(960 * 2, 560 * 2);
      tester.view.devicePixelRatio = 2;
      for (final s in skins) {
        for (final dark in [false, true]) {
          await tester.pumpWidget(
            RepaintBoundary(
              key: const ValueKey('shot'),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: _Board(skin: s.id, dark: dark),
              ),
            ),
          );
          await tester.pump();
          final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
          await tester.runAsync(() async {
            final image = await boundary.toImage(pixelRatio: 2);
            final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
            File('build/shots/widgets/${s.id}-${dark ? 'dark' : 'light'}.png')
              ..createSync(recursive: true)
              ..writeAsBytesSync(bytes!.buffer.asUint8List());
          });
        }
      }
    });
  }
}

/// The three widgets of one skin and mode, mocked as the native layouts draw them, on a page.
class _Board extends StatelessWidget {
  const _Board({required this.skin, required this.dark});
  final String skin;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final scene = hasScene(skin);
    final look = scene
        ? widgetLook(skin, dark)
        : WidgetLook(
            label: dark ? const Color(0xFFFFFFFF) : const Color(0xE6000000),
            label2: dark ? const Color(0xDBEBEBF5) : const Color(0xDB3C3C43),
            accent: dark ? const Color(0xFF409CFF) : const Color(0xFF0062CC),
            track: const Color(0x33787880),
            button: dark ? const Color(0xFF409CFF) : const Color(0xFF0062CC),
            onButton: const Color(0xFFFFFFFF),
            deficit: dark ? const Color(0xFFFF9F0A) : const Color(0xFFC93400),
            overtime: dark ? const Color(0xFF30D158) : const Color(0xFF248A3D),
            light: dark,
          );
    TextStyle st(double size, {bool bold = false, Color? c}) => TextStyle(
      fontFamily: 'Vazirmatn',
      fontSize: size,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      color: c ?? look.label,
    );
    // [size] is the widget's; the scene is painted at its own ([shape]) and cropped to fill, kept at
    // its bottom left, as Android draws it (`Widgets.Face.scene`).
    Widget face(Size size, Widget child, {Size? shape}) => ClipRRect(
      borderRadius: BorderRadius.circular(22),
      child: SizedBox.fromSize(
        size: size,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF)),
            if (scene) CustomPaint(painter: _ScenePainter(skin, dark, shape ?? size)),
            Padding(padding: const EdgeInsets.all(16), child: child),
          ],
        ),
      ),
    );
    Widget ring(double size, double width, Widget center) => SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _Ring(look.accent, look.track, width, scene ? look.veil : null),
        child: Center(child: center),
      ),
    );
    return ColoredBox(
      color: dark ? const Color(0xFF000000) : const Color(0xFF8E8E93),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('$skin · ${dark ? 'dark' : 'light'}', style: st(12, c: const Color(0xFFFFFFFF))),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final size in [sceneSquare, const Size(176, 223)]) ...[
                  face(
                    size,
                    shape: sceneSquare,
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ring(
                          92,
                          9,
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('۵:۵۲', style: st(20, bold: true)),
                              Text('از ۹:۰۰', style: st(11, c: look.label2)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        // The demo's line, the longest a small widget writes.
                        Text('نمایشی · ساعت رفتن ۱۷:۰۰', style: st(13, bold: true)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
                face(
                  sceneSquare,
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('تراز مهر', style: st(13, c: look.label2)),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Text('−۴:۳۰', style: st(30, bold: true, c: look.deficit)),
                      ),
                      Text('روزی ۳۰ دقیقه بیشتر', style: st(12, c: look.label2)),
                      Text('۴ روز مشکل‌دار', style: st(12, bold: true, c: look.deficit)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // The medium as `widget_today_medium.xml` lays it out: the lines on the right, the ring and
            // «یادداشت خروج» in a column at the left; at the scene's shape and at a launcher's (1.7:1).
            Row(
              children: [
                for (final size in [sceneWide, const Size(333, 193)]) ...[
                  face(
                    size,
                    shape: sceneWide,
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text('ساعت ۱۷:۰۰ می‌توانی بروی', style: st(17, bold: true)),
                              Text('ورود ۸:۰۰ · ۳:۰۸ مانده', style: st(13, c: look.label2)),
                              Text('نمایشی · تراز دوره −۲۶:۱۵', style: st(13, bold: true)),
                              const SizedBox(height: 6),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (var i = 0; i < 6; i++)
                                    Container(
                                      width: i == 3 ? 16 : 8,
                                      height: i == 3 ? 16 : 8,
                                      margin: const EdgeInsets.symmetric(horizontal: 4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: i == 3 ? look.accent : _o(look.label, .4),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ring(64, 7, Text('۵:۵۲', style: st(14, bold: true))),
                            const SizedBox(height: 8),
                            Container(
                              height: 36,
                              padding: const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(color: look.button, borderRadius: BorderRadius.circular(18)),
                              child: Text('یادداشت خروج', style: st(13, bold: true, c: look.onButton)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}

Color _o(Color c, double a) => c.withValues(alpha: a);

class _ScenePainter extends CustomPainter {
  _ScenePainter(this.skin, this.dark, this.shape);
  final String skin;
  final bool dark;
  final Size shape;
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / shape.width > size.height / shape.height
        ? size.width / shape.width
        : size.height / shape.height;
    canvas
      ..save()
      ..translate(0, size.height - shape.height * s)
      ..scale(s);
    paintWidgetScene(canvas, shape, skin, dark);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ScenePainter o) => o.skin != skin || o.dark != dark || o.shape != shape;
}

class _Ring extends CustomPainter {
  _Ring(this.accent, this.track, this.width, this.veil);
  final Color accent, track;
  final Color? veil;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(width / 2, width / 2, size.width - width, size.height - width);
    if (veil != null) canvas.drawOval(r, Paint()..color = veil!);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawOval(r, p..color = track);
    canvas.drawArc(r, -1.5708, 6.2832 * .65, false, p..color = accent);
  }

  @override
  bool shouldRepaint(_Ring o) => false;
}
