/// Small pieces of motion the sheets and buttons share: a breathing pulse while something
/// works, a pop when it lands, a burst when everything arrived, a shake when it fails, a figure
/// that counts to its new value and a sheen running along a bar. Each one keeps still under reduced motion (the system's
/// «کاهش حرکت»): the end state shows at once.
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';

bool _still(BuildContext context) => MediaQuery.disableAnimationsOf(context);

/// Breathes (a little larger and fainter, then back) while [on]; still otherwise.
class Pulse extends StatefulWidget {
  const Pulse({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<Pulse> createState() => _PulseState();
}

class _PulseState extends State<Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  void _sync() {
    if (widget.on && !_still(context)) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.animateTo(0, duration: const Duration(milliseconds: 200));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Pulse old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (context, child) {
      final v = Curves.easeInOut.transform(_c.value);
      return Opacity(
        opacity: 1 - v * .35,
        child: Transform.scale(scale: 1 + v * .12, child: child),
      );
    },
    child: widget.child,
  );
}

/// Comes in from small with a slight overshoot, the first time it is built (give it a new key to
/// pop again).
class PopIn extends StatelessWidget {
  const PopIn({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;
  @override
  Widget build(BuildContext context) {
    if (_still(context)) return child;
    final total = delay + const Duration(milliseconds: 460);
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutBack),
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.scale(scale: .4 + .6 * v, child: child),
      ),
      child: child,
    );
  }
}

/// Shakes sideways once, the first time it is built: something didn't go.
class Shake extends StatelessWidget {
  const Shake({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    if (_still(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      builder: (context, v, child) =>
          Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 4 * (1 - v), 0), child: child),
      child: child,
    );
  }
}

/// A number that counts from [from] to [to] (say a balance, before and after), drawn by [text].
/// A new [to] counts on from where it stood.
class CountTo extends StatelessWidget {
  const CountTo({super.key, required this.from, required this.to, required this.text, this.style});
  final int from, to;
  final String Function(int) text;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    if (_still(context)) return Text(text(to), style: style);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: from.toDouble(), end: to.toDouble()),
      duration: Duration(milliseconds: math.min(1100, 380 + (to - from).abs() * 3)),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => Text(text(v.round()), style: style),
    );
  }
}

/// A ring of small dots flying out of [child] once, when [on] turns true (every request arrived).
class Burst extends StatefulWidget {
  const Burst({super.key, required this.on, required this.color, required this.child});
  final bool on;
  final Color color;
  final Widget child;
  @override
  State<Burst> createState() => _BurstState();
}

class _BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 720));

  @override
  void didUpdateWidget(Burst old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on && !_still(context)) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    alignment: Alignment.center,
    children: [
      widget.child,
      Positioned.fill(
        child: IgnorePointer(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => CustomPaint(painter: _BurstPainter(_c.value, widget.color)),
          ),
        ),
      ),
    ],
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (v <= 0 || v >= 1) return;
    final c = size.center(Offset.zero);
    final out = Curves.easeOutCubic.transform(v);
    final from = size.shortestSide / 2;
    for (var i = 0; i < 10; i++) {
      final a = 2 * math.pi * i / 10 + (i.isOdd ? .2 : 0);
      final d = from + out * (i.isOdd ? 16 : 24);
      canvas.drawCircle(
        c + Offset(math.cos(a) * d, math.sin(a) * d),
        (i.isOdd ? 2.2 : 3) * (1 - v * .7),
        Paint()..color = color.withValues(alpha: 1 - v),
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter o) => o.v != v || o.color != color;
}

/// A light band running along [child] (a progress bar) while [on].
class Sheen extends StatefulWidget {
  const Sheen({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  State<Sheen> createState() => _SheenState();
}

class _SheenState extends State<Sheen> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));

  void _sync() {
    if (widget.on && !_still(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(Sheen old) {
    super.didUpdateWidget(old);
    if (old.on != widget.on) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      widget.child,
      if (widget.on && !_still(context))
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) => DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment(-1.6 + _c.value * 3.2, 0),
                  end: Alignment(-0.6 + _c.value * 3.2, 0),
                  colors: const [Color(0x00FFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
