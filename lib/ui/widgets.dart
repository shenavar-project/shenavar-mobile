/// The pieces every screen is built from, after the artboards' classes: `.grp` groups, `.row`
/// rows, `.cap` captions, `.foot` notes, `.dot` status dots, `.btn` buttons, and the page frame
/// (large title, floating glass controls, pull to refresh, the edge blurs).
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/skins.dart';
import '../theme/tokens.dart';
import 'art.dart' show pullIndicator;

/// `.grp`: an inset group, 26 pt corners, hairlines between rows starting at the reading edge.
class Group extends StatelessWidget {
  const Group({super.key, required this.children, this.sheet = false, this.padding});
  final List<Widget> children;

  /// Inside a sheet (`.sgrp`): 22 pt corners and the sheet's translucent cell.
  final bool sheet;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final rows = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        rows.add(
          Padding(
            padding: EdgeInsetsDirectional.only(start: sheet ? 16 : 18),
            child: Container(height: .5, color: t.sep),
          ),
        );
      }
      rows.add(children[i]);
    }
    return Container(
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: sheet ? t.sheetCell : t.cell,
        borderRadius: BorderRadius.circular(t.r(sheet ? 22 : 26)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows),
    );
  }
}

/// `.row`: a line of a group, its two ends apart. Tappable rows shade under the finger and may
/// end with the chevron.
class GRow extends StatefulWidget {
  const GRow({
    super.key,
    required this.leading,
    this.trailing,
    this.onTap,
    this.chevron = false,
    this.dense = false,
    this.padding,
  });
  final Widget leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool chevron;

  /// The sheet's smaller rows (46 pt, 15 pt text).
  final bool dense;
  final EdgeInsetsGeometry? padding;

  @override
  State<GRow> createState() => _GRowState();
}

class _GRowState extends State<GRow> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final row = AnimatedContainer(
      duration: Duration(milliseconds: _down ? 0 : 260),
      color: _down ? t.fill2 : const Color(0x00000000),
      constraints: BoxConstraints(minHeight: widget.dense ? 46 : 52),
      padding:
          widget.padding ?? EdgeInsets.symmetric(horizontal: widget.dense ? 16 : 18, vertical: widget.dense ? 9 : 10),
      child: DefaultTextStyle(
        style: Type.body(t, size: widget.dense ? 15 : 17),
        child: Row(
          children: [
            Expanded(
              child: Align(alignment: AlignmentDirectional.centerStart, child: widget.leading),
            ),
            if (widget.trailing != null) ...[const SizedBox(width: 12), widget.trailing!],
            if (widget.chevron) ...[
              const SizedBox(width: 10),
              Icon(CupertinoIcons.chevron_left, size: 15, color: t.label3),
            ],
          ],
        ),
      ),
    );
    if (widget.onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onTap,
      child: Semantics(button: true, child: row),
    );
  }
}

/// Two lines: a label and a note under it.
class Stacked extends StatelessWidget {
  const Stacked(this.title, this.note, {super.key, this.titleStyle});
  final String title;
  final String? note;
  final TextStyle? titleStyle;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(title, style: titleStyle),
        if (note != null && note!.isNotEmpty) ...[const SizedBox(height: 2), Text(note!, style: Type.note(t))],
      ],
    );
  }
}

/// `.cap`: a section's caption.
class Cap extends StatelessWidget {
  const Cap(this.text, {super.key, this.sheet = false});
  final String text;
  final bool sheet;
  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.fromSTEB(sheet ? 16 : 18, 0, sheet ? 16 : 18, 7),
    child: Text(text, style: Type.cap(Tokens.of(context))),
  );
}

/// `.foot`: the note under a group.
class Foot extends StatelessWidget {
  const Foot(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(18, 7, 18, 0),
    child: Text(text, style: Type.note(Tokens.of(context))),
  );
}

/// A captioned section: the caption, the group, the note.
class Section extends StatelessWidget {
  const Section({super.key, this.cap, required this.child, this.foot, this.sheet = false});
  final String? cap;
  final Widget child;
  final String? foot;
  final bool sheet;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (cap != null) Cap(cap!, sheet: sheet),
      child,
      if (foot != null) Foot(foot!),
    ],
  );
}

/// `.dot`: a status in one color. Missing is a dashed ring, a core-hour deficit wears a halo,
/// a remote day from the user's own notes is teal ringed with dashes.
class Dot extends StatelessWidget {
  const Dot(this.tone, {super.key, this.size = 9});
  final Tone tone;
  final double size;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    if (tone == Tone.hidden) return SizedBox.square(dimension: size);
    return SizedBox.square(
      dimension: size + (tone == Tone.remoteNoted ? 6 : 0),
      child: CustomPaint(painter: _DotPainter(tone, tone.color(t), t.label2, size)),
    );
  }
}

class _DotPainter extends CustomPainter {
  _DotPainter(this.tone, this.color, this.ring, this.d);
  final Tone tone;
  final Color color, ring;
  final double d;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = d / 2;
    switch (tone) {
      case Tone.none:
      case Tone.noted:
        if (tone == Tone.noted) canvas.drawCircle(c, r, Paint()..color = color.withValues(alpha: .3));
        _dashed(canvas, c, r - .75, color, 1.5);
      case Tone.remoteNoted:
        canvas.drawCircle(c, r, Paint()..color = color);
        _dashed(canvas, c, r + 2.25, ring, 1.5);
      case Tone.coreDeficit:
        canvas.drawCircle(c, r + 2, Paint()..color = color.withValues(alpha: .3));
        canvas.drawCircle(c, r, Paint()..color = color);
      default:
        canvas.drawCircle(c, r, Paint()..color = color);
    }
  }

  void _dashed(Canvas canvas, Offset c, double r, Color color, double w) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    const n = 8;
    for (var i = 0; i < n; i++) {
      final a = i * 2 * math.pi / n;
      canvas.drawArc(Rect.fromCircle(center: c, radius: r), a, math.pi / n, false, p);
    }
  }

  @override
  bool shouldRepaint(_DotPainter o) => o.tone != tone || o.color != color;
}

/// `.st`: a dot and a short status.
class St extends StatelessWidget {
  const St(this.tone, this.text, {super.key, this.style});
  final Tone tone;
  final String text;
  final TextStyle? style;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Dot(tone),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: style ?? Type.body(t, size: 13, c: t.label2), maxLines: 2),
        ),
      ],
    );
  }
}

/// `.btn`: 50 pt, a capsule; `primary` is the accent with white text.
class Btn extends StatelessWidget {
  const Btn(
    this.label, {
    super.key,
    this.onTap,
    this.primary = false,
    this.small = false,
    this.icon,
    this.danger = false,
  });
  final String label;
  final VoidCallback? onTap;
  final bool primary, small, danger;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final fg = primary ? t.onButton : (danger ? t.red : t.label);
    final enabled = onTap != null;
    return Pressable(
      onTap: onTap,
      semantics: label,
      scale: .96,
      builder: (context, p) => AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: enabled ? 1 : .45,
        child: Container(
          height: small ? 38 : 50,
          padding: EdgeInsets.symmetric(horizontal: small ? 14 : 20),
          decoration: BoxDecoration(
            color: primary
                ? Color.lerp(t.button, const Color(0xFFFFFFFF), p * .12)
                : Color.lerp(t.fill, t.label.withValues(alpha: .2), p * .4),
            borderRadius: BorderRadius.circular(t.r(small ? 19 : 25)),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: small ? 16 : 19, color: fg), const SizedBox(width: 8)],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Type.body(t, size: small ? 15 : 17, w: FontWeight.w600, c: fg),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The iOS switch, green when on.
class Toggle extends StatelessWidget {
  const Toggle({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String label;
  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: CupertinoSwitch(value: value, activeTrackColor: Tokens.of(context).green, onChanged: onChanged),
  );
}

/// Children that come in one after another, rising a little, the first time they are shown.
/// Under an [EntranceGate] that holds, they are simply there.
class Entrance extends StatefulWidget {
  const Entrance({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<Entrance> {
  /// Read once, when first built: a gate that opens later doesn't replay what is already shown.
  late final bool _still = EntranceGate.holds(context);

  @override
  Widget build(BuildContext context) => _still
      ? widget.child
      : TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: Duration(milliseconds: 420 + widget.index * 70),
          curve: Interval(math.min(.6, widget.index * .1), 1, curve: Curves.easeOutCubic),
          builder: (context, v, child) => Opacity(
            opacity: v,
            child: Transform.translate(offset: Offset(0, (1 - v) * 18), child: child),
          ),
          child: widget.child,
        );
}

/// Whether the [Entrance]s made under it now show at once. The shell holds it for the frame a tab
/// is first built by a switch or a swipe: the switch is that page's motion, and its content fading
/// up from nothing under the tab dissolving away made the screen go dark for a moment (report
/// 1405/09/24: "sometimes it goes black when I change screen"). An entrance made later (data
/// arriving, a row scrolled into view) still rises.
class EntranceGate extends InheritedWidget {
  const EntranceGate({super.key, required this.hold, required super.child});
  final EntranceHold hold;

  static bool holds(BuildContext context) => context.getInheritedWidgetOfExactType<EntranceGate>()?.hold.still ?? false;

  @override
  bool updateShouldNotify(EntranceGate old) => false;
}

/// The gate's state, changed in place by the shell (no rebuild: entrances read it once).
class EntranceHold {
  bool still = false;
}

/// The large title block (`.hd`): the title and up to two lines under it.
class Header extends StatelessWidget {
  const Header({super.key, required this.title, this.lines = const []});
  final String title;
  final List<Widget> lines;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Type.largeTitle(t)),
          for (final l in lines) Padding(padding: const EdgeInsets.only(top: 2), child: l),
        ],
      ),
    );
  }
}

/// A tab's page: content scrolling under a floating top row of glass controls and the tab
/// bar. The large title's place is watched: once it has scrolled away, a small title fades in
/// over a soft top blur, as iOS does. Pull down to sync.
class TabPage extends StatefulWidget {
  const TabPage({
    super.key,
    required this.title,
    required this.children,
    this.lead,
    this.trail,
    this.headerLines = const [],
    this.refresh = true,
    this.gap = 22,
  });

  final String title;
  final List<Widget> headerLines;
  final List<Widget> children;

  /// The top row's start (right in RTL) and end controls.
  final Widget? lead, trail;
  final bool refresh;
  final double gap;

  /// The tab shown was tapped again (`Shell`): its page goes back to the top, as on iOS and Android.
  static final retap = ValueNotifier<int>(0);

  @override
  State<TabPage> createState() => _TabPageState();
}

class _TabPageState extends State<TabPage> {
  final _scroll = ScrollController();
  double _offset = 0;

  /// Only the page shown answers (a hidden tab's tickers are off).
  void _toTop() {
    if (!mounted || !TickerMode.valuesOf(context).enabled || !_scroll.hasClients) return;
    final still = MediaQuery.disableAnimationsOf(context);
    if (still) {
      _scroll.jumpTo(0);
    } else {
      _scroll.animateTo(0, duration: const Duration(milliseconds: 520), curve: Curves.easeOutCubic);
    }
  }

  @override
  void initState() {
    super.initState();
    TabPage.retap.addListener(_toTop);
    _scroll.addListener(() {
      final o = _scroll.offset;
      if ((o > 30) != (_offset > 30) || (o > 1) != (_offset > 1)) setState(() => _offset = o);
      _offset = o;
    });
  }

  @override
  void dispose() {
    TabPage.retap.removeListener(_toTop);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final store = AppScope.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final collapsed = _offset > 30;
    return Backdrop(
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            slivers: [
              // The room under the floating top row, pinned (and empty): a pinned header hands the
              // pull on to the refresh control after it, which a plain box doesn't (it sat there
              // unseen until 1405/09/24). The content still scrolls under it, as before.
              SliverPersistentHeader(pinned: true, delegate: _Inset(top + 52)),
              if (widget.refresh)
                CupertinoSliverRefreshControl(
                  builder: pullIndicator,
                  onRefresh: () {
                    HapticFeedback.mediumImpact();
                    return store.refresh();
                  },
                ),
              SliverPadding(
                padding: EdgeInsets.fromLTRB(16, 0, 16, bottom + 120),
                sliver: SliverList.list(
                  children: [
                    Entrance(
                      index: 0,
                      child: Header(
                        title: widget.title,
                        lines: [
                          // While the certificate isn't checked, every screen says so (as the desktop).
                          if (store.status?.acceptInvalidCerts == true)
                            St(
                              Tone.bad,
                              'گواهی سامانه بررسی نمی‌شود؛ اتصال امن نیست.',
                              style: Type.body(t, size: 13, w: FontWeight.w600, c: t.red),
                            ),
                          ...widget.headerLines,
                        ],
                      ),
                    ),
                    for (var i = 0; i < widget.children.length; i++) ...[
                      SizedBox(height: widget.gap),
                      Entrance(index: i + 1, child: widget.children[i]),
                    ],
                  ],
                ),
              ),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 220),
              opacity: _offset > 1 ? 1 : 0,
              child: EdgeBlur(top: true, height: top + 64),
            ),
          ),
          Positioned(
            top: top + 6,
            left: 16,
            right: 16,
            height: 44,
            child: Row(
              children: [
                widget.lead ?? const SizedBox(width: 44),
                Expanded(
                  child: AnimatedOpacity(
                    duration: const Duration(milliseconds: 220),
                    opacity: collapsed ? 1 : 0,
                    child: AnimatedSlide(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      offset: Offset(0, collapsed ? 0 : .3),
                      child: Text(
                        widget.title,
                        textAlign: TextAlign.center,
                        style: Type.body(t, w: FontWeight.w700),
                      ),
                    ),
                  ),
                ),
                widget.trail ?? const SizedBox(width: 44),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// [TabPage]'s empty room under the top row: nothing drawn, nothing hit.
class _Inset extends SliverPersistentHeaderDelegate {
  const _Inset(this.extent);
  final double extent;

  @override
  double get minExtent => extent;
  @override
  double get maxExtent => extent;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => const SizedBox.expand();

  @override
  bool shouldRebuild(_Inset old) => old.extent != extent;
}

/// A sheet's frame (`.sheet`): the glass close button, the centered title, then the content.
class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.title,
    required this.children,
    this.controller,
    this.trailing,
    this.closeLabel = 'بستن',
    this.footer,
  });
  final String title;
  final List<Widget> children;
  final ScrollController? controller;
  final Widget? trailing;
  final String closeLabel;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    // The sheet's route drops the padding; the window's own inset (Android's navigation bar, the
    // iPhone's home indicator) still sits under the footer.
    final bottom = MediaQueryData.fromView(View.of(context)).viewPadding.bottom;
    return Glass(
      radius: 0,
      tint: t.sheet,
      shadow: false,
      blur: 40,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 0),
            child: Row(
              children: [
                GlassButton(
                  label: closeLabel,
                  onTap: () => Navigator.of(context).maybePop(),
                  child: const Icon(CupertinoIcons.xmark, size: 18),
                ),
                Expanded(
                  child: Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Type.body(t, w: FontWeight.w700),
                  ),
                ),
                trailing ?? const SizedBox(width: 44),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              controller: controller,
              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
              padding: EdgeInsets.fromLTRB(14, 12, 14, footer == null ? bottom + 28 : 16),
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  Entrance(index: i, child: children[i]),
                ],
              ],
            ),
          ),
          if (footer != null) Padding(padding: EdgeInsets.fromLTRB(14, 4, 14, bottom + 14), child: footer),
        ],
      ),
    );
  }
}

/// A sheet over the current screen, the way iOS presents one (the page behind steps back).
Future<T?> showSheet<T>(BuildContext context, Widget Function(BuildContext, ScrollController) builder) {
  final store = AppScope.read(context);
  return showCupertinoSheet<T>(
    context: context,
    showDragHandle: true,
    scrollableBuilder: (context, controller) => AppScope(store: store, child: builder(context, controller)),
  );
}

/// A centered spinner while something loads.
class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(40),
    child: Center(child: CupertinoActivityIndicator(radius: 13)),
  );
}

/// What a screen says when its data didn't come.
class Problem extends StatelessWidget {
  const Problem(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Group(
      children: [
        GRow(
          leading: Row(
            children: [
              Icon(CupertinoIcons.wifi_slash, color: t.gray, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(text, style: Type.body(t, size: 15, c: t.label2)),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Which way a horizontal swipe steps (asked 1405/09/21: "on the calendar, when I move my finger left to
/// right, the calendar goes to the next month"): in RTL a finger moving right brings what lies to the
/// left, the next (as «دوره بعد»'s chevron and the tab bar's order run); moving left, the one before.
int swipeStep(BuildContext context, double dx) =>
    (dx > 0) == (Directionality.of(context) == TextDirection.rtl) ? 1 : -1;

/// A horizontal swipe over [child] steps [onStep] by one ([swipeStep]'s sign). The child follows the
/// finger, stiffer than the finger, and springs back; a short or slow swipe steps nowhere. Being
/// deeper than the shell's tab swipe, it wins over it where it lies (the calendar's month, its week).
class SwipeStep extends StatefulWidget {
  const SwipeStep({super.key, required this.child, required this.onStep, this.enabled = true});
  final Widget child;
  final ValueChanged<int> onStep;
  final bool enabled;

  @override
  State<SwipeStep> createState() => _SwipeStepState();
}

class _SwipeStepState extends State<SwipeStep> with SingleTickerProviderStateMixin {
  late final _dx = AnimationController.unbounded(vsync: this);

  @override
  void dispose() {
    _dx.dispose();
    super.dispose();
  }

  void _back(double velocity) => _dx.animateWith(
    SpringSimulation(const SpringDescription(mass: 1, stiffness: 380, damping: 28), _dx.value, 0, velocity),
  );

  void _end(DragEndDetails d) {
    final v = d.velocity.pixelsPerSecond.dx;
    final travel = _dx.value;
    // Far enough, or quick enough the same way: one step.
    if (travel.abs() > 44 || (v.abs() > 420 && v.sign == travel.sign)) {
      HapticFeedback.selectionClick();
      widget.onStep(swipeStep(context, travel == 0 ? v : travel));
    }
    _back(v * .25);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      // A screen reader steps with the arrows; the swipe's actions would merge the days into one node.
      excludeFromSemantics: true,
      onHorizontalDragStart: (_) => _dx.stop(),
      onHorizontalDragUpdate: (d) => _dx.value += (d.primaryDelta ?? 0) * .55,
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: () => _back(0),
      child: still
          ? widget.child
          : AnimatedBuilder(
              animation: _dx,
              builder: (context, child) => Transform.translate(offset: Offset(_dx.value, 0), child: child),
              child: widget.child,
            ),
    );
  }
}
