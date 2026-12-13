/// Birthdays (the desktop's `party`, 1405/08/30): the user's own is a celebration (confetti
/// thrown from the lower corners then falling, a cake whose candles are the age's digits, «فوت کن»
/// blowing them out into a second wave); a colleague's is a card with a ready greeting per colleague
/// and «کپی پیام», to paste wherever they chat (Shenavar can't message anyone). Each opens by itself
/// once a day (while its switch is on); Today's line opens it again. Party colors are decoration,
/// never a status; under reduced motion the confetti stays away and the cake stands still.
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// Off in the screen tests: "shown today" is a file in the system's temp folder there, so whether the
/// card covered the first screen depended on what an earlier run had left.
@visibleForTesting
bool partyOpensByItself = true;

/// Opens what is due today by itself, once a day each: the user's own celebration first.
Future<void> partyIfDue(BuildContext context) async {
  if (!partyOpensByItself) return;
  final s = AppScope.read(context);
  final p = s.profile, st = s.status, today = s.today;
  if (p == null || st == null || today == null) return;
  final day = today.date;
  final shown = await _Shown.load();
  if (!context.mounted) return;
  if (p.birthdayToday && st.notifyOwnBirthday && shown['own'] != day) {
    await _Shown.mark('own', day);
    if (context.mounted) await showOwnBirthday(context);
  }
  if (!context.mounted) return;
  if (p.birthdaysToday.isNotEmpty && st.birthdayPopup && shown['colleagues'] != day) {
    await _Shown.mark('colleagues', day);
    if (context.mounted) await showColleagues(context);
  }
}

class _Shown {
  static Future<File> get _file async => File('${(await Store.appDir()).path}/shenavar-party.json');
  static Future<Map<String, dynamic>> load() async {
    try {
      return jsonDecode(await (await _file).readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  static Future<void> mark(String key, String day) async {
    final m = await load();
    m[key] = day;
    try {
      await (await _file).writeAsString(jsonEncode(m));
    } catch (_) {}
  }
}

/// The user's own birthday: a full-screen celebration.
Future<void> showOwnBirthday(BuildContext context) {
  final s = AppScope.read(context);
  return Navigator.of(context, rootNavigator: true).push(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: true,
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, a, _) => AppScope(store: s, child: const _Celebration()),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );
}

class _Celebration extends StatefulWidget {
  const _Celebration();
  @override
  State<_Celebration> createState() => _CelebrationState();
}

class _CelebrationState extends State<_Celebration> with TickerProviderStateMixin {
  late final _sky = AnimationController(vsync: this, duration: const Duration(seconds: 7))..forward();
  late final _flame = AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
    ..repeat(reverse: true);
  bool _blown = false;
  int _wave = 0;

  @override
  void dispose() {
    _sky.dispose();
    _flame.dispose();
    super.dispose();
  }

  void _blow() {
    if (_blown) return;
    HapticFeedback.heavyImpact();
    setState(() {
      _blown = true;
      _wave++;
    });
    _sky.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final p = s.profile;
    final name = (s.status?.fullName ?? '').split(' ').first;
    final age = p?.turns;
    final still = MediaQuery.disableAnimationsOf(context);
    final words = ['تولدت', 'مبارک', if (name.isNotEmpty) name, '🎉'];
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: ColoredBox(color: const Color(0xFF000000).withValues(alpha: .55)),
          ),
        ),
        if (!still)
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _sky,
                builder: (context, _) => CustomPaint(painter: _Confetti(_sky.value, seed: _wave)),
              ),
            ),
          ),
        Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .8, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (context, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
                decoration: BoxDecoration(
                  color: t.cell,
                  borderRadius: BorderRadius.circular(32),
                  boxShadow: [BoxShadow(color: t.accent.withValues(alpha: .35), blurRadius: 60)],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: _blow,
                      child: SizedBox(
                        width: 180,
                        height: 150,
                        child: AnimatedBuilder(
                          animation: _flame,
                          builder: (context, _) => CustomPaint(
                            painter: _Cake(
                              digits: age == null ? '۱' : fa(age),
                              flame: still ? .5 : _flame.value,
                              blown: _blown,
                              t: t,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 8,
                      children: [
                        for (var i = 0; i < words.length; i++)
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: 1),
                            duration: Duration(milliseconds: 500 + i * 220),
                            curve: Interval(i * .18, 1, curve: Curves.easeOutBack),
                            builder: (context, v, child) => Opacity(
                              opacity: v.clamp(0, 1),
                              child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child),
                            ),
                            child: Text(words[i], style: Type.body(t, size: 30, w: FontWeight.w800)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      age == null
                          ? 'سالی پر از سلامتی و شادی.'
                          : '${fa(age)} سالگی‌ات مبارک؛ سالی پر از سلامتی و شادی.',
                      textAlign: TextAlign.center,
                      style: Type.sub(t),
                    ),
                    const SizedBox(height: 18),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 260),
                      child: _blown
                          ? Btn('ممنون!', key: const ValueKey('ok'), onTap: () => Navigator.of(context).pop())
                          : Btn(
                              'فوت کن',
                              key: const ValueKey('blow'),
                              primary: true,
                              icon: CupertinoIcons.wind,
                              onTap: _blow,
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Confetti: pieces thrown up from the two lower corners, then falling and turning.
class _Confetti extends CustomPainter {
  _Confetti(this.v, {required this.seed});
  final double v;
  final int seed;

  static const _colors = [
    Color(0xFFFF375F),
    Color(0xFFFFD60A),
    Color(0xFF30D158),
    Color(0xFF0A84FF),
    Color(0xFFBF5AF2),
    Color(0xFFFF9F0A),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed * 7919 + 13);
    for (var i = 0; i < 90; i++) {
      final left = i.isEven;
      final angle = (left ? -1 : 1) * (math.pi / 2 - .25 - r.nextDouble() * .7);
      final speed = size.height * (1.0 + r.nextDouble() * .5);
      final delay = r.nextDouble() * .15;
      final tt = ((v - delay) / (1 - delay)).clamp(0.0, 1.0) * 3.2;
      if (tt <= 0) continue;
      final x0 = left ? 0.0 : size.width;
      final y0 = size.height;
      final x = x0 + math.sin(angle) * speed * tt * .55 + math.sin(tt * 4 + i) * 12;
      final y = y0 - math.cos(angle) * speed * tt + .5 * size.height * .9 * tt * tt;
      if (y > size.height + 20) continue;
      final paint = Paint()..color = _colors[i % _colors.length].withValues(alpha: (1 - v * .6).clamp(0, 1));
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(tt * (3 + i % 5));
      canvas.scale(1, math.cos(tt * 6 + i).abs() * .8 + .2);
      if (i % 3 == 0) {
        canvas.drawCircle(Offset.zero, 4, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(-5, -3, 10, 6), const Radius.circular(1.5)),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Confetti o) => o.v != v || o.seed != seed;
}

/// A two-tier cake whose candles are the age's digits; out once blown, with a curl of smoke.
class _Cake extends CustomPainter {
  _Cake({required this.digits, required this.flame, required this.blown, required this.t});
  final String digits;
  final double flame;
  final bool blown;
  final Tokens t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final base = Paint()..color = const Color(0xFFF4C7A1);
    final cream = Paint()..color = const Color(0xFFFFF4EC);
    final berry = Paint()..color = const Color(0xFFFF375F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .1, h * .62, w * .8, h * .34), const Radius.circular(14)),
      base,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(w * .22, h * .42, w * .56, h * .24), const Radius.circular(12)),
      base,
    );
    for (final (y, x0, x1) in [(h * .62, w * .1, w * .9), (h * .42, w * .22, w * .78)]) {
      final path = Path()..moveTo(x0, y + 6);
      const n = 7;
      for (var i = 0; i <= n; i++) {
        final x = x0 + (x1 - x0) * i / n;
        path.quadraticBezierTo(x - (x1 - x0) / n / 2, y + 16, x, y + 6);
      }
      path
        ..lineTo(x1, y)
        ..lineTo(x0, y)
        ..close();
      canvas.drawPath(path, cream);
    }
    for (var i = 0; i < 5; i++) {
      canvas.drawCircle(Offset(w * (.18 + i * .16), h * .8), 4, berry);
    }
    // The candles: one per digit, the digit drawn on it.
    final n = digits.length;
    for (var i = 0; i < n; i++) {
      final cx = w / 2 + (i - (n - 1) / 2) * 30;
      final candle = Rect.fromCenter(center: Offset(cx, h * .3), width: 22, height: 30);
      canvas.drawRRect(RRect.fromRectAndRadius(candle, const Radius.circular(5)), Paint()..color = t.accent);
      final tp = TextPainter(
        text: TextSpan(
          text: digits[i],
          style: const TextStyle(
            fontFamily: Type.family,
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: Color(0xFFFFFFFF),
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      tp.paint(canvas, Offset(cx - tp.width / 2, h * .3 - tp.height / 2));
      final wickTop = Offset(cx, h * .3 - 19);
      canvas.drawLine(
        Offset(cx, h * .3 - 15),
        wickTop,
        Paint()
          ..color = const Color(0xFF3A3A3C)
          ..strokeWidth = 2,
      );
      if (!blown) {
        final fh = 14 + flame * 4;
        final flamePath = Path()
          ..moveTo(cx, wickTop.dy - fh)
          ..quadraticBezierTo(cx + 7, wickTop.dy - fh * .3, cx, wickTop.dy)
          ..quadraticBezierTo(cx - 7, wickTop.dy - fh * .3, cx, wickTop.dy - fh)
          ..close();
        canvas.drawCircle(
          Offset(cx, wickTop.dy - fh * .45),
          12,
          Paint()..color = const Color(0xFFFFD60A).withValues(alpha: .25 + flame * .15),
        );
        canvas.drawPath(flamePath, Paint()..color = const Color(0xFFFF9F0A));
      } else {
        final smoke = Path()..moveTo(cx, wickTop.dy);
        for (var k = 1; k <= 4; k++) {
          smoke.quadraticBezierTo(cx + (k.isEven ? 6 : -6), wickTop.dy - k * 7 + 3, cx, wickTop.dy - k * 7);
        }
        canvas.drawPath(
          smoke,
          Paint()
            ..color = t.label3.withValues(alpha: .6)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Cake o) => o.flame != flame || o.blown != blown || o.digits != digits;
}

/// Colleagues' birthdays: a greeting each, ready to copy.
Future<void> showColleagues(BuildContext context) =>
    showSheet<void>(context, (context, controller) => _Colleagues(controller: controller));

class _Colleagues extends StatefulWidget {
  const _Colleagues({required this.controller});
  final ScrollController controller;
  @override
  State<_Colleagues> createState() => _ColleaguesState();
}

class _ColleaguesState extends State<_Colleagues> {
  String? _copied;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final me = s.status?.fullName ?? '';
    final names = s.profile?.birthdaysToday ?? const [];
    String greeting(String n) =>
        'تولدت مبارک $n عزیز! 🎂\nسالی پر از سلامتی، شادی و موفقیت برایت آرزو می‌کنم.${me.isEmpty ? '' : '\n$me'}';
    return SheetFrame(
      title: names.length == 1 ? 'تولد همکارت' : 'تولد همکارانت',
      controller: widget.controller,
      children: [
        const Center(child: Text('🎂', style: TextStyle(fontSize: 56))),
        Text(
          'شناور نمی‌تواند پیام بفرستد؛ پیام را کپی کن و هرجا که با هم حرف می‌زنید بفرست.',
          textAlign: TextAlign.center,
          style: Type.note(t),
        ),
        for (final n in names)
          Group(
            sheet: true,
            children: [
              GRow(
                dense: true,
                leading: Text(n, style: Type.body(t, w: FontWeight.w700)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: Text(greeting(n), style: Type.body(t, size: 15, c: t.label2)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: Btn(
                    _copied == n ? 'کپی شد' : 'کپی پیام',
                    key: ValueKey(_copied == n),
                    small: true,
                    icon: _copied == n ? CupertinoIcons.checkmark_alt : CupertinoIcons.doc_on_doc,
                    onTap: () async {
                      await Clipboard.setData(ClipboardData(text: greeting(n)));
                      HapticFeedback.lightImpact();
                      if (mounted) setState(() => _copied = n);
                    },
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
