/// The introduction on a fresh install (asked 1405/09/17, "like Telegram"): five pages, each a
/// moving picture, a title and a line, swiped or stepped with «بعدی». The last one offers the two
/// ways in: the desktop's QR code (one scan, nothing to type) or the password. Shown once, before
/// the first sign-in (`Prefs.introSeen`); «رد شدن» skips it. Reduced motion: the pictures stand
/// still at their end.
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../state/prefs.dart';
import '../theme/skins.dart' show Backdrop;
import '../theme/tokens.dart';
import 'brand.dart';
import 'scan.dart';
import 'widgets.dart';

class _Slide {
  const _Slide(this.title, this.text, this.art);
  final String title, text;
  final Widget Function(Animation<double> loop, double enter) art;
}

class IntroPage extends StatefulWidget {
  const IntroPage({super.key});
  @override
  State<IntroPage> createState() => _IntroPageState();
}

class _IntroPageState extends State<IntroPage> with TickerProviderStateMixin {
  final _pages = PageController();
  late final _loop = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  /// Each page's own entrance, played when it comes into view.
  late final _enter = List.generate(
    _slides.length,
    (_) => AnimationController(vsync: this, duration: const Duration(milliseconds: 1400)),
  );
  int _page = 0;

  static final _slides = <_Slide>[
    _Slide(
      'Shenavar',
      'ساعت رفتنت، تراز دوره و هر چه باید درست شود؛ از روی ترددهای خودت در سامانه.',
      (loop, enter) => _Welcome(loop: loop, enter: enter),
    ),
    _Slide(
      'کی می‌توانی بروی؟',
      'از ساعت ورودت، زودترین ساعتی را می‌گوید که بی‌کسری می‌روی؛ ساعت ثابت هم حساب است.',
      (loop, enter) => _Ring(enter: enter),
    ),
    _Slide(
      'هر روز، یک رنگ',
      'تقویم می‌گوید کدام روز کامل است، کدام کسری دارد و کدام هنوز تردد نیامده.',
      (loop, enter) => _Grid(enter: enter),
    ),
    _Slide(
      'هیچ چیز خودکار نمی‌رود',
      'درخواست تردد و مرخصی را آماده می‌کند؛ فقط وقتی تو در برگه‌ی ارسال تأیید کنی می‌رود.',
      (loop, enter) => _Send(loop: loop, enter: enter),
    ),
    _Slide(
      'با یک اسکن وارد شو',
      'در شناور رایانه کد QR بساز و با گوشی اسکنش کن. حساب و تنظیماتت با هم می‌آیند.',
      (loop, enter) => _Qr(loop: loop, enter: enter),
    ),
  ];

  @override
  void initState() {
    super.initState();
    _enter[0].forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _loop.stop();
      for (final e in _enter) {
        e.value = 1;
      }
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    _loop.dispose();
    for (final e in _enter) {
      e.dispose();
    }
    super.dispose();
  }

  void _turned(int i) {
    HapticFeedback.selectionClick();
    setState(() => _page = i);
    if (!MediaQuery.disableAnimationsOf(context)) _enter[i].forward(from: 0);
  }

  void _finish() => Prefs.instance.introSeen = true;

  Future<void> _scan() async {
    final r = await openScanner(context);
    if (!mounted) return;
    // Signed in: the root has the tabs. Back with a fallback: the form takes it from here.
    if (r is ScanFallback) LoginHandoff.pending = r;
    _finish();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final pad = MediaQuery.paddingOf(context);
    final last = _page == _slides.length - 1;
    return Backdrop(
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: _slides.length,
            onPageChanged: _turned,
            itemBuilder: (context, i) => AnimatedBuilder(
              animation: Listenable.merge([_pages, _enter[i]]),
              builder: (context, _) {
                // How far this page is from the middle: the picture drifts and fades with it.
                final off = _pages.hasClients && _pages.position.haveDimensions ? (_pages.page ?? 0) - i : 0.0;
                final slide = _slides[i];
                return Padding(
                  // The last slide's foot has two buttons, the others one.
                  padding: EdgeInsets.fromLTRB(
                    28,
                    pad.top + 64,
                    28,
                    pad.bottom + (i == _slides.length - 1 ? 214 : 150),
                  ),
                  child: Column(
                    children: [
                      Expanded(
                        child: Opacity(
                          opacity: (1 - off.abs() * 1.2).clamp(0, 1),
                          child: Transform.translate(
                            offset: Offset(off * 120, 0),
                            child: Center(child: slide.art(_loop, Curves.easeOutCubic.transform(_enter[i].value))),
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      Transform.translate(
                        offset: Offset(off * 40, 0),
                        child: Column(
                          children: [
                            Text(
                              slide.title,
                              textAlign: TextAlign.center,
                              style: Type.body(t, size: 28, w: FontWeight.w800),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              slide.text,
                              textAlign: TextAlign.center,
                              style: Type.body(t, size: 17, c: t.label2).copyWith(height: 1.6),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          PositionedDirectional(
            top: pad.top + 8,
            end: 12,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 250),
              opacity: last ? 0 : 1,
              child: CupertinoButton(
                onPressed: last ? null : _finish,
                child: Text(
                  'رد شدن',
                  style: Type.body(t, w: FontWeight.w600, c: t.tint),
                ),
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: pad.bottom + 22,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _Dots(count: _slides.length, page: _page, color: t.tint, rest: t.label3),
                const SizedBox(height: 22),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(begin: const Offset(0, .2), end: Offset.zero).animate(a),
                      child: c,
                    ),
                  ),
                  child: last
                      ? Column(
                          key: const ValueKey('last'),
                          children: [
                            Btn('ورود با کد QR', primary: true, icon: CupertinoIcons.qrcode_viewfinder, onTap: _scan),
                            const SizedBox(height: 10),
                            Btn('ورود با رمز', onTap: _finish),
                          ],
                        )
                      : Btn(
                          'بعدی',
                          key: const ValueKey('next'),
                          primary: true,
                          onTap: () =>
                              _pages.nextPage(duration: const Duration(milliseconds: 420), curve: Curves.easeOutCubic),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// What the intro's scanner brought back for the form (the desktop didn't answer).
class LoginHandoff {
  LoginHandoff._();
  static ScanFallback? pending;
}

class _Dots extends StatelessWidget {
  const _Dots({required this.count, required this.page, required this.color, required this.rest});
  final int count, page;
  final Color color, rest;
  @override
  Widget build(BuildContext context) => Semantics(
    label: 'صفحه‌ی ${page + 1} از $count',
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == page ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == page ? color : rest.withValues(alpha: .5),
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    ),
  );
}

/// The mark, the hands ticking and the wave flowing, with rings spreading behind it.
class _Welcome extends StatelessWidget {
  const _Welcome({required this.loop, required this.enter});
  final Animation<double> loop;
  final double enter;
  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: loop,
    builder: (context, _) {
      final v = loop.value;
      return SizedBox.square(
        dimension: 260,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (var k = 0; k < 3; k++)
              Builder(
                builder: (context) {
                  final p = (v * 2 + k / 3) % 1;
                  return Container(
                    width: 120 + 140 * p,
                    height: 120 + 140 * p,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: MarkPainter.top.withValues(alpha: (1 - p) * .35 * enter), width: 2),
                    ),
                  );
                },
              ),
            Transform.scale(
              scale: .6 + .4 * Curves.easeOutBack.transform(enter),
              child: Mark(
                size: 132,
                pose: MarkPose(
                  ring: enter,
                  minute: v * 2,
                  hour: v / 6,
                  wave: v * 3,
                  waveDrawn: ((enter - .3) / .7).clamp(0, 1),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// Today's ring filling up to the leave time.
class _Ring extends StatelessWidget {
  const _Ring({required this.enter});
  final double enter;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    // 08:12 in, 17:12 out: the clock counts up as the ring fills.
    final minutes = (8 * 60 + 12 + (9 * 60) * enter).round();
    final hh = (minutes ~/ 60).toString().padLeft(2, '0'), mm = (minutes % 60).toString().padLeft(2, '0');
    return SizedBox.square(
      dimension: 230,
      child: CustomPaint(
        painter: _RingPainter(enter, t.tint, t.fill),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('ساعت رفتن', style: Type.body(t, size: 15, c: t.label2)),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text(
                  _faDigits('$hh:$mm'),
                  style: Type.body(
                    t,
                    size: 40,
                    w: FontWeight.w800,
                  ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _faDigits(String s) => s.replaceAllMapped(RegExp('[0-9]'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]);

class _RingPainter extends CustomPainter {
  _RingPainter(this.v, this.color, this.track);
  final double v;
  final Color color, track;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(12);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 20
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, p..color = track);
    if (v > 0) canvas.drawArc(rect, -math.pi / 2, 2 * math.pi * v, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.v != v || o.color != color;
}

/// A month of dots popping in, each in its status color.
class _Grid extends StatelessWidget {
  const _Grid({required this.enter});
  final double enter;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    // A plausible month: mostly complete, a deficit or two, a leave, a holiday, remote Tuesdays.
    const pattern = 'gggoggytgggpgggggtgoggytggg-gg';
    Color colorOf(String c) => switch (c) {
      'g' => t.green,
      'o' => t.orange,
      'y' => t.yellow,
      't' => t.teal,
      'p' => t.purple,
      _ => t.gray,
    };
    return SizedBox(
      width: 270,
      child: Wrap(
        spacing: 12,
        runSpacing: 12,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < pattern.length; i++)
            Builder(
              builder: (context) {
                final local = ((enter * 1.6 - i / pattern.length) * 3).clamp(0, 1).toDouble();
                final c = colorOf(pattern[i]);
                final dashed = pattern[i] == '-';
                return Transform.scale(
                  scale: Curves.easeOutBack.transform(local),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: dashed ? null : c.withValues(alpha: .18),
                      borderRadius: BorderRadius.circular(13),
                      border: dashed ? Border.all(color: t.gray, width: 1.5) : null,
                    ),
                    alignment: Alignment.center,
                    child: dashed
                        ? null
                        : Container(
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                          ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

/// Requests stacking into the confirm sheet, then the send button pulsing for the user's tap.
class _Send extends StatelessWidget {
  const _Send({required this.loop, required this.enter});
  final Animation<double> loop;
  final double enter;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    const rows = [('ورود دستی', '۰۸:۰۰'), ('خروج دستی', '۱۷:۰۰'), ('مرخصی ساعتی', '۱۵:۰۰ تا ۱۷:۰۰')];
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) {
        final pulse = .5 + .5 * math.sin(loop.value * 2 * math.pi * 3);
        return Container(
          width: 280,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(28), boxShadow: t.glassShadow),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < rows.length; i++)
                Builder(
                  builder: (context) {
                    final local = ((enter * 1.5 - i * .2) * 2).clamp(0, 1).toDouble();
                    return Opacity(
                      opacity: local,
                      child: Transform.translate(
                        offset: Offset(0, 24 * (1 - Curves.easeOutCubic.transform(local))),
                        child: Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Icon(CupertinoIcons.checkmark_circle_fill, size: 22, color: t.green),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(rows[i].$1, style: Type.body(t, size: 16, w: FontWeight.w600)),
                              ),
                              Text(rows[i].$2, style: Type.body(t, size: 15, c: t.label2)),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 6),
              Opacity(
                opacity: ((enter - .6) / .4).clamp(0, 1),
                child: Container(
                  height: 46,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.button,
                    borderRadius: BorderRadius.circular(23),
                    boxShadow: [
                      BoxShadow(
                        color: t.button.withValues(alpha: .25 + .3 * pulse),
                        blurRadius: 10 + 14 * pulse,
                      ),
                    ],
                  ),
                  child: Text(
                    'ارسال با تأیید تو',
                    style: Type.body(t, size: 16, w: FontWeight.w700, c: const Color(0xFFFFFFFF)),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A code on a screen, read by a sweeping line, then a check.
class _Qr extends StatelessWidget {
  const _Qr({required this.loop, required this.enter});
  final Animation<double> loop;
  final double enter;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return AnimatedBuilder(
      animation: loop,
      builder: (context, _) => SizedBox.square(
        dimension: 240,
        child: CustomPaint(painter: _QrPainter(loop.value, enter, t.tint, t.label, t.cell)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.v, this.enter, this.accent, this.ink, this.card);
  final double v, enter;
  final Color accent, ink, card;

  @override
  void paint(Canvas canvas, Size size) {
    final box = (Offset.zero & size).deflate(14);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(30)), Paint()..color = card);
    final n = 21, cell = (box.width - 48) / n;
    final o = box.topLeft + const Offset(24, 24);
    final rnd = math.Random(7);
    final g = Paint()
      ..shader = LinearGradient(
        colors: const [Color(0xFF1A5FC4), Color(0xFF0B7A93)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(Rect.fromLTWH(o.dx, o.dy, cell * n, cell * n));
    bool finder(int x, int y) => (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7);
    bool logo(int x, int y) => x >= 8 && x <= 12 && y >= 8 && y <= 12;
    var k = 0;
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final on = rnd.nextBool();
        if (finder(x, y) || logo(x, y)) continue;
        k++;
        if (!on) continue;
        final appear = ((enter * 1.4 - k / (n * n)) * 4).clamp(0, 1).toDouble();
        if (appear == 0) continue;
        final r = Rect.fromLTWH(o.dx + x * cell, o.dy + y * cell, cell, cell).deflate(cell * (1 - appear) / 2);
        canvas.drawRRect(RRect.fromRectAndRadius(r.inflate(.2), Radius.circular(cell * .46)), g);
      }
    }
    // The three eyes: a ring and a round hub, as on the desktop's code.
    for (final (x, y) in [(0, 0), (n - 7, 0), (0, n - 7)]) {
      final r = Rect.fromLTWH(o.dx + x * cell, o.dy + y * cell, cell * 7, cell * 7);
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.deflate(cell / 2), Radius.circular(cell * 1.6)),
        Paint()
          ..shader = g.shader
          ..style = PaintingStyle.stroke
          ..strokeWidth = cell,
      );
      canvas.drawCircle(r.center, cell * 1.5 * Curves.easeOutBack.transform(enter.clamp(0, 1)), g);
    }
    // The mark in the middle.
    canvas.save();
    final mid = Rect.fromLTWH(o.dx + 8 * cell, o.dy + 8 * cell, cell * 5, cell * 5).deflate(cell * .2);
    canvas.translate(mid.left, mid.top);
    MarkPainter(MarkPose(minute: v * 2, wave: v * 3)).paint(canvas, mid.size);
    canvas.restore();
    // The reading line, then a check once it has passed.
    final p = (v * 3) % 1;
    if (p < .7) {
      final y = box.top + box.height * (p / .7);
      final line = Rect.fromLTWH(box.left + 10, y - 2, box.width - 20, 4);
      canvas.drawRRect(
        RRect.fromRectAndRadius(line.inflate(8), const Radius.circular(10)),
        Paint()
          ..color = accent.withValues(alpha: .3)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(RRect.fromRectAndRadius(line, const Radius.circular(2)), Paint()..color = accent);
    } else {
      final c = box.center;
      final s = Curves.easeOutBack.transform(((p - .7) / .15).clamp(0, 1));
      canvas.drawCircle(c, 34 * s, Paint()..color = accent);
      final check = Path()
        ..moveTo(c.dx - 13 * s, c.dy + 1 * s)
        ..lineTo(c.dx - 4 * s, c.dy + 10 * s)
        ..lineTo(c.dx + 14 * s, c.dy - 9 * s);
      canvas.drawPath(
        check,
        Paint()
          ..color = const Color(0xFFFFFFFF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
    }
  }

  @override
  bool shouldRepaint(_QrPainter o) => o.v != v || o.enter != enter || o.accent != accent;
}
