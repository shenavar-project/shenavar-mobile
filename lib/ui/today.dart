/// امروز (artboard 1): when can I leave and the ring of the day, today's punches with noting,
/// then only what needs the user (an occasion, birthdays, the women's day, remote days the system
/// lacks), leaving now with its formula, the period's catch-up, and this week.
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/prefs.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'forms.dart' show push;
import 'problems.dart' show ProblemsPage, IssueItem;
import 'profile.dart';
import 'party.dart';
import 'request_form.dart';
import 'time_sheet.dart';
import 'update.dart';
import 'widgets.dart';
import 'words.dart';

class TodayPage extends StatefulWidget {
  const TodayPage({super.key});
  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> {
  bool _partied = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final today = s.today;
    final policy = s.status?.policy ?? const Policy();
    if (!_partied && s.profile != null && today != null) {
      _partied = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) partyIfDue(context);
      });
    }
    return TabPage(
      title: 'امروز',
      lead: const ProfileButton(),
      headerLines: [SyncLine(store: s)],
      children: today == null
          ? [s.error == null ? const Loading() : Problem(s.error!)]
          : [
              _Hero(today: today, policy: policy),
              _Punches(today: today),
              if (PrefsScope.of(context).on(Exp.problemsInToday)) _Issues(store: s),
              ..._alerts(context, s, today),
              _Times(today: today, month: s.monthOf(s.todayPeriod!), policy: policy),
              _Week(today: today, month: s.monthOf(s.todayPeriod!)),
            ],
    );
  }

  /// Only what needs the user: today's occasion, birthdays, the women's day, remote days the
  /// system lacks. Nothing when all is well.
  List<Widget> _alerts(BuildContext context, Store s, Today today) {
    final t = Tokens.of(context);
    final p = s.profile;
    final st = s.status;
    final out = <Widget>[];
    Widget line(String icon, String title, String? note, {VoidCallback? onTap, Color? tint, Widget? trailing}) =>
        Container(
          decoration: BoxDecoration(
            color: tint == null ? t.cell : Color.alphaBlend(tint.withValues(alpha: t.dark ? .18 : .1), t.cell),
            borderRadius: BorderRadius.circular(26),
          ),
          clipBehavior: Clip.antiAlias,
          child: GRow(
            onTap: onTap,
            chevron: onTap != null && trailing == null,
            trailing: trailing,
            leading: Row(
              children: [
                Text(icon, style: const TextStyle(fontSize: 24)),
                const SizedBox(width: 12),
                Expanded(
                  child: Stacked(title, note, titleStyle: Type.body(t, w: FontWeight.w600)),
                ),
              ],
            ),
          ),
        );
    final update = s.updater.found;
    if (update != null) {
      out.add(
        line(
          '🆕',
          'نسخه ${fa(update.version)} آمده',
          s.updater.pageOnly ? 'تازه‌هایش را ببین؛ فایلش در صفحه‌ی انتشار است' : 'تازه‌هایش را ببین و نصبش کن',
          tint: t.accent,
          onTap: () => openUpdate(context),
        ),
      );
    }
    if (p != null && p.occasionsToday.isNotEmpty) {
      out.add(line('✨', p.occasionsToday.join('، '), 'مناسبت امروز، طبق سامانه', tint: t.accent));
    }
    if (p != null && p.birthdayToday && (st?.notifyOwnBirthday ?? true)) {
      out.add(line('🎉', 'تولدت مبارک!', 'جشن کوچکت اینجاست.', tint: t.accent, onTap: () => showOwnBirthday(context)));
    }
    if (p != null && p.birthdaysToday.isNotEmpty) {
      out.add(
        line(
          '🎂',
          'تولد ${p.birthdaysToday.join('، ')}',
          'یک پیام آماده برای تبریک',
          onTap: () => showColleagues(context),
        ),
      );
    }
    final ahead = st?.birthdayDaysBefore ?? 0;
    final soon = [
      for (final u in p?.upcoming ?? const [])
        if (u.days > 0 && u.days <= ahead) u,
    ];
    if (soon.isNotEmpty) {
      out.add(
        line(
          '🎈',
          'تولدهای پیش رو',
          soon.map((u) => '${u.name}، ${u.days == 1 ? 'فردا' : '${fa(u.days)} روز دیگر'}').join(' · '),
        ),
      );
    }
    final w = s.womenDayDue;
    if (w != null) {
      final left = (w['left'] as num?)?.toInt() ?? 0;
      out.add(
        line(
          '🪷',
          'روز بانوان این دوره مانده',
          left <= 1 ? 'دوره امروز تمام می‌شود.' : '${fa(left)} روز تا پایان دوره.',
          tint: t.purple,
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CupertinoButton(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(44, 44),
                onPressed: () async {
                  await s.api.closeWomenDay(w['key'] as String);
                  s.womenDayDue = null;
                  s.touch();
                },
                child: Text('بعداً', style: Type.body(t, size: 15, c: t.label2)),
              ),
              Btn(
                'درخواست',
                small: true,
                onTap: () => openRequestForm(context, kind: ReqKind.wholeDay, leaveKind: 'women'),
              ),
            ],
          ),
        ),
      );
    }
    final remote = s.issues.where((i) => i.kind == 'remote_not_entered').length;
    if (remote > 0) {
      out.add(
        line(
          '🏠',
          remote == 1 ? 'یک روز دورکاری در سامانه نیست' : '${fa(remote)} روز دورکاری در سامانه نیست',
          'از یادداشتت به سامانه بفرست.',
          tint: t.teal,
          onTap: () => s.tab.value = 3,
        ),
      );
    }
    return out;
  }
}

/// The sync state under a title: a dot and where the data comes from.
class SyncLine extends StatelessWidget {
  const SyncLine({super.key, required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final st = store.status;
    final String text;
    final Tone tone;
    if (store.syncing) {
      return Row(
        children: [
          const CupertinoActivityIndicator(radius: 6),
          const SizedBox(width: 6),
          Text('در حال همگام‌سازی…', style: Type.body(Tokens.of(context), size: 13, c: Tokens.of(context).label2)),
        ],
      );
    }
    if (store.api.isDemo) {
      text =
          'نسخه نمایشی · داده‌های ${monthName(store.today?.jalali.month ?? 7)} ${fa(store.today?.jalali.year ?? 1405)}';
      tone = Tone.today;
    } else if (store.error != null) {
      text = 'بیرون از شبکه دفتر · ${store.error}';
      tone = Tone.off;
    } else if (st?.lastSync != null) {
      final d = DateTime.fromMillisecondsSinceEpoch(st!.lastSync! * 1000);
      text = 'همگام‌شده ${clock(d.hour * 60 + d.minute)} · در شبکه دفتر';
      tone = Tone.ok;
    } else {
      text = 'هنوز همگام نشده';
      tone = Tone.none;
    }
    return St(tone, text);
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.today, required this.policy});
  final Today today;
  final Policy policy;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final (title, sub) = headline(today);
    // The ring: time credited so far out of the required day; past it, a second lap of
    // overtime (the desktop's `Ring::of`). While still in, an early exit isn't charged yet.
    final done = today.exit.state == 'done' ? today.exit.breakdown : null;
    final b = done ?? today.ifOutNow;
    final credited = b == null ? 0 : math.max(0, b.worked + (done == null ? b.early : 0));
    final req = math.max(1, policy.required);
    final share = credited / req;
    final over = credited - policy.required;
    final pct = (share * 100).round();
    var line = '${longDate(today.jalali, today.weekday)} · ${kindText(today.kind)}';
    if (today.assumedIn != null) line += ' · از یادداشت خودت';
    return Group(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line, style: Type.sub(t)),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 320),
              child: Text(
                title,
                key: ValueKey(title),
                style: Type.body(t, size: 24, w: FontWeight.w800),
              ),
            ),
            if (sub.isNotEmpty) Text(sub, style: Type.sub(t)),
            // Where the leave time is: a late entry needs a leave, and a punch may have the wrong side.
            AnimatedSize(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              child: _Warnings(today: today, policy: policy),
            ),
            const SizedBox(height: 14),
            Center(
              child: Semantics(
                label:
                    '${spanWords(credited)} از ${spanWords(policy.required)}، ${fa(pct)} درصد${over > 0 ? '، ${spanWords(over)} اضافه‌کار' : ''}',
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: share),
                  duration: const Duration(milliseconds: 1400),
                  curve: Curves.easeOutCubic,
                  builder: (context, v, _) => SizedBox.square(
                    dimension: 176,
                    child: CustomPaint(
                      painter: _RingPainter(share: v, track: t.fill, lap: t.accent, over: t.green),
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              span((credited * (share == 0 ? 1 : v / share)).round()),
                              style: Type.body(t, size: 36, w: FontWeight.w800).copyWith(height: 1.15),
                            ),
                            Text(
                              over > 0
                                  ? '${percent(pct)} · ${span(over)} اضافه‌کار'
                                  : 'از ${span(policy.required)} · ${percent(pct)}',
                              style: Type.body(t, size: 13, c: t.label2),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            // A key only when the ring has two colors to tell apart; its middle already says
            // «از ۹:۰۰».
            if (over > 0) ...[
              const SizedBox(height: 12),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [St(Tone.presence, 'کارکرد'), SizedBox(width: 16), St(Tone.ok, 'اضافه‌کار')],
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// What Today must say beside its leave time (1405/09/25): an entry after the core start with no
/// leave reaching it (the core's `needs_leave` note), a break with no leave over it (`long_gap`), and two entries without an exit (or two exits
/// without an entry), which the system likely recorded the wrong way round.
class _Warnings extends StatelessWidget {
  const _Warnings({required this.today, required this.policy});
  final Today today;
  final Policy policy;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final late = today.notes.where((n) => n['note'] == 'needs_leave').firstOrNull;
    final gap = today.notes.where((n) => n['note'] == 'long_gap').firstOrNull;
    final wrongSide = wrongSideText(today.unpaired);
    if (late == null && gap == null && wrongSide == null) return const SizedBox(width: double.infinity);
    final p = s.todayPeriod;
    final day = p == null ? null : s.monthOf(p)?.days.where((d) => d.isToday).firstOrNull;
    Widget line(IconData icon, Color color, String text, {Widget? action}) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(text, style: Type.body(t, size: 14, c: t.label)),
                ?action,
              ],
            ),
          ),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (late != null)
          line(
            CupertinoIcons.clock_fill,
            t.red,
            'ورودت ${clock((late['at'] as num).toInt())} بود، بعد از ${clock(policy.coreStart)}: امروز مرخصی می‌خواهد.'
            '${policy.lateEntryAbsent ? ' وگرنه کل روز کسری حساب می‌شود.' : ''}',
            action: day == null || s.status?.canSubmit == false
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    onPressed: () => openLateLeave(context, day, policy),
                    child: Text('درخواست مرخصی…', style: Type.body(t, size: 14, c: t.accent)),
                  ),
          ),
        // A break longer than the free gap with no leave over it (1405/09/25).
        if (gap != null)
          line(
            CupertinoIcons.hourglass,
            t.orange,
            'از ${clock((gap['start'] as num).toInt())} تا ${clock((gap['end'] as num).toInt())} بیرون بودی، '
            'بیش از ${fa(policy.gapFree)} دقیقه: مرخصی ساعتی می‌خواهد.',
            action: day == null || s.status?.canSubmit == false
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 32),
                    onPressed: () => openRequestForm(
                      context,
                      kind: ReqKind.hourly,
                      day: day,
                      from: (gap['start'] as num).toInt(),
                      to: (gap['end'] as num).toInt(),
                    ),
                    child: Text('درخواست مرخصی…', style: Type.body(t, size: 14, c: t.accent)),
                  ),
          ),
        if (wrongSide != null) line(CupertinoIcons.arrow_right_arrow_left, t.orange, wrongSide),
      ],
    );
  }
}

/// The artboard's ring: r 74 on a 176 box, a 16 pt stroke from the top, running toward the
/// reading direction; the overtime lap in green over it, with a soft shadow at its head.
class _RingPainter extends CustomPainter {
  _RingPainter({required this.share, required this.track, required this.lap, required this.over});
  final double share;
  final Color track, lap, over;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    const r = 74.0;
    final rect = Rect.fromCircle(center: c, radius: r);
    Paint stroke(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(c, r, stroke(track)..strokeCap = StrokeCap.butt);
    // Counter-clockwise from the top: right to left, as the artboard's scaleX(-1).
    const start = -math.pi / 2;
    final first = math.min(share, 1.0);
    if (first > 0) {
      canvas.drawArc(
        rect,
        start,
        -2 * math.pi * first,
        false,
        stroke(lap)
          ..shader = SweepGradient(
            startAngle: 0,
            endAngle: 2 * math.pi,
            colors: [lap, Color.lerp(lap, const Color(0xFFFFFFFF), .18)!, lap],
            transform: const GradientRotation(-math.pi / 2),
          ).createShader(rect),
      );
    }
    final second = (share - 1).clamp(0.0, 1.0);
    if (second > 0) {
      canvas.drawArc(
        rect.shift(const Offset(0, 1.5)),
        start,
        -2 * math.pi * second,
        false,
        stroke(const Color(0x59000000))..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawArc(rect, start, -2 * math.pi * second, false, stroke(over));
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.share != share || o.lap != lap || o.track != track;
}

class _Punches extends StatefulWidget {
  const _Punches({required this.today});
  final Today today;

  @override
  State<_Punches> createState() => _PunchesState();
}

class _PunchesState extends State<_Punches> {
  bool _busy = false;

  /// Now: the tray's checks and wording (`note_now`).
  Future<void> _now({required bool arrival}) async {
    final s = AppScope.read(context);
    final d = widget.today;
    // What to put back on «برگرداندن»: the other side stays as it was.
    final keepIn = d.assumedIn, keepOut = d.assumedOut;
    setState(() => _busy = true);
    final why = await s.noteNow(arrival: arrival, announce: false);
    if (why != null && mounted) _toast(context, why);
    if (why == null) {
      HapticFeedback.mediumImpact();
      if (mounted) {
        // The overlay outlives this row (it can go once the system has the punch).
        final overlay = Overlay.of(context, rootOverlay: true).context;
        showToast(
          context,
          () {
            final at = arrival ? s.today?.assumedIn : s.today?.assumedOut;
            return '${arrival ? 'ورود' : 'خروج'}${at == null ? '' : ' ${clock(at)}'} یادداشت شد';
          }(),
          action: 'برگرداندن',
          onAction: () async {
            try {
              await s.note(d.jalali, arrival: arrival ? null : keepIn, departure: arrival ? keepOut : null);
            } on ApiError catch (e) {
              if (overlay.mounted) _toast(overlay, e.message);
            }
          },
        );
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _note({int? arrival, int? departure}) async {
    final s = AppScope.read(context);
    setState(() => _busy = true);
    try {
      await s.note(widget.today.jalali, arrival: arrival, departure: departure);
      HapticFeedback.mediumImpact();
    } on ApiError catch (e) {
      if (mounted) _toast(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final d = widget.today;
    final ins = d.punches.where((p) => p.isIn).toList();
    final outs = d.punches.where((p) => !p.isIn).toList();
    final workday = d.kind == DayKind.work || d.kind == DayKind.telework;
    final needIn = ins.isEmpty && d.assumedIn == null;
    final needOut = outs.isEmpty && d.assumedOut == null;
    // As the desktop's Today (`ask_times`): noting is for before the system has today's punches
    // (the device's arrive late); once it has one, the core refuses a note (the tray's rule).
    final canNote = workday && (d.assumedIn != null || d.exit.state == 'no_punch_yet');
    final now = d.now;

    Widget timeRow(String label, List<Punch> system, int? noted, {String? note}) {
      final Widget right;
      if (system.isNotEmpty) {
        final p = system.last;
        right = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            St(approvalTone(p.status), p.source == 'device' ? 'دستگاه' : approvalText(p.status)),
            const SizedBox(width: 12),
            Text(clock(p.at), style: Type.body(t, w: FontWeight.w600)),
          ],
        );
      } else if (noted != null) {
        right = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const St(Tone.noted, 'یادداشت خودت'),
            const SizedBox(width: 12),
            Text(clock(noted), style: Type.body(t, w: FontWeight.w600)),
          ],
        );
      } else {
        right = const St(Tone.none, 'ثبت نشده');
      }
      return GRow(leading: Stacked(label, note), trailing: right);
    }

    final rows = <Widget>[
      timeRow('ورود', ins, d.assumedIn),
      timeRow(
        'خروج',
        outs,
        d.assumedOut,
        note: needOut && !needIn
            ? (now < (AppScope.read(context).status?.policy.coreEnd ?? 960)
                  ? 'رفتن قبل از ${clock(AppScope.read(context).status?.policy.coreEnd ?? 960)} دو بار کم می‌شود.'
                  : (canNote ? 'خروجت را بزن یا اینجا یادداشت کن.' : 'خروجت را با دستگاه بزن.'))
            : null,
      ),
    ];
    for (final l in d.leaves) {
      rows.add(
        GRow(leading: Stacked(l.kind.name, leaveWhen(l)), trailing: St(approvalTone(l.status), approvalText(l.status))),
      );
    }
    if (canNote && (needIn || needOut)) {
      rows.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Row(
            children: [
              Expanded(
                child: Btn(
                  _busy ? 'در حال یادداشت…' : '${needIn ? 'یادداشت ورود' : 'یادداشت خروج'} · ${clock(now)}',
                  primary: true,
                  onTap: _busy ? null : () => _now(arrival: needIn),
                ),
              ),
              const SizedBox(width: 10),
              Btn(
                'ساعت دیگر',
                onTap: _busy
                    ? null
                    : () async {
                        final m = await pickTime(
                          context,
                          title: needIn ? 'ساعت ورود' : 'ساعت خروج',
                          initial: needIn ? 480 : now,
                          note: 'فقط روی همین گوشی می‌ماند و به سامانه نمی‌رود.',
                        );
                        // The other side stays as it is (a departure alone is refused).
                        if (m != null) {
                          needIn
                              ? await _note(arrival: m, departure: d.assumedOut)
                              : await _note(arrival: d.assumedIn, departure: m);
                        }
                      },
              ),
            ],
          ),
        ),
      );
    }
    if (d.assumedIn != null || d.assumedOut != null) {
      rows.add(
        GRow(
          onTap: _busy ? null : () => _note(),
          leading: Text('پاک کردن یادداشت امروز', style: Type.body(t, c: t.red)),
        ),
      );
    }
    return Section(
      cap: 'ترددهای امروز',
      // Only while noting applies; once the system has today's punches, its times alone count.
      foot: canNote
          ? 'تا تردد دستگاه برسد، شناور با همین ساعت‌ها حساب می‌کند. یادداشت فقط روی همین گوشی می‌ماند و به سامانه نمی‌رود.'
          : null,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Group(children: rows),
      ),
    );
  }
}

class _Times extends StatelessWidget {
  const _Times({required this.today, required this.month, required this.policy});
  final Today today;
  final Month? month;
  final Policy policy;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final b = today.exit.state == 'done' || today.exit.state == 'day_off' ? null : today.ifOutNow;
    final rows = <Widget>[];
    if (b != null) {
      final terms = StringBuffer('${span(b.presence)} حضور');
      if (b.leave > 0) terms.write(' + ${span(b.leave)} مرخصی');
      if (b.late > 0) terms.write(' − ${span(b.late)} تأخیر بعد از ${clock(policy.coreStart)}');
      if (b.early > 0) terms.write(' − ${span(b.early)} زودتر از ${clock(policy.coreEnd)}');
      terms.write(' = ${span(b.worked)} کارکرد');
      if (b.doubled > 0) terms.write(' · کسری ساعت ثابت دو برابر');
      rows.add(
        GRow(
          leading: Stacked('اگر الان بروی (${clock(today.now)})', terms.toString()),
          trailing: St(
            b.result > 0 ? (b.core ? Tone.coreDeficit : Tone.deficit) : Tone.ok,
            resultText(b.result),
            style: Type.body(t, size: 15, w: FontWeight.w600),
          ),
        ),
      );
    }
    final c = month?.catchUp;
    rows.add(
      GRow(
        onTap: () => s.tab.value = 2,
        chevron: true,
        leading: c != null && c.perDay > 0
            ? Text.rich(
                TextSpan(
                  children: [
                    const TextSpan(text: 'روزی '),
                    TextSpan(
                      text: spanWords(c.perDay),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const TextSpan(text: ' بیشتر بمان تا تراز دوره صفر شود'),
                  ],
                ),
              )
            : Text('تراز ${periodTitle(today.jalali.year, today.jalali.month)} تا دیروز'),
        trailing: Directionality(
          textDirection: TextDirection.ltr,
          child: Text(balance(today.monthBalance), style: Type.body(t, size: 13, c: t.label2)),
        ),
      ),
    );
    return Group(children: rows);
  }
}

class _Week extends StatelessWidget {
  const _Week({required this.today, required this.month});
  final Today today;
  final Month? month;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final days = month?.days ?? const <DaySummary>[];
    final i = days.indexWhere((d) => d.isToday);
    if (i < 0) return const SizedBox.shrink();
    final start = i - weekColumn(today.weekday);
    final week = [
      for (var k = 0; k < 5; k++)
        if (start + k >= 0 && start + k < days.length) days[start + k],
    ];
    return Section(
      cap: 'این هفته',
      child: Group(
        children: [
          IntrinsicHeight(
            child: Row(
              children: [
                for (var k = 0; k < week.length; k++) ...[
                  if (k > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Container(width: .5, color: t.sep),
                    ),
                  Expanded(
                    child: _WeekCell(day: week[k], index: k),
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

class _WeekCell extends StatelessWidget {
  const _WeekCell({required this.day, required this.index});
  final DaySummary day;
  final int index;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final hrs = dayHours(day);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
      child: Column(
        children: [
          day.isToday
              ? Text(
                  'امروز',
                  style: Type.body(t, size: 13, w: FontWeight.w700, c: t.tint),
                )
              : Text(
                  '${weekdayName(day.weekday)} ${fa(day.jalali.day)}',
                  style: Type.note(t),
                  maxLines: 1,
                  overflow: TextOverflow.fade,
                  softWrap: false,
                ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: Duration(milliseconds: 500 + index * 90),
            curve: Curves.elasticOut,
            builder: (context, v, child) => Transform.scale(scale: v, child: child),
            child: Dot(day.isToday ? Tone.today : dayTone(day)),
          ),
          const SizedBox(height: 6),
          Text(
            hrs.isEmpty ? '–' : hrs,
            style: hrs.isEmpty ? Type.note(t) : Type.body(t, size: 13, w: FontWeight.w600),
            maxLines: 1,
          ),
        ],
      ),
    );
  }
}

void _toast(BuildContext context, String text) => showToast(context, text);

/// A short line that drops from the top in glass and leaves by itself.
///
/// With an [action] (e.g. «برگرداندن»), it stays longer and carries a button; pressing it runs
/// [onAction] once and takes the line away.
void showToast(BuildContext context, String text, {String? action, VoidCallback? onAction}) {
  final overlay = Overlay.of(context, rootOverlay: true);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (context) => _Toast(text: text, action: action, onAction: onAction, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

class _Toast extends StatefulWidget {
  const _Toast({required this.text, required this.onDone, this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;
  final VoidCallback onDone;
  @override
  State<_Toast> createState() => _ToastState();
}

class _ToastState extends State<_Toast> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _c.forward();
    // Long enough to read: a line that says why (ثبت سریع's skipped days) stays longer than «ذخیره شد».
    final read = (1600 + widget.text.length * 55).clamp(2600, 9000);
    Future<void>.delayed(Duration(milliseconds: widget.action == null ? read : math.max(read, 5000)), _leave);
  }

  Future<void> _leave() async {
    if (!mounted || _gone) return;
    _gone = true;
    await _c.reverse();
    widget.onDone();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final a = CurvedAnimation(parent: _c, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
    return Positioned(
      top: top + 8,
      left: 24,
      right: 24,
      child: AnimatedBuilder(
        animation: a,
        builder: (context, child) => Opacity(
          opacity: _c.value,
          child: Transform.translate(offset: Offset(0, (a.value - 1) * 40), child: child),
        ),
        child: GestureDetector(
          // A tap puts it away sooner.
          onTap: widget.action == null ? _leave : null,
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Glass(
              radius: 24,
              padding: widget.action == null
                  ? const EdgeInsets.symmetric(horizontal: 18, vertical: 12)
                  : const EdgeInsetsDirectional.fromSTEB(18, 6, 6, 6),
              child: widget.action == null
                  ? Text(
                      widget.text,
                      textAlign: TextAlign.center,
                      style: Type.body(t, size: 15, w: FontWeight.w600),
                    )
                  : Row(
                      children: [
                        Expanded(
                          child: Text(widget.text, style: Type.body(t, size: 15, w: FontWeight.w600)),
                        ),
                        Pressable(
                          semantics: widget.action,
                          scale: .94,
                          onTap: () {
                            if (_gone) return;
                            HapticFeedback.selectionClick();
                            widget.onAction?.call();
                            _leave();
                          },
                          builder: (context, p) => Container(
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: Color.lerp(t.fill, t.tint.withValues(alpha: .25), .5 + p * .5),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Text(
                              widget.action!,
                              style: Type.body(t, size: 15, w: FontWeight.w700, c: t.tint),
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// «مشکلات داخل امروز» (experiment): the period's issues under the ring, the first few with their
/// action, and the whole list a tap away.
class _Issues extends StatelessWidget {
  const _Issues({required this.store});
  final Store store;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final open = store.issues.where((i) => i.kind != 'pending_request').toList();
    return Section(
      cap: 'مشکلات دوره',
      child: AnimatedSize(
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: Group(
          children: [
            if (open.isEmpty)
              GRow(
                leading: Row(
                  children: [
                    Icon(CupertinoIcons.checkmark_seal_fill, size: 22, color: t.green),
                    const SizedBox(width: 10),
                    const Text('همه چیز مرتب است'),
                  ],
                ),
              ),
            for (final i in open.take(3)) IssueItem(issue: i),
            if (store.issues.isNotEmpty)
              GRow(
                leading: Text(
                  open.length > 3 ? 'همه‌ی مشکلات (${fa(open.length)})' : 'همه‌ی مشکلات و درخواست‌ها',
                  style: Type.body(t, c: t.tint),
                ),
                chevron: true,
                onTap: () => push(context, const ProblemsPage(pushed: true)),
              ),
          ],
        ),
      ),
    );
  }
}
