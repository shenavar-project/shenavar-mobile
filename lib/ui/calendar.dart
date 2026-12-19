/// تقویم (artboards 2 and 3): the period's month with a dot and the hours on every day; a day
/// tapped folds the month into its week and raises the day's glass panel (timeline, formula,
/// the system's own figure, requests). «ثبت سریع» asks the core for the period's missing times.
/// The switch beside the headline shows the same days as a table instead (`calendar_table.dart`,
/// the desktop's sheet), kept in this phone's prefs.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../state/prefs.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'calendar_table.dart';
import 'day_panel.dart';
import 'forms.dart' show push;
import 'profile.dart';
import 'requests.dart';
import 'request_form.dart';
import 'send.dart' show SendQueue;
import 'quick.dart';
import 'shell.dart';
import 'widgets.dart';
import 'words.dart';

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});

  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> with SingleTickerProviderStateMixin {
  DaySummary? _sel;
  late final _panel = AnimationController.unbounded(vsync: this);
  int _dir = 0;
  int _weekDir = 1;
  bool _quick = false;

  /// The table's search and filter: kept while the calendar is open, so switching layouts, periods
  /// or going to a day and back don't lose them (the desktop's).
  final _search = TextEditingController();
  DayFilter _filter = DayFilter.all;

  void _open(DaySummary d) {
    HapticFeedback.selectionClick();
    setState(() => _sel = d);
    Shell.chrome.value = false;
    _panel.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 260, damping: 26), _panel.value, 1, 0),
    );
  }

  Future<void> _close() async {
    Shell.chrome.value = true;
    await _panel.animateWith(
      SpringSimulation(const SpringDescription(mass: 1, stiffness: 320, damping: 32), _panel.value, 0, 0),
    );
    if (mounted) setState(() => _sel = null);
  }

  @override
  void dispose() {
    _search.dispose();
    _panel.dispose();
    Shell.chrome.value = true;
    super.dispose();
  }

  /// The period before or after, as far as the user goes (the desktop's «ماه قبل» / «ماه بعد»: the
  /// periods ahead show their holidays and required days).
  void _shift(Store s, int by) {
    final p = s.period;
    if (p == null) return;
    setState(() => _dir = by);
    s.showPeriod(shiftPeriod(p, by));
  }

  /// The week strip's arrows move the selected day by a week.
  void _shiftWeek(Month m, int by) {
    final i = m.days.indexWhere((d) => d.date == _sel?.date);
    if (i < 0) return;
    final j = (i + by * 7).clamp(0, m.days.length - 1);
    setState(() {
      _weekDir = by;
      _sel = m.days[j];
    });
    HapticFeedback.selectionClick();
  }

  Future<void> _quickFill(Store s) async {
    final p = s.period;
    if (p == null || _quick) return;
    setState(() => _quick = true);
    try {
      await runQuickFill(context, p);
    } finally {
      if (mounted) setState(() => _quick = false);
    }
  }

  void _menu(BuildContext context, DaySummary d) {
    HapticFeedback.mediumImpact();
    showCupertinoModalPopup<void>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: CupertinoActionSheet(
          title: Text(longDate(d.jalali, d.weekday), style: const TextStyle(fontFamily: Type.family)),
          message: Text(
            dayResult(d, es: AppScope.read(context).status?.es ?? false),
            style: const TextStyle(fontFamily: Type.family),
          ),
          actions: [
            CupertinoActionSheetAction(
              isDefaultAction: true,
              onPressed: () {
                Navigator.of(ctx).pop();
                _open(d);
              },
              child: const Text('جزئیات روز', style: TextStyle(fontFamily: Type.family)),
            ),
            if (d.workday && AppScope.read(context).status?.canSubmit != false)
              for (final k in offeredKinds(AppScope.read(context).status))
                CupertinoActionSheetAction(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    openRequestForm(context, kind: k, day: d);
                  },
                  child: Text('${k.label}…', style: const TextStyle(fontFamily: Type.family)),
                ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف', style: TextStyle(fontFamily: Type.family)),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final m = s.current;
    final p = s.period;
    final top = MediaQuery.paddingOf(context).top;
    final open = _sel != null;
    final problems = m?.days.where((d) => d.issues.any((i) => i != 'pending_request')).length ?? 0;
    final prefs = PrefsScope.of(context);

    final month = TabPage(
      title: 'تقویم',
      gap: 16,
      headerLines: [
        if (m != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${periodTitle(m.month.year, m.month.month)} · ${_range(m)}', style: Type.sub(t)),
                    const SizedBox(height: 2),
                    Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            text: problems == 0
                                ? 'همه‌ی روزها مرتب است · تراز '
                                : '${fa(problems)} روز مشکل‌دار · تراز ',
                          ),
                          WidgetSpan(
                            alignment: PlaceholderAlignment.baseline,
                            baseline: TextBaseline.alphabetic,
                            child: Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(balance(m.totals.balance), style: Type.body(t, size: 20, w: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                      style: Type.body(t, size: 20, w: FontWeight.w700).copyWith(height: 1.5),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: LayoutSwitch(table: prefs.calendarTable, onChanged: (v) => prefs.calendarTable = v),
              ),
            ],
          ),
      ],
      lead: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ProfileButton(),
          const SizedBox(width: 8),
          GlassCapsule(
            children: [
              GlassItem(label: 'دوره قبل', onTap: () => _shift(s, -1), child: const Icon(CupertinoIcons.chevron_right)),
              GlassItem(
                label: 'برگشت به امروز',
                onTap: () {
                  final tp = s.todayPeriod, p = s.period;
                  if (tp != null && tp != p) {
                    // From a later period back to today's: it comes in from the other side.
                    setState(() => _dir = p == null || (tp.$1 * 12 + tp.$2) > (p.$1 * 12 + p.$2) ? 1 : -1);
                    s.showPeriod(tp);
                  }
                },
                child: const Text('امروز'),
              ),
              GlassItem(label: 'دوره بعد', onTap: () => _shift(s, 1), child: const Icon(CupertinoIcons.chevron_left)),
            ],
          ),
        ],
      ),
      trail: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // «درخواست‌ها داخل تقویم»: the requests, off the tab bar, open from here.
          AnimatedSize(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            child: PrefsScope.of(context).on(Exp.requestsInCalendar)
                ? Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    // The queue's count on the button that leads to it.
                    child: ValueListenableBuilder(
                      valueListenable: SendQueue.items,
                      builder: (context, _, _) {
                        final n = SendQueue.count;
                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            GlassButton(
                              label: n == 0 ? 'درخواست‌ها' : 'درخواست‌ها، ${fa(n)} درخواست در صف',
                              onTap: () => push(context, const RequestsPage(pushed: true)),
                              child: const Icon(CupertinoIcons.tray, size: 20),
                            ),
                            if (n > 0)
                              PositionedDirectional(
                                top: -4,
                                end: -4,
                                child: IgnorePointer(
                                  child: CountBadge(n: n, color: Tokens.of(context).accent),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  )
                : const SizedBox.shrink(),
          ),
          TintButton(
            label: _quick ? 'در حال آماده‌سازی…' : 'ثبت سریع',
            icon: CupertinoIcons.bolt_fill,
            busy: _quick,
            // Beside the requests button there's room only for the bolt.
            compact: PrefsScope.of(context).on(Exp.requestsInCalendar),
            onTap: () => _quickFill(s),
          ),
        ],
      ),
      children: [
        // A swipe across the month moves it a period, as the arrows do; under it, the shell's swipe
        // moves to the next tab.
        SwipeStep(
          onStep: (by) => _shift(s, by),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 380),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, a) {
              // The next period comes in from the side it lies on (the left, in RTL) and the one shown
              // leaves the other way, as a page turned.
              final rtl = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
              final incoming = child.key == ValueKey(p);
              final from = (incoming ? -.14 : .14) * _dir * rtl;
              return FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: Offset(from, 0), end: Offset.zero).animate(a),
                  child: child,
                ),
              );
            },
            child: m == null
                ? KeyedSubtree(
                    key: ValueKey(p),
                    child: p != null && s.monthOf(p) == null && s.today != null
                        ? const Problem('این دوره هنوز خوانده نشده؛ برای خواندنش، صفحه را پایین بکش.')
                        : const Loading(),
                  )
                : KeyedSubtree(
                    key: ValueKey(p),
                    // The two layouts trade places in a cross-fade, the one coming in rising a little.
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 320),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
                      transitionBuilder: (child, a) => FadeTransition(
                        opacity: a,
                        child: ScaleTransition(
                          scale: Tween(begin: .97, end: 1.0).animate(a),
                          alignment: Alignment.topCenter,
                          child: child,
                        ),
                      ),
                      child: prefs.calendarTable
                          ? CalendarTable(
                              key: const ValueKey('table'),
                              month: m,
                              search: _search,
                              filter: _filter,
                              onFilter: (f) => setState(() => _filter = f),
                              onTap: _open,
                              onLong: (d) => _menu(context, d),
                            )
                          : _MonthGrid(
                              key: const ValueKey('grid'),
                              month: m,
                              onTap: _open,
                              onLong: (d) => _menu(context, d),
                            ),
                    ),
                  ),
          ),
        ),
        if (m != null) Foot(_foot(m)),
      ],
    );

    return PopScope(
      canPop: !open,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: Stack(
        children: [
          month,
          if (open && m != null)
            AnimatedBuilder(
              animation: _panel,
              builder: (context, child) {
                final v = _panel.value;
                return IgnorePointer(
                  ignoring: v < .5,
                  child: Stack(
                    children: [
                      // The month folds into its week: a backdrop over it fades in.
                      Positioned.fill(
                        child: Opacity(
                          opacity: v.clamp(0, 1),
                          child: ColoredBox(color: t.bg),
                        ),
                      ),
                      Positioned(
                        top: top + 46,
                        left: 16,
                        right: 16,
                        child: Opacity(
                          opacity: v.clamp(0, 1),
                          child: Transform.translate(
                            offset: Offset(0, (1 - v) * -20),
                            child: _WeekHeader(
                              month: m,
                              sel: _sel!,
                              onSelect: (d) => setState(() => _sel = d),
                              onStep: (by) => _shiftWeek(m, by),
                              dir: _weekDir,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: top + 6,
                        left: 16,
                        right: 16,
                        height: 44,
                        child: Opacity(
                          opacity: v.clamp(0, 1),
                          child: Row(
                            children: [
                              GlassCapsule(
                                children: [
                                  GlassItem(
                                    label: 'هفته قبل',
                                    onTap: () => _shiftWeek(m, -1),
                                    child: const Icon(CupertinoIcons.chevron_right),
                                  ),
                                  GlassItem(label: 'برگشت به ماه', onTap: _close, child: const Text('ماه')),
                                  GlassItem(
                                    label: 'هفته بعد',
                                    onTap: () => _shiftWeek(m, 1),
                                    child: const Icon(CupertinoIcons.chevron_left),
                                  ),
                                ],
                              ),
                              const Spacer(),
                            ],
                          ),
                        ),
                      ),
                      Positioned(top: top + 232 + (1 - v) * 700, left: 8, right: 8, bottom: 8, child: child!),
                    ],
                  ),
                );
              },
              child: DayPanel(
                key: ValueKey(_sel!.date),
                day: _sel!,
                onClose: _close,
                onDrag: (dy) => _panel.value = (_panel.value - dy / 700).clamp(0.0, 1.2),
                onRelease: (vy) => vy > 600 || _panel.value < .7 ? _close() : _open(_sel!),
              ),
            ),
        ],
      ),
    );
  }

  String _range(Month m) {
    final a = m.start, b = m.end;
    if (a.month == b.month) return '${fa(a.day)} تا ${fa(b.day)} ${monthName(a.month)}';
    return '${dayMonth(a)} تا ${dayMonth(b)}';
  }

  String _foot(Month m) {
    final unsettled = unsettledText(m, AppScope.read(context).status?.policy ?? const Policy());
    final table = PrefsScope.of(context).calendarTable;
    return '${unsettled == null ? '' : '$unsettled '}${table ? 'ردیفی' : 'روزی'} را بزن تا جزئیاتش زیر تقویم باز شود؛ نگهش داری، درخواست‌ها می‌آیند.';
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({super.key, required this.month, required this.onTap, required this.onLong});
  final Month month;
  final ValueChanged<DaySummary> onTap;
  final ValueChanged<DaySummary> onLong;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final days = month.days;
    if (days.isEmpty) return const Problem('این دوره روزی ندارد.');
    final lead = weekColumn(days.first.weekday);
    final cells = <DaySummary?>[for (var i = 0; i < lead; i++) null, ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
      decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(26)),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Row(
              children: [
                for (final l in weekLetters)
                  Expanded(
                    child: Text(l, textAlign: TextAlign.center, style: Type.cap(t)),
                  ),
              ],
            ),
          ),
          for (var r = 0; r < cells.length ~/ 7; r++)
            Padding(
              padding: EdgeInsets.only(top: r == 0 ? 0 : 3),
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++) ...[
                    if (c > 0) const SizedBox(width: 3),
                    Expanded(
                      child: cells[r * 7 + c] == null
                          ? const SizedBox(height: 64)
                          : _Cell(day: cells[r * 7 + c]!, index: r * 7 + c, onTap: onTap, onLong: onLong),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.day, required this.index, required this.onTap, required this.onLong});
  final DaySummary day;
  final int index;
  final ValueChanged<DaySummary> onTap;
  final ValueChanged<DaySummary> onLong;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final off = day.state.off || !day.workday;
    final future = day.state.future && !day.isToday;
    final hrs = dayHours(day);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + index * 14),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.scale(scale: .85 + .15 * v, child: child),
      ),
      child: Semantics(
        label: '${longDate(day.jalali, day.weekday)}، ${dayResult(day, es: AppScope.of(context).status?.es ?? false)}',
        button: true,
        child: Pressable(
          onTap: () => onTap(day),
          onLongPress: () => onLong(day),
          scale: .9,
          haptic: false,
          builder: (context, p) => Container(
            height: 64,
            padding: const EdgeInsets.only(top: 4),
            decoration: BoxDecoration(
              color: off ? t.fill2 : Color.lerp(const Color(0x00000000), t.fill2, p),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  alignment: Alignment.center,
                  decoration: day.isToday
                      ? BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: t.accent.withValues(alpha: .35),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        )
                      : null,
                  child: Text(
                    fa(day.jalali.day),
                    style: Type.body(
                      t,
                      size: 15,
                      w: day.isToday ? FontWeight.w800 : (future || off ? FontWeight.w500 : FontWeight.w600),
                      c: day.isToday ? const Color(0xFFFFFFFF) : (future || off ? t.label2 : t.label),
                    ).copyWith(height: 1.2),
                  ),
                ),
                const SizedBox(height: 3),
                Dot(day.isToday ? Tone.today : dayTone(day), size: 8),
                const SizedBox(height: 3),
                Text(
                  hrs,
                  maxLines: 1,
                  style: Type.body(
                    t,
                    size: 11,
                    w: FontWeight.w600,
                    c: day.isToday ? t.tint : t.label2,
                  ).copyWith(height: 1.2),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The week of the selected day (artboard 3's strip), with the title above it.
class _WeekHeader extends StatelessWidget {
  const _WeekHeader({
    required this.month,
    required this.sel,
    required this.onSelect,
    required this.onStep,
    required this.dir,
  });
  final Month month;
  final DaySummary sel;
  final ValueChanged<DaySummary> onSelect;

  /// The way the last step went: 1 to the next week, -1 to the one before.
  final int dir;

  /// A swipe across the week: the week before or after, as the arrows.
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final i = month.days.indexWhere((d) => d.date == sel.date);
    final start = i - weekColumn(sel.weekday);
    final week = [
      for (var k = 0; k < 7; k++) (start + k >= 0 && start + k < month.days.length) ? month.days[start + k] : null,
    ];
    final first = week.whereType<DaySummary>().first, last = week.whereType<DaySummary>().last;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('تقویم', style: Type.largeTitle(t)),
              Text(
                '${monthName(sel.jalali.month)} ${fa(sel.jalali.year)} · هفته ${fa(first.jalali.day)} تا ${dayMonth(last.jalali)}',
                style: Type.sub(t),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        SwipeStep(
          onStep: onStep,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
            decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(26)),
            // Another week slides in from the side it lies on, as the month does.
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.center, children: [...previous, ?current]),
              transitionBuilder: (child, a) {
                final rtl = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
                final from = (child.key == ValueKey(start) ? -.25 : .25) * dir * rtl;
                return FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(begin: Offset(from, 0), end: Offset.zero).animate(a),
                    child: child,
                  ),
                );
              },
              child: Row(
                key: ValueKey(start),
                children: [
                  for (var k = 0; k < 7; k++)
                    Expanded(
                      child: week[k] == null
                          ? const SizedBox(height: 62)
                          : GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                onSelect(week[k]!);
                              },
                              child: Column(
                                children: [
                                  Text(
                                    weekLetters[k],
                                    style: Type.body(t, size: 12, w: FontWeight.w600, c: t.label2),
                                  ),
                                  const SizedBox(height: 4),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 260),
                                    curve: Curves.easeOutBack,
                                    width: 32,
                                    height: 32,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: week[k]!.isToday ? t.accent : null,
                                      border: week[k]!.date == sel.date ? Border.all(color: t.accent, width: 2) : null,
                                    ),
                                    child: Text(
                                      fa(week[k]!.jalali.day),
                                      style: Type.body(
                                        t,
                                        size: 15,
                                        w: week[k]!.date == sel.date ? FontWeight.w800 : FontWeight.w600,
                                        c: week[k]!.isToday
                                            ? const Color(0xFFFFFFFF)
                                            : week[k]!.date == sel.date
                                            ? t.tint
                                            : (week[k]!.workday ? t.label : t.label2),
                                      ).copyWith(height: 1.2),
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Dot(week[k]!.isToday ? Tone.today : dayTone(week[k]!), size: 7),
                                ],
                              ),
                            ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
