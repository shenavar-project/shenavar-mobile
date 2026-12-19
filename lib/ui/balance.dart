/// تراز (artboard 6): the period's balance with a meter and what it takes to bring it to zero,
/// the two figures behind it, and every day as a bar against the required day, with the days left
/// at their target. The month is named once, in the toolbar's period control (asked 1405/09/22:
/// "more icons and visuals, less texts … you say the month more than once").
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'profile.dart';
import 'widgets.dart';
import 'words.dart';

class BalancePage extends StatefulWidget {
  const BalancePage({super.key});

  @override
  State<BalancePage> createState() => _BalancePageState();
}

class _BalancePageState extends State<BalancePage> {
  /// The way the last change of period went: 1 to a later one, -1 to an earlier one.
  int _dir = 1;

  void _show(Store s, (int, int) p) {
    final now = s.period;
    if (now == null || p == now) return;
    setState(() => _dir = (p.$1 * 12 + p.$2) > (now.$1 * 12 + now.$2) ? 1 : -1);
    s.showPeriod(p);
  }

  /// The periods to pick from: today's, the three after it (the calendar goes there too) and a year
  /// back; the one shown is kept in the list wherever it is.
  Future<void> _pickPeriod(BuildContext context, Store s) async {
    final tp = s.todayPeriod;
    if (tp == null) return;
    final periods = [for (var by = 3; by >= -9; by--) shiftPeriod(tp, by)];
    final shown = s.period;
    if (shown != null && !periods.contains(shown)) {
      periods
        ..add(shown)
        ..sort((a, b) => (b.$1 * 12 + b.$2) - (a.$1 * 12 + a.$2));
    }
    final picked = await showCupertinoModalPopup<(int, int)>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: CupertinoActionSheet(
          title: const Text('کدام دوره؟', style: TextStyle(fontFamily: Type.family)),
          actions: [
            for (final p in periods)
              CupertinoActionSheetAction(
                isDefaultAction: p == s.period,
                onPressed: () => Navigator.of(ctx).pop(p),
                child: Text(
                  '${periodTitle(p.$1, p.$2)}${p == tp ? ' · اکنون' : ''}',
                  style: const TextStyle(fontFamily: Type.family),
                ),
              ),
          ],
          cancelButton: CupertinoActionSheetAction(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('انصراف', style: TextStyle(fontFamily: Type.family)),
          ),
        ),
      ),
    );
    if (picked != null) _show(s, picked);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final m = s.current;
    final policy = s.status?.policy ?? const Policy();
    final p = s.period;
    final tp = s.todayPeriod;
    final isNow = p != null && p == tp;
    final past = p != null && tp != null && p.$1 * 12 + p.$2 < tp.$1 * 12 + tp.$2;
    // Ahead of today's period: weekends and holidays in it are `off`, not `future`, so the days alone can't tell.
    final ahead = p != null && tp != null && p.$1 * 12 + p.$2 > tp.$1 * 12 + tp.$2;
    final today = m?.days.where((d) => d.isToday).firstOrNull;
    final c = m?.catchUp;
    // The goal a day, drawn as the chart's dashed bars: only while a day can hold it.
    final target = isNow && c != null && c.reachable ? policy.required + c.perDay : null;
    // The period before, the list, the period after: as the calendar's arrows, any period either way.
    // The month is named here only (with its year when it isn't today's year), not again below.
    final capsule = GlassCapsule(
      children: [
        GlassItem(
          label: 'دوره قبل',
          onTap: p == null ? null : () => _show(s, shiftPeriod(p, -1)),
          child: const Icon(CupertinoIcons.chevron_right),
        ),
        GlassItem(
          label: 'انتخاب دوره',
          onTap: () => _pickPeriod(context, s),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: ScaleTransition(scale: Tween(begin: .8, end: 1.0).animate(a), child: child),
            ),
            child: Text(
              p == null ? 'دوره' : '${monthName(p.$2)}${tp != null && p.$1 != tp.$1 ? ' ${fa(p.$1)}' : ''}',
              key: ValueKey(p),
            ),
          ),
        ),
        GlassItem(
          label: 'دوره بعد',
          onTap: p == null ? null : () => _show(s, shiftPeriod(p, 1)),
          child: const Icon(CupertinoIcons.chevron_left),
        ),
      ],
    );
    // Counted up to yesterday: today's day isn't in the balance until it ends.
    final upTo = isNow && today != null && m!.days.indexOf(today) > 0 ? m.days[m.days.indexOf(today) - 1].jalali : null;
    return TabPage(
      title: 'تراز',
      gap: 14,
      lead: const ProfileButton(),
      trail: capsule,
      headerLines: [
        if (upTo != null)
          Semantics(
            label: 'حساب‌شده تا ${dayMonth(upTo)}',
            excludeSemantics: true,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(CupertinoIcons.clock, size: 14, color: t.label2),
                const SizedBox(width: 5),
                Text('تا ${dayMonth(upTo)}', style: Type.body(t, size: 14, c: t.label2)),
              ],
            ),
          ),
      ],
      children: [
        // Another period slides in from the side it lies on (the left, in RTL), as the calendar's month.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) =>
              Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
          transitionBuilder: (child, a) {
            final rtl = Directionality.of(context) == TextDirection.rtl ? 1 : -1;
            final from = (child.key == ValueKey((p, m == null)) ? -.12 : .12) * _dir * rtl;
            return FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: Offset(from, 0), end: Offset.zero).animate(a),
                child: child,
              ),
            );
          },
          child: m == null
              ? KeyedSubtree(key: ValueKey((p, true)), child: const Loading())
              : Column(
                  key: ValueKey((p, false)),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Entrance(
                      index: 0,
                      child: _Hero(m: m, policy: policy, isNow: isNow, past: past, ahead: ahead),
                    ),
                    // Incomplete days and late days counted whole: the balance isn't final yet (1405/09/25).
                    if (unsettledText(m, policy) case final note?) ...[
                      const SizedBox(height: 10),
                      Entrance(index: 1, child: _Unsettled(note)),
                    ],
                    const SizedBox(height: 10),
                    Entrance(index: 1, child: _Stats(m: m)),
                    const SizedBox(height: 18),
                    Entrance(
                      index: 2,
                      child: Section(
                        cap: 'کارکرد روزانه',
                        // A swipe across the period's days moves it a period; elsewhere, to the next tab.
                        child: SwipeStep(
                          onStep: (by) => _show(s, shiftPeriod(p!, by)),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
                            decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(26)),
                            child: _Chart(m: m, policy: policy, target: target, today: s.today),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

/// The period at a glance: the balance (its sign, color and arrow say which way), a meter of the
/// worked time and leave against the required, the terms of that required, and what it takes to
/// bring the period to zero as two chips.
class _Hero extends StatelessWidget {
  const _Hero({required this.m, required this.policy, required this.isNow, required this.past, required this.ahead});
  final Month m;
  final Policy policy;
  final bool isNow, past, ahead;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final tt = m.totals;
    final c = m.catchUp;
    final required = tt.countedDays * policy.required;
    final credited = required - tt.balance;
    final notStarted = ahead;
    final (color, icon, word) = notStarted
        ? (t.label2, CupertinoIcons.hourglass, 'هنوز شروع نشده')
        : tt.balance > 0
        ? (t.orange, CupertinoIcons.arrow_down, 'کسری')
        : tt.balance < 0
        ? (t.green, CupertinoIcons.arrow_up, 'اضافه‌کار')
        : (t.label2, CupertinoIcons.checkmark, 'صفر');
    final chips = <Widget>[
      if (notStarted)
        _Chip(CupertinoIcons.hourglass, 'هنوز شروع نشده', t.label2)
      else if (past)
        _Chip(CupertinoIcons.lock_fill, 'بسته شد', t.label2)
      else if (isNow && c != null && c.perDay > 0) ...[
        if (c.reachable)
          _Chip(
            CupertinoIcons.timer,
            'روزی +${span(c.perDay)}',
            t.accent,
            label: 'روزی ${spanWords(c.perDay)} بیشتر بمان',
          )
        else
          _Chip(CupertinoIcons.exclamationmark_triangle_fill, 'با ماندن به صفر نمی‌رسد', t.red),
        _Chip(CupertinoIcons.calendar, '${fa(c.daysLeft)} روز مانده', t.label2),
      ] else if (isNow && tt.balance > 0)
        _Chip(CupertinoIcons.calendar, 'روز کاری نمانده', t.label2),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            label: 'تراز دوره ${balance(tt.balance)}، $word',
            excludeSemantics: true,
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .15)),
                  child: Icon(icon, size: 22, color: color),
                ),
                const SizedBox(width: 12),
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: tt.balance.toDouble()),
                    duration: still ? Duration.zero : const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Text(
                      balance(v.round()),
                      style: Type.body(
                        t,
                        size: 40,
                        w: FontWeight.w800,
                        c: tt.balance == 0 ? t.label : color,
                      ).copyWith(height: 1.15),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (required > 0) ...[
            const SizedBox(height: 14),
            _Meter(value: credited, of: required, color: tt.balance > 0 ? t.orange : t.green),
            const SizedBox(height: 8),
            Semantics(
              label:
                  'کارکرد و مرخصی ${span(credited)} از ${span(required)}، ${fa(tt.countedDays)} روز هر روز ${span(policy.required)}',
              excludeSemantics: true,
              child: Row(
                children: [
                  Icon(CupertinoIcons.briefcase, size: 14, color: t.label2),
                  const SizedBox(width: 5),
                  Text('${span(credited)} از ${span(required)}', style: Type.body(t, size: 13, c: t.label2)),
                  const Spacer(),
                  Text(
                    '${fa(tt.countedDays)} روز × ${span(policy.required)}',
                    style: Type.body(t, size: 13, c: t.label3),
                  ),
                ],
              ),
            ),
          ],
          if (chips.isNotEmpty) ...[const SizedBox(height: 12), Wrap(spacing: 8, runSpacing: 8, children: chips)],
        ],
      ),
    );
  }
}

/// The worked time and leave against the required, filling from the start side.
class _Meter extends StatelessWidget {
  const _Meter({required this.value, required this.of, required this.color});
  final int value, of;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final f = of <= 0 ? 0.0 : (value / of).clamp(0.0, 1.0);
    return SizedBox(
      height: 10,
      child: DecoratedBox(
        decoration: BoxDecoration(color: t.fill, borderRadius: BorderRadius.circular(5)),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: f),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => FractionallySizedBox(
            alignment: AlignmentDirectional.centerStart,
            widthFactor: v,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                gradient: LinearGradient(
                  begin: AlignmentDirectional.centerStart,
                  end: AlignmentDirectional.centerEnd,
                  colors: [Color.lerp(color, const Color(0xFFFFFFFF), .25)!, color],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A short fact with its symbol: the symbol in [color], the words in the label color.
class _Chip extends StatelessWidget {
  const _Chip(this.icon, this.text, this.color, {this.label});
  final IconData icon;
  final String text;
  final Color color;

  /// What a screen reader says, when the words shown are shorter than a sentence.
  final String? label;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Semantics(
      label: label ?? text,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(color: t.fill2, borderRadius: BorderRadius.circular(14)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 6),
            Text(text, style: Type.body(t, size: 13, w: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Why the balance isn't final yet, under the hero: incomplete days counted only by what is whole
/// in them, and late days counted whole until a leave (1405/09/25).
class _Unsettled extends StatelessWidget {
  const _Unsettled(this.text);
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(22)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CupertinoIcons.exclamationmark_triangle_fill, size: 16, color: t.orange),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: Type.body(t, size: 14, c: t.label)),
          ),
        ],
      ),
    );
  }
}

/// The two figures the balance is made of: the deficit (and the part of it from the fixed hours)
/// and the overtime, each with its days.
class _Stats extends StatelessWidget {
  const _Stats({required this.m});
  final Month m;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final tt = m.totals;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: _Stat(
              icon: CupertinoIcons.arrow_down,
              color: t.orange,
              name: 'کسری',
              value: tt.grossDeficit,
              days: tt.deficitDays,
              extra: tt.corePenalty > 0
                  ? Row(
                      children: [
                        Icon(CupertinoIcons.exclamationmark_circle_fill, size: 12, color: t.red),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            '${span(tt.corePenalty)} ساعت ثابت',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Type.body(t, size: 12, c: t.label2),
                          ),
                        ),
                      ],
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _Stat(
              icon: CupertinoIcons.arrow_up,
              color: t.green,
              name: 'اضافه‌کار',
              value: tt.grossOvertime,
              days: tt.overtimeDays,
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.icon,
    required this.color,
    required this.name,
    required this.value,
    required this.days,
    this.extra,
  });
  final IconData icon;
  final Color color;
  final String name;
  final int value, days;
  final Widget? extra;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(22)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: .15)),
                child: Icon(icon, size: 14, color: color),
              ),
              const SizedBox(width: 8),
              Text(name, style: Type.body(t, size: 13, c: t.label2)),
              const Spacer(),
              Text('${fa(days)} روز', style: Type.body(t, size: 13, c: t.label3)),
            ],
          ),
          const SizedBox(height: 4),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            transitionBuilder: (c, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .3), end: Offset.zero).animate(a),
                child: c,
              ),
            ),
            child: Text(
              span(value),
              key: ValueKey(value),
              style: Type.body(t, size: 24, w: FontWeight.w800).copyWith(height: 1.3),
            ),
          ),
          ?extra,
        ],
      ),
    );
  }
}

class _Bar {
  const _Bar(this.day, this.minutes, this.tone, this.title, {this.target = false});
  final DaySummary day;
  final int minutes;
  final Tone tone;
  final String title;
  final bool target;
}

class _Chart extends StatefulWidget {
  const _Chart({required this.m, required this.policy, required this.target, required this.today});
  final Month m;
  final Policy policy;
  final int? target;
  final Today? today;

  @override
  State<_Chart> createState() => _ChartState();
}

class _ChartState extends State<_Chart> {
  int? _sel;

  List<_Bar> _bars() {
    final req = widget.policy.required;
    final out = <_Bar>[];
    for (final d in widget.m.days) {
      final s = d.state;
      final name = dayMonth(d.jalali);
      if (d.kind == DayKind.holiday) {
        out.add(_Bar(d, 18, Tone.holiday, '$name · ${d.holiday ?? 'تعطیل'}'));
      } else if (!d.workday) {
        continue;
      } else if (s.complete) {
        final b = s.breakdown!;
        // Entered after the core start: its hours, and the whole day the balance takes (1405/09/25).
        final taken = d.lateAbsent ? ' · در تراز ${resultText(s.counted!.result)} تا مرخصی' : '';
        out.add(_Bar(d, b.worked, dayTone(d), '$name · ${span(b.worked)} · ${resultText(b.result)}$taken'));
      } else if (s.dailyLeave) {
        out.add(_Bar(d, req, Tone.leave, '$name · مرخصی ${wholeDayName(d.leave)}'));
      } else if (d.isToday) {
        final b = widget.today?.ifOutNow;
        final w = b == null ? 0 : b.worked + b.early;
        out.add(_Bar(d, w, Tone.today, '$name · امروز ${span(w)} تا الان'));
      } else if (s.incomplete && s.counted != null) {
        // A past problem day: what the balance counted for it (asked 1405/09/25).
        final b = s.counted!;
        final until = d.lateAbsent ? ' تا مرخصی' : '';
        out.add(
          _Bar(d, b.worked, Tone.none, '$name · ${reasonText(s.reason, d.unpaired)} · ${resultText(b.result)}$until'),
        );
      } else if (s.incomplete) {
        out.add(_Bar(d, req, Tone.none, '$name · ${reasonText(s.reason, d.unpaired)}'));
      } else if (s.future && widget.target != null) {
        out.add(
          _Bar(
            d,
            widget.target!,
            Tone.today,
            'هدف ${span(widget.target!)}${d.kind == DayKind.telework ? ' · دورکاری' : ''}',
            target: true,
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final bars = _bars();
    final req = widget.policy.required;
    // The bars spring up with easeOutBack, about 10% past their height: the tallest gets that room,
    // or a long day (over 1.2 × the required) overflows the chart while it animates.
    final maxM = math.max(req * 1.2, bars.fold<int>(0, (a, b) => math.max(a, b.minutes)) * 1.1);
    const plot = 129.0; // the artboard's 150 pt chart, 21 for the labels
    double h(int m) => m / maxM * plot;
    final reqY = h(req);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: SizedBox(
            key: ValueKey(_sel),
            height: 22,
            child: _sel == null || _sel! >= bars.length
                ? const SizedBox.shrink()
                : Center(
                    child: Text(bars[_sel!].title, style: Type.body(t, size: 13, w: FontWeight.w600)),
                  ),
          ),
        ),
        SizedBox(
          height: 150,
          child: Stack(
            children: [
              // A gap after «۹ ساعت», or the line's first dash reads as a minus sign.
              Positioned(
                left: 48,
                right: 0,
                bottom: 19 + reqY,
                child: _Dashed(color: t.label3),
              ),
              Positioned(
                left: 0,
                bottom: 19 + reqY - 8,
                child: Text('${fa(req ~/ 60)} ساعت', style: Type.body(t, size: 11, c: t.label2)),
              ),
              Positioned(left: 0, right: 0, bottom: 19, child: Container(height: .5, color: t.sep)),
              Positioned.fill(
                left: 48,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < bars.length; i++)
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _sel = _sel == i ? null : i);
                        },
                        child: SizedBox(
                          width: 12,
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              TweenAnimationBuilder<double>(
                                tween: Tween(begin: 0, end: h(bars[i].minutes)),
                                duration: Duration(milliseconds: 600 + i * 35),
                                curve: Curves.easeOutBack,
                                builder: (context, v, _) => AnimatedScale(
                                  duration: const Duration(milliseconds: 200),
                                  scale: _sel == i ? 1.25 : 1,
                                  alignment: Alignment.bottomCenter,
                                  child: _BarBox(
                                    height: math.min(math.max(2, v), plot),
                                    tone: bars[i].tone,
                                    target: bars[i].target,
                                    noted: bars[i].day.noted,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 4),
                              SizedBox(
                                height: 15,
                                // Every other date when they are many, so they don't collide; the
                                // selected one and today always.
                                child: Text(
                                  bars.length <= 16 || i.isEven || _sel == i || bars[i].day.isToday
                                      ? fa(bars[i].day.jalali.day)
                                      : '',
                                  maxLines: 1,
                                  overflow: TextOverflow.visible,
                                  softWrap: false,
                                  style: Type.body(t, size: 10, c: _sel == i ? t.tint : t.label2).copyWith(height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Container(height: .5, color: t.sep, margin: const EdgeInsets.only(top: 10, bottom: 10)),
        // Only the kinds of day this period has, so the key stays short.
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            for (final (tones, name) in const [
              ({Tone.ok}, 'کامل'),
              ({Tone.deficit}, 'کسری'),
              ({Tone.coreDeficit}, 'کسری ساعت ثابت'),
              ({Tone.remote, Tone.remoteNoted}, 'دورکاری'),
              ({Tone.leave}, 'مرخصی'),
              ({Tone.holiday}, 'تعطیل'),
              ({Tone.none}, 'حساب‌نشده'),
            ])
              if (bars.any((b) => !b.target && tones.contains(b.tone))) St(tones.first, name),
            if (bars.any((b) => b.day.noted)) const St(Tone.noted, 'از یادداشت'),
            if (widget.target != null) St(Tone.today, 'هدف ${span(widget.target!)}'),
          ],
        ),
      ],
    );
  }
}

class _BarBox extends StatelessWidget {
  const _BarBox({required this.height, required this.tone, required this.target, required this.noted});
  final double height;
  final Tone tone;
  final bool target, noted;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final color = tone.color(t);
    const shape = BorderRadius.vertical(top: Radius.circular(4), bottom: Radius.circular(2));
    if (target || tone == Tone.none) {
      return CustomPaint(
        painter: _DashedBox(color: target ? t.accent : t.gray, width: target ? 1 : 1.5),
        child: SizedBox(width: 10, height: height),
      );
    }
    return Container(
      width: 10,
      height: height,
      decoration: BoxDecoration(
        borderRadius: shape,
        color: color,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, const Color(0xFFFFFFFF), .18)!, color],
        ),
      ),
      foregroundDecoration: noted
          ? BoxDecoration(
              borderRadius: shape,
              border: Border.all(color: t.label2, width: 1),
            )
          : null,
    );
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _DashLine(color), size: const Size(double.infinity, 1));
}

class _DashLine extends CustomPainter {
  _DashLine(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 3, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashLine o) => o.color != color;
}

class _DashedBox extends CustomPainter {
  _DashedBox({required this.color, required this.width});
  final Color color;
  final double width;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndCorners(
          Offset.zero & size,
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
          bottomLeft: const Radius.circular(2),
          bottomRight: const Radius.circular(2),
        ),
      );
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 5) {
        canvas.drawPath(m.extractPath(d, math.min(d + 3, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBox o) => o.color != color;
}
