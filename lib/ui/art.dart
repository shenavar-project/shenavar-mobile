/// Drawings that move (asked 1405/09/24: "add more animations and graphics"): the mark that answers a
/// pull to refresh, and the pictures of the empty states. Each one plays once, or only while
/// something works, and keeps still under reduced motion (its last frame at once).
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../theme/tokens.dart';
import 'brand.dart';

/// [CupertinoSliverRefreshControl]'s indicator: [PullMark] under the page's top row, coming in with
/// the pull and shrinking away as the page settles back.
Widget pullIndicator(BuildContext context, RefreshIndicatorMode mode, double pulled, double trigger, double extent) {
  final share = trigger <= 0 ? 0.0 : (pulled / trigger).clamp(0.0, 1.0);
  final shown = switch (mode) {
    RefreshIndicatorMode.armed || RefreshIndicatorMode.refresh => 1.0,
    RefreshIndicatorMode.inactive => 0.0,
    _ => share,
  };
  return Center(
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: Opacity(
              opacity: Curves.easeOut.transform(shown),
              child: Transform.scale(
                scale: mode == RefreshIndicatorMode.done ? .6 + .4 * share : 1,
                child: PullMark(mode: mode, share: share),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The mark in the accent, without its tile: as the page is pulled its ring draws itself and its
/// hands wind with the finger; while syncing the hands turn and the wave flows. Under reduced
/// motion the ring still follows the finger, and syncing shows the system's activity indicator.
class PullMark extends StatefulWidget {
  const PullMark({super.key, required this.mode, required this.share});
  final RefreshIndicatorMode mode;

  /// How far the pull has come toward syncing (0..1).
  final double share;

  @override
  State<PullMark> createState() => _PullMarkState();
}

class _PullMarkState extends State<PullMark> with SingleTickerProviderStateMixin {
  // One cycle: the minute hand turns six times, the hour hand once, the wave three periods, so the
  // cycle repeats without a jump.
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 4800));

  bool get _working => widget.mode == RefreshIndicatorMode.armed || widget.mode == RefreshIndicatorMode.refresh;

  void _sync() {
    final go = _working && !MediaQuery.disableAnimationsOf(context);
    if (go && !_turn.isAnimating) _turn.repeat();
    if (!go && _turn.isAnimating) _turn.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(PullMark old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _turn.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    if (_working && MediaQuery.disableAnimationsOf(context)) return const CupertinoActivityIndicator(radius: 12);
    final whole = _working || widget.mode == RefreshIndicatorMode.done;
    return Semantics(
      label: _working ? 'در حال همگام‌سازی' : null,
      child: AnimatedBuilder(
        animation: _turn,
        builder: (context, _) {
          final pull = whole ? 1.0 : widget.share;
          final spin = _turn.value;
          return SizedBox.square(
            dimension: 46,
            child: CustomPaint(
              painter: MarkPainter(
                MarkPose(
                  ring: pull,
                  minute: pull * .75 + spin * 6,
                  hour: pull * .08 + spin,
                  wave: spin * 3,
                  waveDrawn: pull,
                ),
                tile: false,
                colors: (t.accent, t.accent, t.accent),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Plays a drawing once from its first build ([still]: its last frame at once).
abstract class _Once extends StatefulWidget {
  const _Once({super.key});
  Duration get length;
  CustomPainter painter(BuildContext context, double v);
  Size get size;

  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.length);
  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) {
      _c.value = 1;
    } else {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) => CustomPaint(size: widget.size, painter: widget.painter(context, _c.value)),
    ),
  );
}

/// [v] from [a] to [b] as 0..1, eased.
double _part(double v, double a, double b, [Curve curve = Curves.easeOutCubic]) =>
    curve.transform(((v - a) / (b - a)).clamp(0.0, 1.0));

/// A four-pointed sparkle around [c].
Path _sparkle(Offset c, double r) => Path()
  ..moveTo(c.dx, c.dy - r)
  ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
  ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
  ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
  ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
  ..close();

/// «همه چیز مرتب است»: a calendar page pops in, a check is drawn across it, three sparkles twinkle,
/// in the approved green.
class AllClearArt extends _Once {
  const AllClearArt({super.key});
  @override
  Duration get length => const Duration(milliseconds: 1500);
  @override
  Size get size => const Size.square(112);
  @override
  CustomPainter painter(BuildContext context, double v) {
    final t = Tokens.of(context);
    return _AllClearPainter(v, green: t.green, dark: t.dark);
  }
}

class _AllClearPainter extends CustomPainter {
  _AllClearPainter(this.v, {required this.green, required this.dark});
  final double v;
  final Color green;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    final page = _part(v, 0, .4, Curves.easeOutBack);
    if (page > 0) {
      canvas.save();
      canvas.translate(60, 64);
      canvas.scale(.6 + .4 * page);
      canvas.translate(-60, -64);
      final a = _part(v, 0, .2);
      final body = RRect.fromLTRBR(20, 26, 100, 104, const Radius.circular(16));
      canvas.drawRRect(body, Paint()..color = green.withValues(alpha: (dark ? .2 : .13) * a));
      canvas.save();
      canvas.clipRRect(body);
      canvas.drawRect(const Rect.fromLTRB(20, 26, 100, 46), Paint()..color = green.withValues(alpha: .35 * a));
      canvas.restore();
      final line = Paint()
        ..color = green.withValues(alpha: a)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      canvas.drawRRect(body, line);
      // The binder rings.
      canvas.drawLine(const Offset(44, 18), const Offset(44, 34), line..strokeWidth = 5);
      canvas.drawLine(const Offset(76, 18), const Offset(76, 34), line);
      canvas.restore();
    }
    final check = _part(v, .32, .7, Curves.easeInOut);
    if (check > 0) {
      final path = Path()
        ..moveTo(42, 72)
        ..lineTo(55, 85)
        ..lineTo(80, 58);
      final drawn = Path();
      var left = check * path.computeMetrics().fold<double>(0, (sum, m) => sum + m.length);
      for (final m in path.computeMetrics()) {
        drawn.addPath(m.extractPath(0, math.min(left, m.length)), Offset.zero);
        left -= m.length;
        if (left <= 0) break;
      }
      canvas.drawPath(
        drawn,
        Paint()
          ..color = green
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.5
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
    // Sparkles: in one after another, each a little larger than it rests.
    const spots = [(Offset(106, 28), 11.0), (Offset(11, 60), 8.0), (Offset(105, 98), 7.0)];
    for (final (i, (c, r)) in spots.indexed) {
      final s = _part(v, .6 + i * .1, .9 + i * .1, Curves.linear);
      if (s <= 0) continue;
      final k = s < .5 ? Curves.easeOutBack.transform(s / .5) : 1 - .25 * Curves.easeInOut.transform((s - .5) / .5);
      canvas.drawPath(_sparkle(c, r * k), Paint()..color = green.withValues(alpha: i == 1 ? .6 : .85));
    }
  }

  @override
  bool shouldRepaint(_AllClearPainter o) => o.v != v || o.green != green || o.dark != dark;
}

/// Nothing in the list: a tray, and a sheet that drops into it, in the accent.
class EmptyTrayArt extends _Once {
  const EmptyTrayArt({super.key});
  @override
  Duration get length => const Duration(milliseconds: 1100);
  @override
  Size get size => const Size.square(96);
  @override
  CustomPainter painter(BuildContext context, double v) {
    final t = Tokens.of(context);
    return _TrayPainter(v, accent: t.accent, sheet: t.cell, ink: t.label3, dark: t.dark);
  }
}

class _TrayPainter extends CustomPainter {
  _TrayPainter(this.v, {required this.accent, required this.sheet, required this.ink, required this.dark});
  final double v;
  final Color accent, sheet, ink;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 120);
    final tray = _part(v, 0, .35);
    final drop = _part(v, .2, .85, Curves.easeOutBack);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    // The sheet, falling in from above; what has gone into the tray is hidden behind its front.
    if (drop > 0) {
      canvas.save();
      canvas.clipPath(
        Path()
          ..moveTo(0, 0)
          ..lineTo(120, 0)
          ..lineTo(120, 74)
          ..lineTo(80, 74)
          ..lineTo(74, 84)
          ..lineTo(46, 84)
          ..lineTo(40, 74)
          ..lineTo(0, 74)
          ..close(),
      );
      canvas.translate(0, -30 * (1 - drop));
      final a = _part(v, .2, .45);
      final page = RRect.fromLTRBR(38, 22, 82, 84, const Radius.circular(7));
      canvas.drawRRect(page, Paint()..color = sheet.withValues(alpha: a));
      canvas.drawRRect(page, line..color = accent.withValues(alpha: .6 * a));
      final ink2 = Paint()
        ..color = ink.withValues(alpha: a)
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(const Offset(47, 36), const Offset(73, 36), ink2);
      canvas.drawLine(const Offset(47, 46), const Offset(73, 46), ink2);
      canvas.drawLine(const Offset(47, 56), const Offset(64, 56), ink2);
      canvas.restore();
    }
    if (tray > 0) {
      canvas.save();
      canvas.translate(0, 8 * (1 - tray));
      final body = Path()
        ..moveTo(16, 74)
        ..lineTo(40, 74)
        ..lineTo(46, 84)
        ..lineTo(74, 84)
        ..lineTo(80, 74)
        ..lineTo(104, 74)
        ..lineTo(98, 100)
        ..quadraticBezierTo(97, 104, 92, 104)
        ..lineTo(28, 104)
        ..quadraticBezierTo(23, 104, 22, 100)
        ..close();
      canvas.drawPath(body, Paint()..color = accent.withValues(alpha: (dark ? .22 : .14) * tray));
      canvas.drawPath(body, line..color = accent.withValues(alpha: tray));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_TrayPainter o) => o.v != v || o.accent != accent || o.sheet != sheet || o.dark != dark;
}
