/// The tabs under one floating glass tab bar (امروز، تقویم، تراز، مشکلات، درخواست‌ها; the
/// experiments can fold the last two into Today and the calendar). A tab keeps its scroll and state
/// while another is shown.
///
/// Smoothness (asked 1405/09/17: "fps drops … when I change the screen, the screen doesn't change"):
/// every piece of glass shares one capture of the backdrop (a [BackdropGroup] here); a tab not shown
/// is [Offstage] (not laid out, not painted, its animations stopped); switching never fades the tab
/// that comes in (glass inside a fading layer can't see behind it): it is drawn at once under the
/// one going out, which dissolves away over it. A tab built for the switch shows its content at once
/// too ([EntranceGate]), and the skin's ground, not black, lies under every tab.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../core/frames.dart';
import '../state/prefs.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/skins.dart' show Backdrop;
import '../theme/tokens.dart';
import 'balance.dart';
import 'calendar.dart';
import 'problems.dart';
import 'requests.dart';
import 'today.dart';
import 'changes.dart' show showWhatsNew;
import 'send.dart' show SendQueue;
import 'update.dart' show openUpdate;
import 'widgets.dart' show EntranceGate, EntranceHold, TabPage, swipeStep;

class Shell extends StatefulWidget {
  const Shell({super.key});

  /// Hides the tab bar while a panel covers the foot of the screen (the calendar's day).
  static final chrome = ValueNotifier<bool>(true);

  /// The «نوار پایین جمع‌شونده» experiment: true while scrolled down.
  static final minimized = ValueNotifier<bool>(false);

  @override
  State<Shell> createState() => _ShellState();
}

/// The tabs by their place in [Store.tab].
const tabToday = 0, tabCalendar = 1, tabBalance = 2, tabProblems = 3, tabRequests = 4;

class _ShellState extends State<Shell> with TickerProviderStateMixin {
  final _built = <int>{tabToday};

  /// Each tab's [EntranceGate]: held for the frame it is first built by a switch or a swipe.
  final _holds = <int, EntranceHold>{};
  Store? _store;
  int _shown = tabToday;
  int? _leaving;
  late final _swap = AnimationController(vsync: this, duration: const Duration(milliseconds: 260))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _leaving = null);
    });

  // The swipe between tabs (asked 1405/09/21: "movable all pages … when I move my finger … go to تراز
  // page"): the page shown follows the finger and the tab beside it ([_peek]) comes in after it.
  late final _slide = AnimationController.unbounded(vsync: this);
  int? _peek;
  bool _swiped = false;

  /// The tab a swipe has let go toward, while its page settles: the bar shows it at once (report
  /// 1405/09/25: "when I change the screen, the bottom navbar doesn't change icon instantly").
  int? _going;

  /// The tabs in the bar's order, as the last build had them (experiments hide some).
  List<int> _ids = const [];

  /// The queue's count is on a tab: redrawn when the queue changes.
  void _queued() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    SendQueue.items.addListener(_queued);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.read(context);
    if (s != _store) {
      _store?.toast.removeListener(_toast);
      _store?.onScreen.removeListener(_toast);
      _store?.tab.removeListener(_switched);
      _store?.onScreen.removeListener(_news);
      _store?.onScreen.removeListener(_update);
      _store?.updater.removeListener(_update);
      _store = s
        ..toast.addListener(_toast)
        ..onScreen.addListener(_toast)
        ..onScreen.addListener(_news)
        ..onScreen.addListener(_update)
        ..updater.addListener(_update)
        ..tab.addListener(_switched);
      _shown = s.tab.value;
      _built.add(_shown);
      // A line set before the shell was there (a quick action on a cold start).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _toast();
        _news();
        _update();
      });
    }
  }

  @override
  void dispose() {
    _store?.toast.removeListener(_toast);
    _store?.onScreen.removeListener(_toast);
    _store?.onScreen.removeListener(_news);
    _store?.onScreen.removeListener(_update);
    _store?.updater.removeListener(_update);
    _store?.tab.removeListener(_switched);
    SendQueue.items.removeListener(_queued);
    _swap.dispose();
    _slide.dispose();
    super.dispose();
  }

  /// Builds tab [i] if it isn't yet. Brought in by a switch or a swipe, its content is there at once
  /// ([EntranceGate]); later content still rises in.
  void _arrive(int i) {
    if (!_built.add(i)) return;
    final hold = _holds.putIfAbsent(i, EntranceHold.new)..still = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => hold.still = false);
  }

  /// The tab [by] places along the bar from the one shown, if there is one.
  int? _beside(int by) {
    if (!_ids.contains(_shown)) return null;
    final i = _ids.indexOf(_shown) + by;
    return i >= 0 && i < _ids.length ? _ids[i] : null;
  }

  void _dragStart(DragStartDetails _) {
    _slide.stop();
    // Caught again before it settled: the finger decides afresh.
    if (_going != null) setState(() => _going = null);
  }

  void _dragUpdate(DragUpdateDetails d, double width) {
    var x = _slide.value + (d.primaryDelta ?? 0);
    final next = x == 0 ? null : _beside(swipeStep(context, x));
    // No tab that way: the page gives a little and comes back.
    if (next == null) x = _slide.value + (d.primaryDelta ?? 0) * .3;
    x = x.clamp(-width, width);
    if (next != _peek) {
      setState(() {
        if (next != null) _arrive(next);
        _peek = next;
      });
    }
    _slide.value = x;
  }

  void _dragEnd(DragEndDetails d, double width) {
    final v = d.velocity.pixelsPerSecond.dx;
    final x = _slide.value;
    final next = _peek;
    final go = next != null && (x.abs() > width * .3 || (v.abs() > 500 && v.sign == x.sign));
    final still = MediaQuery.disableAnimationsOf(context);
    if (!go) {
      _settle(0, v, still, () => setState(() => _peek = null));
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _going = next);
    _settle(x.sign * width, v, still, () {
      // The tab beside is now where the page was: shown as it is, no second animation.
      _swiped = true;
      _store!.tab.value = next;
    });
  }

  void _settle(double to, double velocity, bool still, VoidCallback done) {
    if (still) {
      _slide.value = to;
      done();
      return;
    }
    _slide
        .animateWith(
          // Done once it rests to the eye (half a pixel), not the default thousandth: until then the
          // page coming in can't be tapped and the store's tab doesn't move.
          SpringSimulation(
            const SpringDescription(mass: 1, stiffness: 300, damping: 30),
            _slide.value,
            to,
            velocity,
            snapToEnd: true,
            tolerance: const Tolerance(distance: .5, velocity: 20),
          ),
        )
        .whenCompleteOrCancel(() {
          if (mounted && (_slide.value - to).abs() < 1.5) done();
        });
  }

  void _switched() {
    final next = _store!.tab.value;
    _going = null;
    if (next == _shown) return;
    if (_swiped || _peek != null) {
      // Arrived by a swipe (or a tap during one): the page beside is already in place.
      final swiped = _swiped && next == _peek;
      _swiped = false;
      _slide.stop();
      _slide.value = 0;
      setState(() {
        _arrive(next);
        _leaving = swiped ? null : _shown;
        _peek = null;
        _shown = next;
        Shell.minimized.value = false;
      });
      if (!swiped && !MediaQuery.disableAnimationsOf(context)) _swap.forward(from: 0);
      return;
    }
    final still = MediaQuery.disableAnimationsOf(context);
    setState(() {
      _arrive(next);
      _leaving = still ? null : _shown;
      _shown = next;
      Shell.minimized.value = false;
    });
    if (!still) _swap.forward(from: 0);
  }

  bool _newsAsked = false;

  /// «تازه‌های این نسخه» once after an update, when the opening animation has ended.
  void _news() {
    if (_newsAsked || !mounted || _store?.onScreen.value != true) return;
    _newsAsked = true;
    Future<void>.delayed(const Duration(milliseconds: 600), () {
      if (mounted) showWhatsNew(context);
    });
  }

  /// A newer version found (the updater: Android, or a sideloaded iPhone; asked 1405/09/24: "if
  /// there's update available, notify user"): said once by itself, with «ببین» opening its sheet,
  /// after the opening animation. It then waits on Today, at the top of Settings and in «درباره».
  void _update() {
    final u = _store?.updater.found;
    if (u == null || !mounted || _store?.onScreen.value != true) return;
    final prefs = Prefs.instance;
    if (prefs.updateTold == u.version) return;
    prefs.updateTold = u.version;
    showToast(context, 'نسخه ${fa(u.version)} آمده', action: 'ببین', onAction: () => openUpdate(context));
  }

  /// The store's short lines (a note taken from the widget, a setting saved), dropped from the top.
  void _toast() {
    final text = _store?.toast.value;
    // Kept until the opening animation has ended, so it isn't shown under it.
    if (text == null || !mounted || !_store!.onScreen.value) return;
    _store!.toast.value = null;
    showToast(context, text);
  }

  static const _pages = <Widget>[TodayPage(), CalendarPage(), BalancePage(), ProblemsPage(), RequestsPage()];

  /// Scrolling down far enough shrinks the bar (experiment); any scroll up brings it back.
  bool _onScroll(ScrollUpdateNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final d = n.scrollDelta ?? 0;
    if (d > 6 && n.metrics.pixels > 80) {
      Shell.minimized.value = true;
    } else if (d < -6) {
      Shell.minimized.value = false;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final store = AppScope.of(context);
    final prefs = PrefsScope.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    final openIssues = store.issues.where((i) => i.kind != 'pending_request');
    final open = openIssues.length;
    // Red while one leaves a figure wrong, else yellow with dark figures (asked 1405/09/25: "if it is
    // the critical issue, show it with red color notification, and if it doesn't show it with yellow").
    final critical = openIssues.any((i) => i.critical);
    final inToday = prefs.on(Exp.problemsInToday);
    // «افزودن به صف»: the queue's count on the icon that leads to it (asked 1405/09/17).
    final queued = SendQueue.count;
    final inCalendar = prefs.on(Exp.requestsInCalendar);
    final t = Tokens.of(context);
    final problemColor = critical ? t.badge : t.yellow;
    final problemText = critical ? null : const Color(0xFF3D2E00);
    final problemNote = critical ? 'مشکل، دست‌کم یکی مهم' : 'هشدار';
    final specs = <int, TabSpec>{
      // With the problems under Today's ring (an experiment), their count rides on Today.
      tabToday: TabSpec(
        'امروز',
        CupertinoIcons.clock,
        activeIcon: CupertinoIcons.clock_fill,
        badge: inToday ? open : null,
        badgeColor: problemColor,
        badgeTextColor: problemText,
        badgeNote: problemNote,
      ),
      tabCalendar: TabSpec(
        'تقویم',
        CupertinoIcons.calendar,
        activeIcon: CupertinoIcons.calendar_today,
        // With the requests inside the calendar, the queue is reached from here.
        badge: inCalendar ? queued : null,
        badgeColor: t.accent,
        badgeNote: 'درخواست در صف',
      ),
      tabBalance: const TabSpec('تراز', CupertinoIcons.chart_bar, activeIcon: CupertinoIcons.chart_bar_fill),
      if (!inToday)
        tabProblems: TabSpec(
          'مشکلات',
          CupertinoIcons.exclamationmark_triangle,
          activeIcon: CupertinoIcons.exclamationmark_triangle_fill,
          badge: open,
          badgeColor: problemColor,
          badgeTextColor: problemText,
          badgeNote: problemNote,
        ),
      if (!inCalendar)
        tabRequests: TabSpec(
          'درخواست‌ها',
          CupertinoIcons.tray,
          activeIcon: CupertinoIcons.tray_fill,
          badge: queued,
          badgeColor: t.accent,
          badgeNote: 'درخواست در صف',
        ),
    };
    final ids = specs.keys.toList();
    _ids = ids;
    // A tab an experiment just took away: back to Today.
    if (!ids.contains(_shown)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => store.tab.value = tabToday);
    }
    final minimize = prefs.on(Exp.minimizeTabBar);

    // One wrapper for every tab, whatever its part (shown, leaving, coming in on a swipe, hidden), so
    // a tab keeps its state and scroll from one part to the next.
    Widget page(int i) {
      final shown = i == _shown, leaving = i == _leaving, peek = i == _peek;
      final visible = shown || leaving || peek;
      return Offstage(
        offstage: !visible,
        child: TickerMode(
          enabled: visible,
          child: IgnorePointer(
            ignoring: !shown,
            child: AnimatedBuilder(
              animation: Listenable.merge([_swap, _slide]),
              builder: (context, c) {
                final x = _slide.value;
                var opacity = 1.0, dx = 0.0, scale = 1.0;
                if (leaving) {
                  // The tab going out dissolves over the one coming in, growing a hair.
                  final v = Curves.easeOut.transform(_swap.value);
                  opacity = 1 - v;
                  scale = 1 + .02 * v;
                } else if (peek) {
                  // The tab beside, coming in after the page shown, a screen's width behind it.
                  dx = x - x.sign * MediaQuery.sizeOf(context).width;
                } else if (shown) {
                  // Drawn at once, settling from a hair smaller: no fade, so its glass sees behind it.
                  // During a swipe it follows the finger.
                  final v = _leaving == null ? 1.0 : Curves.easeOutCubic.transform(_swap.value);
                  scale = .985 + .015 * v;
                  dx = x;
                }
                // The same three layers in every part: the page underneath is never rebuilt.
                return Opacity(
                  opacity: opacity,
                  child: Transform.translate(
                    offset: Offset(dx, 0),
                    child: Transform.scale(scale: scale, child: c),
                  ),
                );
              },
              child: EntranceGate(
                hold: _holds.putIfAbsent(i, EntranceHold.new),
                child: RepaintBoundary(child: _pages[i]),
              ),
            ),
          ),
        ),
      );
    }

    // Android's back: on another tab, Today first; on Today, the app leaves as usual. While a panel
    // covers the foot (the calendar's day), the panel takes back itself.
    return ValueListenableBuilder<bool>(
      valueListenable: Shell.chrome,
      builder: (context, chrome, child) => PopScope(
        canPop: _shown == tabToday,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && chrome && _shown != tabToday) store.tab.value = tabToday;
        },
        child: child!,
      ),
      child: _body(store, prefs, bottom, specs, ids, minimize, page),
    );
  }

  Widget _body(
    Store store,
    Prefs prefs,
    double bottom,
    Map<int, TabSpec> specs,
    List<int> ids,
    bool minimize,
    Widget Function(int) page,
  ) {
    final order = [
      for (final i in _built)
        if (i != _shown && i != _leaving && i != _peek) i,
      ?_peek,
      _shown,
      ?_leaving,
    ];
    return BackdropGroup(
      child: Stack(
        children: [
          NotificationListener<ScrollUpdateNotification>(
            onNotification: minimize ? _onScroll : null,
            // A horizontal swipe on a page moves to the tab beside it; what scrolls or swipes sideways
            // inside a page (the calendar's month, a queued request) takes its own swipes first.
            child: ValueListenableBuilder<bool>(
              valueListenable: Shell.chrome,
              builder: (context, chrome, child) => LayoutBuilder(
                builder: (context, box) => GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  // Left out of the semantics: its scroll actions would merge the whole page into one
                  // node for VoiceOver and TalkBack, which move between tabs with the tab bar.
                  excludeFromSemantics: true,
                  onHorizontalDragStart: chrome ? _dragStart : null,
                  onHorizontalDragUpdate: chrome ? (d) => _dragUpdate(d, box.maxWidth) : null,
                  onHorizontalDragEnd: chrome ? (d) => _dragEnd(d, box.maxWidth) : null,
                  onHorizontalDragCancel: chrome
                      ? () => _settle(0, 0, MediaQuery.disableAnimationsOf(context), () => setState(() => _peek = null))
                      : null,
                  child: child,
                ),
              ),
              child: Stack(
                children: [
                  // The skin's ground under the tabs (its glows, not its moving pieces), so what shows
                  // past a tab's edge is the page's color, not the app's black: a swipe past the first
                  // or last tab, a spring overshooting, a tab settling from a hair smaller (report
                  // 1405/09/24: "if it's last page and we change it to the next page, it shows the next
                  // screen black").
                  const Positioned.fill(
                    key: ValueKey('ground'),
                    child: RepaintBoundary(child: Backdrop(fx: false)),
                  ),
                  for (final i in order) Positioned.fill(key: ValueKey(i), child: page(i)),
                ],
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ValueListenableBuilder<bool>(
              valueListenable: Shell.chrome,
              builder: (context, show, _) => AnimatedSlide(
                duration: const Duration(milliseconds: 300),
                offset: Offset(0, show ? 0 : 1),
                child: const EdgeBlur(),
              ),
            ),
          ),
          ValueListenableBuilder<bool>(
            valueListenable: Shell.chrome,
            builder: (context, show, child) => AnimatedPositioned(
              duration: const Duration(milliseconds: 420),
              curve: show ? Curves.easeOutBack : Curves.easeInCubic,
              left: 20,
              right: 20,
              bottom: show ? 20 + (bottom > 20 ? bottom - 20 : 0) : -110,
              child: child!,
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: Shell.minimized,
              builder: (context, mini, _) {
                final small = minimize && mini;
                final dir = Directionality.of(context);
                return AnimatedSwitcher(
                  duration: const Duration(milliseconds: 380),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeInCubic,
                  layoutBuilder: (current, previous) =>
                      Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
                  transitionBuilder: (c, a) => ScaleTransition(
                    alignment: AlignmentDirectional.centerStart.resolve(dir),
                    scale: Tween(begin: .6, end: 1.0).animate(a),
                    child: c,
                  ),
                  child: small
                      ? Align(
                          key: const ValueKey('mini'),
                          alignment: AlignmentDirectional.centerStart,
                          child: MiniTab(
                            spec: specs[_going ?? _shown] ?? specs[tabToday]!,
                            onTap: () => Shell.minimized.value = false,
                          ),
                        )
                      : GlassTabBar(
                          key: const ValueKey('bar'),
                          index: ids.indexOf(_going ?? _shown).clamp(0, ids.length - 1),
                          onSelect: (i) {
                            // The tab already shown, tapped again: back to its top.
                            if (ids[i] == _shown) TabPage.retap.value++;
                            store.tab.value = ids[i];
                          },
                          tabs: specs.values.toList(),
                        ),
                );
              },
            ),
          ),
          if (prefs.on(Exp.frameMeter)) const _FrameMeter(),
        ],
      ),
    );
  }
}

/// «نمایش سرعت فریم»: frames per second and the late ones, in a small pill just above the tab bar's
/// left end, clear of every screen's header controls.
class _FrameMeter extends StatefulWidget {
  const _FrameMeter();
  @override
  State<_FrameMeter> createState() => _FrameMeterState();
}

class _FrameMeterState extends State<_FrameMeter> {
  @override
  void initState() {
    super.initState();
    Frames.start();
  }

  @override
  void dispose() {
    Frames.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Positioned(
      // The bar's own place (20 above the home indicator's inset) plus its height and a gap.
      bottom: 20 + (bottom > 20 ? bottom - 20 : 0) + 74,
      left: 24,
      child: IgnorePointer(
        child: Align(
          alignment: Alignment.centerLeft,
          child: ValueListenableBuilder<FrameStats?>(
            valueListenable: Frames.stats,
            builder: (context, s, _) {
              final fps = s?.fps ?? 0;
              final idle = s == null || s.frames == 0;
              final color = idle
                  ? t.gray
                  : fps >= 50
                  ? t.green
                  : fps >= 30
                  ? t.yellow
                  : t.red;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xCC000000),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: color.withValues(alpha: .8)),
                ),
                child: Directionality(
                  textDirection: TextDirection.ltr,
                  child: Text(
                    idle
                        ? 'idle'
                        : '${fps.toStringAsFixed(0)} fps · ${s.janky} late · ${s.rasterP90.toStringAsFixed(1)} ms',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFFFFFFFF),
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
