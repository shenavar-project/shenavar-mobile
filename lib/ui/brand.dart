/// Shenavar's mark drawn as vectors (the icon: a clock floating on a wave, `assets/brand/icon.png`),
/// so it can move: the boot animation and the intro's first slide. The same shapes the desktop's
/// QR code carries in its middle (`crates/pair/src/qr.rs`).
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../state/store.dart';
import '../theme/app_icons.dart';
import '../theme/tokens.dart';

/// The mark's moving parts. Every value at its rest gives the icon as it is.
class MarkPose {
  const MarkPose({this.ring = 1, this.minute = 0, this.hour = 0, this.wave = 0, this.waveDrawn = 1, this.glyph = 1});

  /// How much of the ring is drawn (0..1, from the top, clockwise).
  final double ring;

  /// The hands' turn from where the icon has them, in turns (1 = a full circle).
  final double minute, hour;

  /// The wave's phase, in periods: it flows to the side as this grows.
  final double wave;

  /// How much of the wave is drawn, from the start.
  final double waveDrawn;

  /// The white glyph's opacity.
  final double glyph;
}

/// Paints the tile and its glyph in a square, in the icon's own 512 grid.
class MarkPainter extends CustomPainter {
  MarkPainter(this.pose, {this.tile = true, this.dark = false, this.colors, this.hat});
  final MarkPose pose;
  final bool tile;

  /// A skin's icon's hat (Christmas's Santa Claus hat, `theme/app_icons.dart`), on the ring.
  final IconHat? hat;

  /// A skin's icon (`theme/app_icons.dart`): its tile's top and bottom, and the glyph's color.
  final (Color, Color, Color)? colors;

  /// The dark icon (as the home screen shows it in dark mode, `scripts/make-icons.py`): a
  /// near-black tile and the glyph in the tile's gradient, a little lighter.
  final bool dark;

  static const top = Color(0xFF317CF0), bottom = Color(0xFF16A6B9);
  static const darkTop = Color(0xFF2C2C30), darkBottom = Color(0xFF0C0C0E);
  static const glyphTop = Color(0xFF4092E6), glyphBottom = Color(0xFF37A8CF);

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 512;
    if (tile) {
      final r = RSuperellipse.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width * .2237));
      canvas.drawRSuperellipse(
        r,
        Paint()
          ..shader = ui.Gradient.linear(
            Offset.zero,
            Offset(0, size.height),
            colors != null ? [colors!.$1, colors!.$2] : (dark ? const [darkTop, darkBottom] : const [top, bottom]),
          ),
      );
    }
    if (pose.glyph <= 0) return;
    canvas.save();
    canvas.scale(s);
    final white = (colors?.$3 ?? const Color(0xFFFFFFFF)).withValues(alpha: pose.glyph.clamp(0, 1));
    // Dark: the glyph takes the gradient (in the 512 grid, after the scale).
    final ink = dark && colors == null
        ? ui.Gradient.linear(Offset.zero, const Offset(0, 512), [
            glyphTop.withValues(alpha: white.a),
            glyphBottom.withValues(alpha: white.a),
          ])
        : null;
    final stroke = Paint()
      ..color = white
      ..shader = ink
      ..style = PaintingStyle.stroke;
    const c = Offset(256, 218);

    // The ring, drawn from the top.
    if (pose.ring > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: 120),
        -math.pi / 2,
        2 * math.pi * pose.ring.clamp(0, 1),
        false,
        stroke
          ..strokeWidth = 27
          ..strokeCap = pose.ring < 1 ? StrokeCap.round : StrokeCap.butt,
      );
    }
    // The hands: the hour hand up, the minute hand toward four o'clock.
    void hand(double turns, double len, double width, double rest) {
      final a = (rest + turns) * 2 * math.pi;
      canvas.drawLine(
        c,
        c + Offset(math.sin(a) * len, -math.cos(a) * len),
        stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.butt,
      );
    }

    hand(pose.hour, 82, 25, 0);
    hand(pose.minute, 72, 23, 1 / 3);
    canvas.drawCircle(
      c,
      16,
      Paint()
        ..color = white
        ..shader = ink,
    );

    // The wave: a cosine between x 100 and 414, flowing with the phase.
    if (pose.waveDrawn > 0) {
      final path = Path();
      const x0 = 100.0, x1 = 414.0;
      final end = x0 + (x1 - x0) * pose.waveDrawn.clamp(0, 1);
      for (var x = x0; x <= end + .1; x += 4) {
        final y = 412 + 20 * math.cos(2 * math.pi * ((x - x0) / 168 - pose.wave) + math.pi);
        x == x0 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      canvas.drawPath(
        path,
        stroke
          ..strokeWidth = 22
          ..strokeCap = StrokeCap.butt
          ..strokeJoin = StrokeJoin.round,
      );
    }
    if (hat != null) _hat(canvas, hat!, pose.glyph.clamp(0, 1).toDouble());
    canvas.restore();
  }

  /// The hat as `make-icons.py` draws it on the launcher icon: the red body edged in fur, the fur brim,
  /// the pompom.
  static void _hat(Canvas canvas, IconHat h, double opacity) {
    final fur = h.fur.withValues(alpha: h.fur.a * opacity), red = h.red.withValues(alpha: h.red.a * opacity);
    final body = Path()..moveTo(h.body.first[0], h.body.first[1]);
    for (final c in h.body.skip(1)) {
      body.cubicTo(c[0], c[1], c[2], c[3], c[4], c[5]);
    }
    body.close();
    canvas.drawPath(body, Paint()..color = red);
    canvas.drawPath(
      body,
      Paint()
        ..color = fur
        ..style = PaintingStyle.stroke
        ..strokeWidth = h.edge
        ..strokeJoin = StrokeJoin.round,
    );
    final (cx, cy, w, ht, deg) = h.brim;
    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(deg * math.pi / 180);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: w, height: ht), Radius.circular(ht / 2)),
      Paint()..color = fur,
    );
    canvas.restore();
    final (px, py, r) = h.pompom;
    canvas.drawCircle(Offset(px, py), r, Paint()..color = fur);
  }

  @override
  bool shouldRepaint(MarkPainter o) =>
      o.tile != tile ||
      o.dark != dark ||
      o.colors != colors ||
      o.hat != hat ||
      o.pose.ring != pose.ring ||
      o.pose.minute != pose.minute ||
      o.pose.hour != pose.hour ||
      o.pose.wave != pose.wave ||
      o.pose.waveDrawn != pose.waveDrawn ||
      o.pose.glyph != pose.glyph;
}

/// The mark as a widget, still or posed.
class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 84, this.pose = const MarkPose(), this.shadow = true, this.colors, this.hat});

  /// A skin's icon by its id (`theme/app_icons.dart`; `default` or an unknown id: the main one).
  Mark.icon(String id, {Key? key, double size = 84, bool shadow = true})
    : this(key: key, size: size, shadow: shadow, colors: skinIcons[id], hat: skinHats[id]);

  final double size;
  final MarkPose pose;
  final bool shadow;

  /// A skin's icon instead of the main one (`theme/app_icons.dart`).
  final (Color, Color, Color)? colors;

  /// Its hat, if it wears one (Christmas's).
  final IconHat? hat;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Shenavar',
    image: true,
    child: DecoratedBox(
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: BorderRadius.circular(size * .2237)),
        shadows: shadow
            ? [
                BoxShadow(
                  color: Tokens.of(context).dark
                      ? const Color(0x80000000)
                      : (colors?.$2 ?? const Color(0xFF2B86E3)).withValues(alpha: .32),
                  blurRadius: size * .28,
                  offset: Offset(0, size * .12),
                ),
              ]
            : null,
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: MarkPainter(pose, dark: colors == null && Tokens.of(context).dark, colors: colors, hat: hat),
      ),
    ),
  );
}

/// The boot animation (asked 1405/09/17: "when the app boots up, add an animation, like Telegram"):
/// it takes over from the launch screen with the icon where the launch screen had it, the hands
/// make a turn while the wave flows, and once the app is ready the page opens from the clock's
/// middle as the mark lifts away. It never holds the app back: the hands' turn runs while the core
/// opens, and the opening starts as soon as both are done. Reduced motion: a short fade.
class BootSplash extends StatefulWidget {
  const BootSplash({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  State<BootSplash> createState() => _BootSplashState();
}

class _BootSplashState extends State<BootSplash> with TickerProviderStateMixin {
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 760));
  late final _idle = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final _open = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    _turn.forward().whenComplete(_maybeOpen);
    _idle.repeat();
    _open.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _turn.value = 1;
      _open.duration = const Duration(milliseconds: 220);
    }
    _maybeOpen();
  }

  void _maybeOpen() {
    if (_opening || !mounted || _turn.isAnimating) return;
    if (AppScope.read(context).booting) return;
    _opening = true;
    _open.forward();
  }

  @override
  void dispose() {
    _turn.dispose();
    _idle.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Rebuilt when the store changes, so the end of booting starts the opening.
    AppScope.of(context);
    WidgetsBinding.instance.addPostFrameCallback((_) => _maybeOpen());
    final t = Tokens.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return IgnorePointer(
      ignoring: _opening,
      child: AnimatedBuilder(
        animation: Listenable.merge([_turn, _idle, _open]),
        builder: (context, _) {
          final turn = Curves.easeInOutCubic.transform(_turn.value);
          final open = _open.value;
          final pose = MarkPose(minute: turn, hour: turn / 12, wave: _idle.value + turn * .5);
          final size = 112.0;
          final lift = Curves.easeInCubic.transform(open);
          // A small bounce as the hands land, then the lift.
          final bounce = 1 + .05 * math.sin(math.pi * ((_turn.value - .7) / .3).clamp(0, 1));
          return CustomPaint(
            painter: still ? _Fade(t.bg, open) : _Hole(t.bg, Curves.easeInOutCubic.transform(open)),
            child: Center(
              child: Opacity(
                opacity: (1 - open * 1.6).clamp(0, 1),
                child: Transform.scale(
                  scale: still ? 1 : bounce * (1 + .5 * lift),
                  child: Mark(size: size, pose: still ? const MarkPose() : pose, shadow: false),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The page's color with a hole that grows from the middle, showing the app under it.
class _Hole extends CustomPainter {
  _Hole(this.color, this.v);
  final Color color;
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final far = math.sqrt(size.width * size.width + size.height * size.height) / 2;
    final p = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    if (v > 0) p.addOval(Rect.fromCircle(center: c, radius: far * v));
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Hole o) => o.v != v || o.color != color;
}

class _Fade extends CustomPainter {
  _Fade(this.color, this.v);
  final Color color;
  final double v;
  @override
  void paint(Canvas canvas, Size size) =>
      canvas.drawRect(Offset.zero & size, Paint()..color = color.withValues(alpha: 1 - v));
  @override
  bool shouldRepaint(_Fade o) => o.v != v || o.color != color;
}
