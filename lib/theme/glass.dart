/// Liquid Glass, as the artboards draw it (`.glass`: a 20 px blur at 180% saturation, a
/// translucent fill, a white hairline, an inner top highlight and a soft shadow), plus what makes
/// it feel alive on a phone: a specular rim that catches light from above, controls that swell
/// and brighten under the finger, and a tab bar whose lens slides on a spring and stretches as it
/// moves. Drawn by Flutter's own engine: no platform view, no web view.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../state/prefs.dart';
import 'tokens.dart';

/// Saturation as a color matrix (the CSS `saturate()` the artboards use).
List<double> _saturate(double s) {
  const r = 0.2126, g = 0.7152, b = 0.0722;
  return [
    r + (1 - r) * s, g - g * s, b - b * s, 0, 0, //
    r - r * s, g + (1 - g) * s, b - b * s, 0, 0, //
    r - r * s, g - g * s, b + (1 - b) * s, 0, 0, //
    0, 0, 0, 1, 0,
  ];
}

/// The glass filter: the backdrop blurred, then its colors lifted.
ui.ImageFilter glassFilter({double blur = 20, double saturation = 1.8}) => ui.ImageFilter.compose(
  outer: ui.ColorFilter.matrix(_saturate(saturation)),
  inner: ui.ImageFilter.blur(sigmaX: blur / 2, sigmaY: blur / 2, tileMode: TileMode.mirror),
);

/// A piece of glass in any rounded shape. [glow] (0–1) brightens it, as a press does.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius = 22,
    this.padding,
    this.tint,
    this.glow = 0,
    this.blur = 20,
    this.shadow = true,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry? padding;

  /// A fill other than the theme's glass (a sheet, a tinted control).
  final Color? tint;
  final double glow;
  final double blur;
  final bool shadow;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final shape = BorderRadius.circular(t.r(radius));
    // «شیشه‌ی سبک»: no blur, a fill solid enough to read over anything.
    final lite = PrefsScope.of(context).on(Exp.liteGlass);
    final base = tint ?? t.glass;
    final fill = Color.lerp(
      lite ? Color.alphaBlend(base.withValues(alpha: math.min(1, base.a + .35)), t.bg) : base,
      t.dark ? const Color(0x55FFFFFF) : const Color(0xE6FFFFFF),
      glow * .35,
    )!;
    final face = CustomPaint(
      foregroundPainter: _Rim(radius: t.r(radius), hi: t.hi, border: t.glassBorder, glow: glow),
      child: Container(
        padding: padding,
        decoration: BoxDecoration(borderRadius: shape, color: fill),
        child: child,
      ),
    );
    // Every piece of glass in a screen shares one capture of what is behind it (the shell's
    // BackdropGroup), so the engine reads the backdrop once, not once per piece.
    final filter = glassFilter(blur: blur);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: shape,
        boxShadow: shadow ? [BoxShadow(color: t.glassRing, spreadRadius: .5), ...t.glassShadow] : null,
      ),
      child: ClipRRect(
        borderRadius: shape,
        child: lite
            ? face
            : BackdropGroup.of(context) != null
            ? BackdropFilter.grouped(filter: filter, child: face)
            : BackdropFilter(filter: filter, child: face),
      ),
    );
  }
}

/// The edge of the glass: a hairline all round, brighter along the top where the light falls,
/// and a faint second light along the bottom, as thick glass shows.
class _Rim extends CustomPainter {
  _Rim({required this.radius, required this.hi, required this.border, required this.glow});
  final double radius, glow;
  final Color hi, border;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)).deflate(.5);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = border.withValues(alpha: border.a * (.55 + glow * .45)),
    );
    final top = math.min(size.height, radius * 1.6);
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..shader = ui.Gradient.linear(Offset.zero, Offset(0, top), [
          hi.withValues(alpha: math.min(1, hi.a * (1 + glow))),
          hi.withValues(alpha: 0),
        ]),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8
        ..shader = ui.Gradient.linear(Offset(0, size.height), Offset(0, size.height - top * .6), [
          hi.withValues(alpha: hi.a * .35),
          hi.withValues(alpha: 0),
        ]),
    );
  }

  @override
  bool shouldRepaint(_Rim o) => o.glow != glow || o.hi != hi || o.border != border;
}

/// Something pressable that swells a little and lights up under the finger, then springs back.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.builder,
    this.onTap,
    this.onLongPress,
    this.scale = .94,
    this.haptic = true,
    this.semantics,
  });

  final Widget Function(BuildContext context, double press) builder;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final String? semantics;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> with SingleTickerProviderStateMixin {
  late final _c = AnimationController.unbounded(vsync: this);

  void _to(double v) {
    _c.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 520, damping: 26), _c.value, v, _c.velocity),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null || widget.onLongPress != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.semantics,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => _to(1) : null,
        onTapCancel: () => _to(0),
        onTapUp: enabled ? (_) => _to(0) : null,
        onTap: widget.onTap == null
            ? null
            : () {
                if (widget.haptic) HapticFeedback.selectionClick();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                _to(0);
                widget.onLongPress!();
              },
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final p = _c.value.clamp(-.2, 1.2);
            return Transform.scale(
              scale: 1 - (1 - widget.scale) * p,
              child: widget.builder(context, p.clamp(0, 1).toDouble()),
            );
          },
        ),
      ),
    );
  }
}

/// The artboards' `.gb`: a 44 pt glass circle with an icon or two letters.
class GlassButton extends StatelessWidget {
  const GlassButton({super.key, required this.child, required this.label, this.onTap, this.size = 44});
  final Widget child;
  final String label;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Pressable(
      onTap: onTap,
      semantics: label,
      scale: .9,
      builder: (context, p) => SizedBox.square(
        dimension: size,
        child: Glass(
          radius: size / 2,
          glow: p,
          child: Center(
            child: IconTheme(
              data: IconThemeData(color: t.label, size: 20),
              child: DefaultTextStyle(
                style: Type.body(t, size: 15, w: FontWeight.w700),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The artboards' `.gcap`: glass items side by side in one 44 pt capsule.
class GlassCapsule extends StatelessWidget {
  const GlassCapsule({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Glass(
      radius: 22,
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(mainAxisSize: MainAxisSize.min, children: children),
    ),
  );
}

/// One item of a [GlassCapsule] (`.gi`).
class GlassItem extends StatelessWidget {
  const GlassItem({super.key, required this.child, required this.label, this.onTap});
  final Widget child;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Pressable(
      onTap: onTap,
      semantics: label,
      scale: .88,
      builder: (context, p) => Container(
        constraints: const BoxConstraints(minWidth: 40),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: t.lens.withValues(alpha: t.lens.a * p * 1.6),
        ),
        alignment: Alignment.center,
        child: IconTheme(
          data: IconThemeData(color: t.label, size: 18),
          child: DefaultTextStyle(
            style: Type.body(t, size: 15, w: FontWeight.w600),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// The artboards' `.gtint`: the accent capsule («ثبت سریع»), lit from inside.
class TintButton extends StatelessWidget {
  const TintButton({super.key, required this.label, this.icon, this.onTap, this.compact = false, this.busy = false});
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;

  /// Working on it: the icon breathes (a spinner under reduced motion) and the label changes in place.
  final bool busy;

  /// Only the icon, in a 44 circle (the label is still its name for a screen reader), where a
  /// header has no room for the words.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Pressable(
      onTap: onTap,
      semantics: label,
      builder: (context, p) => AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        height: 44,
        width: compact && icon != null ? 44 : null,
        padding: EdgeInsets.symmetric(horizontal: compact && icon != null ? 0 : 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.r(22)),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(t.button, const Color(0xFFFFFFFF), .14 + p * .1)!, t.button],
          ),
          boxShadow: [
            BoxShadow(
              color: t.button.withValues(alpha: .3 + p * .15),
              blurRadius: 20,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(t.r(22)),
          border: const Border(top: BorderSide(color: Color(0x4DFFFFFF))),
        ),
        child: compact && icon != null
            ? _BusyIcon(icon: icon!, size: 19, color: t.onButton, busy: busy)
            : AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (icon != null) ...[
                      _BusyIcon(icon: icon!, size: 17, color: t.onButton, busy: busy),
                      const SizedBox(width: 6),
                    ],
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: SlideTransition(
                          position: Tween(begin: const Offset(0, .4), end: Offset.zero).animate(a),
                          child: child,
                        ),
                      ),
                      child: Text(
                        label,
                        key: ValueKey(label),
                        style: Type.body(t, size: 15, w: FontWeight.w700, c: t.onButton),
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

/// A button's icon that breathes while its work runs (a spinner instead under reduced motion).
class _BusyIcon extends StatefulWidget {
  const _BusyIcon({required this.icon, required this.size, required this.color, required this.busy});
  final IconData icon;
  final double size;
  final Color color;
  final bool busy;
  @override
  State<_BusyIcon> createState() => _BusyIconState();
}

class _BusyIconState extends State<_BusyIcon> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  void _sync() {
    if (widget.busy && !MediaQuery.disableAnimationsOf(context)) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.animateTo(0, duration: const Duration(milliseconds: 180));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_BusyIcon old) {
    super.didUpdateWidget(old);
    if (old.busy != widget.busy) _sync();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.busy && MediaQuery.disableAnimationsOf(context)) {
      return SizedBox.square(
        dimension: widget.size,
        child: CupertinoActivityIndicator(radius: widget.size / 2.6, color: widget.color),
      );
    }
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final v = Curves.easeInOut.transform(_c.value);
        return Opacity(
          opacity: 1 - v * .45,
          child: Transform.rotate(
            angle: (v - .5) * .5 * _c.value,
            child: Transform.scale(scale: 1 + v * .22, child: child),
          ),
        );
      },
      child: Icon(widget.icon, size: widget.size, color: widget.color),
    );
  }
}

/// Content scrolling under the floating controls softens instead of colliding with them: one
/// light blur under a fade toward the page's color (the artboards' `.edge-b`). It was four blurs
/// stacked in steps; one pass, shared with the screen's other glass, costs a fraction.
class EdgeBlur extends StatelessWidget {
  const EdgeBlur({super.key, this.top = false, this.height = 120});
  final bool top;
  final double height;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final lite = PrefsScope.of(context).on(Exp.liteGlass);
    final fade = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: top ? Alignment.bottomCenter : Alignment.topCenter,
          end: top ? Alignment.topCenter : Alignment.bottomCenter,
          colors: [
            t.bg.withValues(alpha: 0),
            t.bg.withValues(alpha: lite ? .9 : .6),
          ],
        ),
      ),
      child: const SizedBox.expand(),
    );
    final filter = ui.ImageFilter.blur(sigmaX: 3, sigmaY: 3, tileMode: TileMode.mirror);
    return IgnorePointer(
      child: SizedBox(
        height: height,
        child: lite
            ? fade
            : ClipRect(
                child: BackdropGroup.of(context) != null
                    ? BackdropFilter.grouped(filter: filter, child: fade)
                    : BackdropFilter(filter: filter, child: fade),
              ),
      ),
    );
  }
}

class TabSpec {
  const TabSpec(
    this.label,
    this.icon, {
    this.activeIcon,
    this.badge,
    this.badgeColor,
    this.badgeTextColor,
    this.badgeNote = 'مورد',
  });
  final String label;
  final IconData icon;

  /// The filled form shown while the tab is selected.
  final IconData? activeIcon;
  final int? badge;

  /// The badge's color: red (problems) unless given (the queue's count is the accent: waiting work,
  /// not a problem).
  final Color? badgeColor;

  /// The figures' color: white unless given (dark on the problems' yellow, 1405/09/25).
  final Color? badgeTextColor;

  /// What the count counts, for VoiceOver («۲ مورد», «۲ درخواست در صف»).
  final String badgeNote;
}

/// The floating tab bar in iOS 26's Liquid Glass (asked 1405/09/17: "the navigation bar is not
/// liquid design"): a clear capsule with a thick-glass rim (a bright edge where the light falls,
/// the inside brighter near the edge), the selected tab in a soft lens, and under the finger the
/// lens lifts out of the bar as a droplet that magnifies what is under it, follows the finger
/// across the tabs, stretches with its speed and settles on a spring.
///
/// The finger decides: the tab under it when it lifts is chosen, however it moved on the way (a
/// tap that slid a little used to be read as a short drag and dropped).
class GlassTabBar extends StatefulWidget {
  const GlassTabBar({super.key, required this.tabs, required this.index, required this.onSelect});
  final List<TabSpec> tabs;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  State<GlassTabBar> createState() => _GlassTabBarState();
}

class _GlassTabBarState extends State<GlassTabBar> with TickerProviderStateMixin {
  late final _pos = AnimationController.unbounded(vsync: this, value: widget.index.toDouble());

  /// 0 resting in the bar, 1 lifted out as a droplet under the finger.
  late final _lift = AnimationController.unbounded(vsync: this);
  bool _down = false;
  bool _dragging = false;
  double _startX = 0;
  int _hover = -1;

  static const _glideSpring = SpringDescription(mass: 1, stiffness: 420, damping: 27);
  static const _liftSpring = SpringDescription(mass: 1, stiffness: 520, damping: 22);
  static const _height = 62.0;

  @override
  void didUpdateWidget(GlassTabBar old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index && !_down) _glide(widget.index);
  }

  void _glide(int to) => _pos.animateWith(SpringSimulation(_glideSpring, _pos.value, to.toDouble(), _pos.velocity));
  void _lifted(bool up) => _lift.animateWith(SpringSimulation(_liftSpring, _lift.value, up ? 1 : 0, _lift.velocity));

  @override
  void dispose() {
    _pos.dispose();
    _lift.dispose();
    super.dispose();
  }

  /// The tab position (0 = first, on the right in RTL) of a point on the bar.
  double _at(double dx, double width) {
    final n = widget.tabs.length;
    final w = width / n;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final p = (rtl ? width - dx : dx) / w - .5;
    return p.clamp(0, n - 1).toDouble();
  }

  void _onDown(PointerDownEvent e, double width) {
    _down = true;
    _dragging = false;
    _startX = e.localPosition.dx;
    final at = _at(e.localPosition.dx, width).round();
    _hover = at;
    _lifted(true);
    _glide(at);
  }

  void _onMove(PointerMoveEvent e, double width) {
    if (!_down) return;
    if (!_dragging && (e.localPosition.dx - _startX).abs() > 6) _dragging = true;
    if (!_dragging) return;
    _pos.value = _at(e.localPosition.dx, width);
    final at = _pos.value.round();
    if (at != _hover) {
      _hover = at;
      HapticFeedback.selectionClick();
    }
  }

  void _onUp(PointerUpEvent e, double width) {
    if (!_down) return;
    _down = false;
    _dragging = false;
    final at = _at(e.localPosition.dx, width).round();
    _lifted(false);
    _glide(at);
    if (at != widget.index) HapticFeedback.selectionClick();
    // The tab already shown is reported too: tapped again, its page goes back to the top.
    widget.onSelect(at);
  }

  void _onCancel() {
    _down = false;
    _dragging = false;
    _lifted(false);
    _glide(widget.index);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final n = widget.tabs.length;
    return LayoutBuilder(
      builder: (context, box) {
        final width = box.maxWidth;
        final inner = width - 8;
        final w = inner / n;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _onDown(e, width),
          onPointerMove: (e) => _onMove(e, width),
          onPointerUp: (e) => _onUp(e, width),
          onPointerCancel: (_) => _onCancel(),
          child: SizedBox(
            height: _height,
            child: AnimatedBuilder(
              animation: Listenable.merge([_pos, _lift]),
              builder: (context, _) {
                final v = _pos.value;
                final lift = _lift.value;
                final speed = _pos.velocity.abs();
                final double stretch = 1 + math.min(speed * .05, .42);
                final squash = 1 - (stretch - 1) * .3;
                final rtl = Directionality.of(context) == TextDirection.rtl;
                // The lens's center on the bar, from the left edge.
                final cx = 4 + (rtl ? inner - (v + .5) * w : (v + .5) * w);
                final restW = w, restH = _height - 8;
                final lensW = (restW + 18 * lift) * stretch;
                final lensH = (restH + 16 * lift) * squash;
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: _LiquidBar(
                        t: t,
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Stack(
                            children: [
                              // The resting lens, inside the bar under the icons.
                              Positioned(
                                left: cx - 4 - lensW / 2,
                                top: (restH - lensH) / 2,
                                width: lensW,
                                height: lensH,
                                child: Opacity(
                                  opacity: (1 - lift).clamp(0, 1).toDouble(),
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: t.lens,
                                      borderRadius: BorderRadius.circular(lensH / 2),
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (var i = 0; i < n; i++)
                                    Expanded(
                                      child: _TabItem(
                                        spec: widget.tabs[i],
                                        on: (v - i).abs() < .5,
                                        near: (1 - (v - i).abs()).clamp(0, 1).toDouble(),
                                        lift: lift.clamp(0, 1).toDouble(),
                                        t: t,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    // The droplet: lifted out of the bar, magnifying the icons under it.
                    if (lift > .02)
                      Positioned(
                        left: cx - lensW / 2,
                        top: _height / 2 - lensH / 2,
                        width: lensW,
                        height: lensH,
                        child: IgnorePointer(
                          child: _Droplet(t: t, lift: lift.clamp(0, 1.2).toDouble()),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

/// The bar's capsule: clearer than the other glass (Liquid Glass lets more through), with a
/// thick rim: the inside brightens toward the edge and a specular light runs along the top-left
/// and, fainter, the bottom-right, as on a lens.
class _LiquidBar extends StatelessWidget {
  const _LiquidBar({required this.t, required this.child});
  final Tokens t;
  final Widget child;

  @override
  Widget build(BuildContext context) => Glass(
    radius: _GlassTabBarState._height / 2,
    blur: 16,
    // Clearer than the other glass; a skin's own glass, a little clearer, under a skin.
    tint: t.skin == 'default'
        ? (t.dark ? const Color(0x2E1C1C1E) : const Color(0x8CFFFFFF))
        : t.glass.withValues(alpha: t.glass.a * .85),
    child: CustomPaint(
      foregroundPainter: _Liquid(dark: t.dark, radius: t.r(_GlassTabBarState._height / 2)),
      child: child,
    ),
  );
}

class _Liquid extends CustomPainter {
  _Liquid({required this.dark, required this.radius, this.strength = 1});
  final bool dark;
  final double radius, strength;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(math.min(radius, size.height / 2)));
    // Thickness: a soft band inside the edge, lighter than the middle.
    canvas.save();
    canvas.clipRRect(r);
    canvas.drawRRect(
      r.deflate(3),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4)
        ..color = const Color(0xFFFFFFFF).withValues(alpha: (dark ? .07 : .22) * strength),
    );
    canvas.restore();
    // The specular rim: bright at the top-left, a fainter echo at the bottom-right.
    final c = size.center(Offset.zero);
    canvas.drawRRect(
      r.deflate(.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        // Angles run clockwise from the right: the top-left is at .625, the bottom-right at .125.
        ..shader = ui.Gradient.sweep(
          c,
          [
            const Color(0x00FFFFFF),
            const Color(0xFFFFFFFF).withValues(alpha: (dark ? .25 : .5) * strength),
            const Color(0x00FFFFFF),
            const Color(0x00FFFFFF),
            const Color(0xFFFFFFFF).withValues(alpha: math.min(1, (dark ? .6 : .95) * strength)),
            const Color(0x00FFFFFF),
            const Color(0x00FFFFFF),
          ],
          const [0, .125, .28, .47, .625, .78, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_Liquid o) => o.dark != dark || o.strength != strength || o.radius != radius;
}

/// The lifted lens: a clear droplet over the bar that magnifies what is under it (the engine's
/// magnifier: the backdrop scaled about the droplet's center), with a rim of light and a shadow.
class _Droplet extends StatelessWidget {
  const _Droplet({required this.t, required this.lift});
  final Tokens t;
  final double lift;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return RawMagnifier(
          size: size,
          magnificationScale: 1 + .22 * lift,
          decoration: MagnifierDecoration(
            shape: const StadiumBorder(),
            shadows: [
              BoxShadow(
                color: const Color(0x33000000).withValues(alpha: .2 * lift),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: CustomPaint(
            size: size,
            painter: _Liquid(dark: t.dark, radius: size.height / 2, strength: 1.2),
            child: DecoratedBox(
              decoration: ShapeDecoration(
                shape: const StadiumBorder(),
                color: const Color(0xFFFFFFFF).withValues(alpha: t.dark ? .06 : .18),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TabItem extends StatefulWidget {
  const _TabItem({required this.spec, required this.on, required this.near, required this.lift, required this.t});
  final TabSpec spec;
  final bool on;

  /// How close the lens is (1 over this tab), to tint it as the lens passes.
  final double near;

  /// How far the lens is lifted out of the bar (1 while the finger drags it).
  final double lift;
  final Tokens t;

  @override
  State<_TabItem> createState() => _TabItemState();
}

/// The icons move with the finger (asked 1405/09/21: "add animations everywhere, include icons I move
/// and drag them"): under the lifted lens an icon grows and rises toward it, and the tab picked gives
/// a small bounce, as iOS's symbols do.
class _TabItemState extends State<_TabItem> with SingleTickerProviderStateMixin {
  late final _bounce = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));

  @override
  void didUpdateWidget(_TabItem old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on && !MediaQuery.disableAnimationsOf(context)) _bounce.forward(from: 0);
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  /// Up quickly, then back with a little overshoot: 0 → 1 → 0.
  static double _pop(double v) =>
      v < .3 ? Curves.easeOut.transform(v / .3) : 1 - Curves.elasticOut.transform((v - .3) / .7);

  @override
  Widget build(BuildContext context) {
    final spec = widget.spec, on = widget.on, near = widget.near, t = widget.t;
    final color = Color.lerp(t.label, t.tint, Curves.easeOut.transform(near))!;
    final lifted = Curves.easeOut.transform(near) * widget.lift;
    return Semantics(
      selected: on,
      button: true,
      label: spec.badge == null || spec.badge == 0 ? spec.label : '${spec.label}، ${spec.badge} ${spec.badgeNote}',
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedBuilder(
                animation: _bounce,
                builder: (context, c) {
                  final b = _bounce.isAnimating ? _pop(_bounce.value) : 0.0;
                  return Transform.translate(
                    offset: Offset(0, -3 * lifted - 2 * b),
                    child: Transform.scale(scale: 1 + .08 * near + .18 * lifted + .16 * b, child: c),
                  );
                },
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: .7, end: 1.0).animate(a), child: c),
                  child: Icon(
                    on ? (spec.activeIcon ?? spec.icon) : spec.icon,
                    key: ValueKey(on),
                    size: 25,
                    color: color,
                  ),
                ),
              ),
              const SizedBox(height: 1),
              Text(
                spec.label,
                maxLines: 1,
                style: Type.body(
                  t,
                  size: 11,
                  w: on ? FontWeight.w700 : FontWeight.w600,
                  c: color,
                ).copyWith(height: 1.2),
              ),
            ],
          ),
          if (spec.badge != null && spec.badge! > 0)
            Positioned(
              top: 3,
              left: 0,
              right: 0,
              child: Center(
                child: Transform.translate(
                  offset: const Offset(-17, 0),
                  child: CountBadge(n: spec.badge!, color: spec.badgeColor, textColor: spec.badgeTextColor),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The bar shrunk to the shown tab (iOS 26's minimized tab bar, the «نوار پایین جمع‌شونده»
/// experiment): one glass circle; a tap brings the bar back.
class MiniTab extends StatelessWidget {
  const MiniTab({super.key, required this.spec, required this.onTap});
  final TabSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Pressable(
      onTap: onTap,
      semantics: '${spec.label}؛ نشان دادن همه‌ی تب‌ها',
      scale: .9,
      builder: (context, p) => SizedBox.square(
        dimension: 56,
        child: _LiquidBar(
          t: t,
          child: Center(child: Icon(spec.activeIcon ?? spec.icon, size: 25, color: t.tint)),
        ),
      ),
    );
  }
}

/// A count on an icon (the tab bar's, a toolbar button's): it springs in, and springs again each
/// time the number changes. Red unless `color` is given, white figures unless `textColor` is; a
/// change of color (problems red to yellow) fades.
class CountBadge extends StatelessWidget {
  const CountBadge({super.key, required this.n, this.color, this.textColor});
  final int n;
  final Color? color, textColor;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return TweenAnimationBuilder<double>(
      // Keyed by the number, so a new count springs in again.
      key: ValueKey(n),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.elasticOut,
      builder: (context, s, child) => Transform.scale(scale: s, child: child),
      child: _BadgeBody(n: n, color: color ?? t.badge, text: textColor ?? const Color(0xFFFFFFFF), t: t),
    );
  }
}

class _BadgeBody extends StatelessWidget {
  const _BadgeBody({required this.n, required this.color, required this.text, required this.t});
  final int n;
  final Color color, text;
  final Tokens t;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 300),
    curve: Curves.easeOut,
    constraints: const BoxConstraints(minWidth: 18),
    height: 18,
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(9)),
    child: Center(
      widthFactor: 1,
      child: Text(
        _fa(n),
        style: Type.body(t, size: 11, w: FontWeight.w700, c: text).copyWith(height: 1.1),
      ),
    ),
  );
}

String _fa(int n) => n.toString().split('').map((c) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(c)]).join();
