/// جزئیات روز (artboard 3): the day's glass panel under the week strip. Its result, where it came
/// from, the noted times (and sending them), the 8-to-17 timeline, every term of the formula
/// beside the system's own figure, and the requests that fit the day.
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'request_form.dart';
import 'requests.dart' show actOnPending;
import 'send.dart';
import 'time_sheet.dart';
import 'today.dart' show showToast;
import 'widgets.dart';
import 'words.dart';

class DayPanel extends StatefulWidget {
  const DayPanel({super.key, required this.day, required this.onClose, required this.onDrag, required this.onRelease});
  final DaySummary day;
  final VoidCallback onClose;
  final ValueChanged<double> onDrag;
  final ValueChanged<double> onRelease;

  @override
  State<DayPanel> createState() => _DayPanelState();
}

class _DayPanelState extends State<DayPanel> {
  late Future<DayDetail> _detail = AppScope.read(context).api.day(widget.day.jalali);

  Future<void> _note({int? arrival, int? departure, bool clear = false}) async {
    final s = AppScope.read(context);
    try {
      final d = clear
          ? await s.note(widget.day.jalali)
          : await s.note(widget.day.jalali, arrival: arrival, departure: departure);
      HapticFeedback.mediumImpact();
      setState(() => _detail = Future.value(d));
    } on ApiError catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(46),
      child: Glass(
        radius: 46,
        tint: t.sheet,
        blur: 30,
        child: Column(
          children: [
            // The grabber and the title bar drag the panel down to close it.
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (d) => widget.onDrag(d.delta.dy),
              onVerticalDragEnd: (d) => widget.onRelease(d.velocity.pixelsPerSecond.dy),
              child: Column(
                children: [
                  Container(
                    width: 36,
                    height: 5,
                    margin: const EdgeInsets.only(top: 7),
                    decoration: BoxDecoration(color: t.fill, borderRadius: BorderRadius.circular(3)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 6, 14, 0),
                    child: Row(
                      children: [
                        GlassButton(
                          label: 'بستن',
                          onTap: widget.onClose,
                          child: const Icon(CupertinoIcons.xmark, size: 18),
                        ),
                        Expanded(
                          child: Text(
                            'جزئیات روز',
                            textAlign: TextAlign.center,
                            style: Type.body(t, w: FontWeight.w700),
                          ),
                        ),
                        const SizedBox(width: 44),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder<DayDetail>(
                future: _detail,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return Padding(padding: const EdgeInsets.all(14), child: Problem('${snap.error}'));
                  }
                  if (!snap.hasData) return const Loading();
                  return _Body(detail: snap.data!, onNote: _note);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A leave the archive lists on one day only (its number on no other day).
bool _singleDay(Store s, Leave l) => l.id.isEmpty || (s.leaves?.leaves.where((x) => x.id == l.id).length ?? 1) <= 1;

class _Body extends StatelessWidget {
  const _Body({required this.detail, required this.onNote});
  final DayDetail detail;
  final Future<void> Function({int? arrival, int? departure, bool clear}) onNote;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final d = detail.day;
    // The formula shown: a complete day's own, or what the balance counted for an incomplete past
    // day from its whole pairs (asked 1405/09/25). A day counted whole for a late entry keeps its
    // own formula, and says what the balance took beside it.
    final partly = d.countedPartly;
    final b = d.state.breakdown ?? (partly ? d.state.counted : null);
    final whole = d.lateAbsent ? d.state.counted : null;
    final policy = detail.policy;
    final live = detail.punches.where((p) => p.status != Approval.rejected).toList();
    final notedIn = detail.noted.where((p) => p.isIn).firstOrNull;
    final notedOut = detail.noted.where((p) => !p.isIn).firstOrNull;
    final hasNotes = notedIn != null || notedOut != null;
    final noSystem = live.isEmpty;

    // Where the day's figure comes from.
    final (Tone srcTone, String source) = () {
      if (d.state.off) return (dayTone(d), d.holiday ?? kindText(d.kind));
      if (d.state.dailyLeave) return (Tone.leave, 'مرخصی ${wholeDayName(d.leave, es: s.status?.es ?? false)} · کل روز');
      if (d.noted && noSystem) return (Tone.remoteNoted, 'از ساعت‌های یادداشت‌شده · در سامانه نیست');
      // Entered after the core start: until a leave, the balance takes the whole day.
      if (whole != null) return (Tone.coreDeficit, 'در تراز: ${resultText(whole.result)}، تا مرخصی بگیری');
      if (d.state.incomplete) {
        final what = reasonText(d.state.reason, d.unpaired);
        if (!partly || b == null) return (Tone.none, what);
        // The headline already says what is missing: this line says what the balance took.
        final taken = 'در تراز: ${resultText(b.result)}';
        return (
          Tone.none,
          d.state.reason == 'invalid_leave' ? '$taken، بدون این مرخصی' : '$taken، فقط با جفت‌های کامل',
        );
      }
      if (d.state.future) return (Tone.hidden, 'هنوز نرسیده');
      // A complete work day with nothing punched: the core charged the whole day.
      if (d.state.complete && live.isEmpty && !hasNotes) {
        final rejected = detail.punches.isNotEmpty;
        return (
          dayTone(d),
          rejected ? 'ترددهای این روز رد شده‌اند · روز کاری بی‌تردد' : 'بدون تردد · روز کاری بی‌تردد',
        );
      }
      final from = live.any((p) => p.source == 'device') ? 'از تردد دستگاه' : 'از درخواست دستی';
      final st = live.any((p) => p.status == Approval.pending) ? 'در انتظار تأیید' : 'تأییدشده';
      final tone = dayTone(d);
      final lead = tone == Tone.coreDeficit ? 'کسری ساعت ثابت · ' : '';
      return (tone, '$lead$from، $st');
    }();

    final children = <Widget>[
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${longDate(d.jalali, d.weekday)} · ${kindText(d.kind)}', style: Type.sub(t)),
            Text(
              dayResult(d, es: s.status?.es ?? false),
              style: Type.body(t, size: 28, w: FontWeight.w800).copyWith(height: 1.35),
            ),
            if (srcTone != Tone.hidden || source.isNotEmpty) St(srcTone, source),
          ],
        ),
      ),
    ];

    // Two entries without an exit, or two exits without an entry: the system likely recorded one
    // the wrong way round; it is corrected there (report 1405/09/25).
    final wrongSide = wrongSideText(d.unpaired);
    if (wrongSide != null) {
      children.add(
        Section(
          sheet: true,
          cap: 'جهت یک تردد',
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: t.sheetCell, borderRadius: BorderRadius.circular(22)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(CupertinoIcons.arrow_right_arrow_left, size: 18, color: t.orange),
                const SizedBox(width: 10),
                Expanded(child: Text(wrongSide, style: Type.note(t))),
              ],
            ),
          ),
        ),
      );
    }

    // An entry after the core start needs a leave reaching it (asked 1405/09/25).
    if (d.lateEntry && d.firstIn != null) {
      final core = clock(policy.coreStart);
      final needs = lateNeeds(d, policy, hourly: lateTakesHourly(d, policy, s.status));
      children.add(
        Section(
          sheet: true,
          cap: 'ورود بعد از $core',
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(color: t.sheetCell, borderRadius: BorderRadius.circular(22)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'ورودت ${clock(d.firstIn!)} بود. ورود بعد از $core یعنی این روز مرخصی می‌خواهد.'
                  '${needs.isEmpty ? '' : ' $needs'}',
                  style: Type.note(t),
                ),
                if (s.status?.canSubmit != false) ...[
                  const SizedBox(height: 10),
                  Btn('درخواست مرخصی…', primary: true, onTap: () => openLateLeave(context, d, policy)),
                ],
              ],
            ),
          ),
        ),
      );
    }

    // Noted times: shown, changed, forgotten; and sent to the system only through the confirm sheet.
    if (hasNotes || (detail.canNote && !detail.noteReadonly && d.workday && !d.state.future)) {
      final rows = <Widget>[];
      Widget noteRow(String label, Punch? p, bool isIn) => GRow(
        dense: true,
        onTap: detail.noteReadonly
            ? null
            : () async {
                final m = await pickTime(
                  context,
                  title: isIn ? 'ساعت ورود ${dayMonth(d.jalali)}' : 'ساعت خروج ${dayMonth(d.jalali)}',
                  initial: p?.at ?? (isIn ? 480 : 1020),
                  note: 'فقط روی همین گوشی می‌ماند و به سامانه نمی‌رود.',
                );
                if (m != null) await (isIn ? onNote(arrival: m) : onNote(departure: m));
              },
        leading: Text(label),
        trailing: p == null
            ? const St(Tone.none, 'یادداشت نشده')
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const St(Tone.noted, 'یادداشت خودت'),
                  const SizedBox(width: 10),
                  Text(clock(p.at), style: Type.body(t, size: 15, w: FontWeight.w700)),
                ],
              ),
        chevron: !detail.noteReadonly,
      );
      if (!live.any((p) => p.isIn) || notedIn != null) rows.add(noteRow('ورود', notedIn, true));
      if (!live.any((p) => !p.isIn) || notedOut != null) rows.add(noteRow('خروج', notedOut, false));
      if (hasNotes && noSystem && d.workday && s.status?.canSubmit != false) {
        rows.add(
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  d.kind == DayKind.telework
                      ? 'دورکاری در سامانه ثبت نشده. تا ثبت نشود، فقط در شناور حساب است.'
                      : 'این روز در سامانه ترددی ندارد. تا ثبت نشود، فقط در شناور حساب است.',
                  style: Type.note(t),
                ),
                const SizedBox(height: 10),
                Btn(
                  'ثبت این ساعت‌ها در سامانه…',
                  primary: true,
                  onTap: () => confirmSend(
                    context,
                    description: d.kind == DayKind.telework ? 'دورکاری' : '',
                    days: [
                      SendDay(
                        title: '${weekdayName(d.weekday)} ${dayMonth(d.jalali)} · ${kindText(d.kind)}',
                        note: 'از یادداشتت · سامانه برای این روز ترددی ندارد',
                        tone: Tone.remoteNoted,
                        requests: [
                          if (notedIn != null) Request.punch(d.date, notedIn.at, true),
                          if (notedOut != null) Request.punch(d.date, notedOut.at, false),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }
      if (hasNotes && !detail.noteReadonly) {
        rows.add(
          GRow(
            dense: true,
            onTap: () => onNote(clear: true),
            leading: Text('پاک کردن یادداشت این روز', style: Type.body(t, size: 15, c: t.red)),
          ),
        );
      }
      if (rows.isNotEmpty) {
        children.add(
          Section(
            sheet: true,
            cap: hasNotes ? 'ساعت‌های یادداشت‌شده' : 'یادداشت ساعت',
            child: Group(sheet: true, children: rows),
          ),
        );
      }
    }

    // The system's own punches and leaves, each with its state.
    if (detail.punches.isNotEmpty || detail.leaves.isNotEmpty) {
      children.add(
        Section(
          sheet: true,
          cap: 'در سامانه',
          child: Group(
            sheet: true,
            children: [
              for (final p in [...detail.punches]..sort((a, b) => a.at.compareTo(b.at)))
                GRow(
                  dense: true,
                  // A manual punch still waiting is edited or withdrawn here (1405/09/16).
                  chevron: p.status == Approval.pending && p.source == 'manual',
                  onTap: p.status == Approval.pending && p.source == 'manual'
                      ? () => actOnPending(
                          context,
                          title: '${p.isIn ? 'ورود دستی' : 'خروج دستی'} · ${dayMonth(d.jalali)}',
                          note: clock(p.at),
                          request: Request.existing('manual_punch', d.date, at: p.at, kind: p.isIn ? 'in' : 'out'),
                          kind: ReqKind.punch,
                        )
                      : null,
                  leading: Stacked(p.isIn ? 'ورود' : 'خروج', switch (p.source) {
                    'device' => 'دستگاه',
                    'mission' => 'ماموریت',
                    _ => 'درخواست دستی',
                  }),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      St(approvalTone(p.status), approvalText(p.status)),
                      const SizedBox(width: 10),
                      Text(clock(p.at), style: Type.body(t, size: 15, w: FontWeight.w700)),
                    ],
                  ),
                ),
              for (final l in detail.leaves)
                GRow(
                  dense: true,
                  // A single-day leave still waiting, here too; several days only from «درخواست‌ها».
                  chevron: l.status == Approval.pending && _singleDay(s, l),
                  onTap: l.status == Approval.pending && _singleDay(s, l)
                      ? () => actOnPending(
                          context,
                          title: '${l.kind.name} · ${dayMonth(d.jalali)}',
                          note: leaveWhen(l),
                          request: Request.existing(
                            switch (l.kind.type) {
                              'hourly' => 'hourly_leave',
                              'sick' => 'sick_leave',
                              'women' => 'women_leave',
                              'unpaid' => 'unpaid_leave',
                              _ => 'daily_leave',
                            },
                            d.date,
                            id: l.id,
                            start: l.kind.start,
                            end: l.kind.end,
                          ),
                          kind: l.kind.hourly ? ReqKind.hourly : ReqKind.wholeDay,
                          leaveKind: l.kind.type,
                        )
                      : null,
                  leading: Stacked(l.kind.name, leaveWhen(l)),
                  trailing: St(approvalTone(l.status), approvalText(l.status)),
                ),
            ],
          ),
        ),
      );
    }

    final drawable =
        live.isNotEmpty || hasNotes || detail.leaves.any((l) => l.kind.hourly && l.status != Approval.rejected);
    if (!d.state.off && !d.state.future && drawable) {
      children.add(
        Section(
          sheet: true,
          cap: 'تایم‌لاین ${fa(detail.policy.floatStart ~/ 60)} تا ${fa(detail.policy.floatEnd ~/ 60)}',
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            decoration: BoxDecoration(color: t.sheetCell, borderRadius: BorderRadius.circular(22)),
            child: _Timeline(detail: detail, useNotes: noSystem && hasNotes),
          ),
        ),
      );
    }

    if (b != null) {
      final p = policy;
      final first = d.firstIn, last = d.lastOut;
      String neg(int m) => m == 0 ? span(0) : '−${span(m)}';
      final rows = <(String, String, bool)>[
        (
          !partly && first != null && last != null ? 'حضور (${clock(first)} تا ${clock(last)})' : 'حضور',
          span(b.presence),
          false,
        ),
        if (b.leave > 0) ('مرخصی', '+${span(b.leave)}', false),
        if (b.bridged > 0) ('فاصله‌ی کوتاه، حضور حساب شد', '+${span(b.bridged)}', false),
        if (b.outside > 0)
          ('بیرون از ${clock(p.countFrom)} تا ${clock(p.countUntil)}، حساب نشد', span(b.outside), false),
        ('تأخیر بعد از ${clock(p.coreStart)} (L)', neg(b.late), false),
        ('تعجیل قبل از ${clock(p.coreEnd)} (E)', neg(b.early), false),
        ('کارکرد', span(b.worked), false),
        ('لازم', span(p.required), false),
        if (b.doubled > 0) ('کسری ساعت ثابت، دو برابر', '+${span(b.doubled)}', false),
        (partly ? 'در تراز، تا کامل شود' : 'نتیجه', resultText(b.result), true),
        if (whole != null) ('در تراز، تا مرخصی بگیری', resultText(whole.result), true),
      ];
      final sys = detail.system;
      final sysKnown = sys != null && (sys.presence > 0 || sys.deficit > 0 || sys.overtime > 0 || sys.leave > 0);
      final match = sysKnown && sys.net == b.result;
      children.add(
        Section(
          sheet: true,
          cap: 'محاسبه',
          foot: d.state.reason == 'invalid_leave' || detail.day.issues.contains('invalid_leave')
              ? 'مرخصی ساعتی حساب نشد: مرخصی صبح فقط از ${clock(p.floatStart)} تا ساعت ورود معتبر است.'
              : partly
              ? '${missingText(d.unpaired) ?? 'یک تردد جفت ندارد'}؛ تا درست شود، فقط جفت‌های کامل حساب می‌شوند: '
                    'ترددی که جفت ندارد چیزی اضافه نمی‌کند و تأخیر و تعجیل حدس زده نمی‌شود.'
              : whole != null
              ? '«نتیجه» حساب خود روز است؛ تا مرخصی نگیری، تراز کل روز را کسری می‌گذارد.'
              : null,
          child: Group(
            sheet: true,
            children: [
              for (final (label, value, bold) in rows)
                GRow(
                  dense: true,
                  leading: Text(label, style: bold ? Type.body(t, size: 15, w: FontWeight.w700) : null),
                  trailing: Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(value, style: Type.body(t, size: 15, w: bold ? FontWeight.w800 : FontWeight.w600)),
                  ),
                ),
              GRow(
                dense: true,
                leading: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(text: 'شناور '),
                      TextSpan(
                        text: resultText(b.result),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const TextSpan(text: ' · سامانه '),
                      TextSpan(
                        text: sysKnown ? resultText(sys.net) : 'هنوز ندارد',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
                trailing: St(
                  !sysKnown ? Tone.none : (match ? Tone.ok : Tone.wait),
                  !sysKnown ? 'منتظر سامانه' : (match ? 'یکسان' : 'متفاوت'),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (d.workday && s.status?.canSubmit != false) {
      children.add(
        Section(
          sheet: true,
          cap: 'درخواست برای این روز',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final k in offeredKinds(s.status))
                Btn(
                  k.label,
                  small: true,
                  icon: k.icon,
                  onTap: () => openRequestForm(
                    context,
                    kind: k,
                    day: d,
                    punchIn: k == ReqKind.punch ? !live.any((p) => p.isIn) : null,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final bottom = MediaQuery.paddingOf(context).bottom;
    return ListView(
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.fromLTRB(14, 10, 14, bottom + 24),
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 14),
          Entrance(index: i, child: children[i]),
        ],
      ],
    );
  }
}

/// The day from the floating start to the floating end: the core band, presence in blue, the
/// minutes missing (hatched orange in the floating hours, red in the core) and leaves in
/// yellow, each drawn from the day's own punches. A noted day is ringed with dashes.
class _Timeline extends StatelessWidget {
  const _Timeline({required this.detail, required this.useNotes});
  final DayDetail detail;
  final bool useNotes;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final p = detail.policy;
    final from = p.floatStart, to = p.floatEnd;
    final punches = useNotes ? detail.noted : detail.punches.where((x) => x.status != Approval.rejected).toList();
    final spans = _pairs(punches);
    final leaves = [
      for (final l in detail.leaves)
        if (l.kind.hourly && l.status != Approval.rejected) (l.kind.start!, l.kind.end!),
    ];
    final invalid = detail.day.state.reason == 'invalid_leave' || detail.day.issues.contains('invalid_leave');
    final legend = <Widget>[
      if (spans.isNotEmpty)
        St(
          useNotes ? Tone.remoteNoted : Tone.presence,
          '${useNotes ? 'حضور از یادداشت' : 'حضور'} ${clock(spans.first.$1)} تا ${clock(spans.last.$2)}',
        ),
      if (detail.day.state.breakdown?.result case final r? when r > 0) const St(Tone.deficit, 'کسری'),
      if ((detail.day.state.breakdown?.late ?? 0) > 0) St(Tone.coreDeficit, 'تأخیر بعد از ${fa(p.coreStart ~/ 60)}'),
      if (leaves.isNotEmpty) St(invalid ? Tone.none : Tone.leave, invalid ? 'مرخصی حساب‌نشده' : 'مرخصی'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeOutCubic,
          builder: (context, v, _) => SizedBox(
            height: 78,
            child: CustomPaint(
              painter: TimelinePainter(
                t: t,
                from: from,
                to: to,
                coreStart: p.coreStart,
                coreEnd: p.coreEnd,
                spans: spans,
                leaves: leaves,
                invalidLeave: invalid,
                noted: useNotes,
                reveal: v,
                labelStyle: Type.body(t, size: 11, c: t.label2),
              ),
            ),
          ),
        ),
        if (legend.isNotEmpty) ...[
          Container(height: .5, color: t.sep, margin: const EdgeInsets.only(top: 4, bottom: 8)),
          Wrap(spacing: 12, runSpacing: 6, children: legend),
        ],
      ],
    );
  }

  /// In opens, Out closes; drawn only, never counted (the core counts).
  static List<(int, int)> _pairs(List<Punch> ps) {
    final sorted = [...ps]..sort((a, b) => a.at.compareTo(b.at));
    final out = <(int, int)>[];
    int? open;
    for (final x in sorted) {
      if (x.isIn) {
        open ??= x.at;
      } else if (open != null) {
        out.add((open, x.at));
        open = null;
      }
    }
    return out;
  }
}

/// The day panel's bar, drawn from spans (minutes); «امتحان کن» (`simulator.dart`) draws its imagined day
/// with it too.
class TimelinePainter extends CustomPainter {
  TimelinePainter({
    required this.t,
    required this.from,
    required this.to,
    required this.coreStart,
    required this.coreEnd,
    required this.spans,
    required this.leaves,
    required this.invalidLeave,
    required this.noted,
    required this.reveal,
    required this.labelStyle,
  });
  final Tokens t;
  final int from, to, coreStart, coreEnd;
  final List<(int, int)> spans, leaves;
  final bool invalidLeave, noted;
  final double reveal;
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    // Right to left: `from` at the right edge.
    double x(int m) => w - (m.clamp(from, to) - from) / (to - from) * w;
    void label(String s, double right, double left, double y) {
      final tp = TextPainter(
        text: TextSpan(text: s, style: labelStyle),
        textDirection: TextDirection.rtl,
      )..layout();
      canvas.save();
      canvas.translate((right + left) / 2 - tp.width / 2, y);
      tp.paint(canvas, Offset.zero);
      canvas.restore();
    }

    label('شناور', x(from), x(coreStart), 0);
    label('ساعت ثابت · دو بار', x(coreStart), x(coreEnd), 0);
    label('شناور', x(coreEnd), x(to), 0);

    const top = 20.0, h = 32.0;
    final track = RRect.fromLTRBR(0, top, w, top + h, const Radius.circular(9));
    canvas.save();
    canvas.clipRRect(track);
    canvas.drawRRect(track, Paint()..color = t.fill2);
    canvas.drawRect(Rect.fromLTRB(x(coreEnd), top, x(coreStart), top + h), Paint()..color = t.fill);

    // What is covered: presence and leave, clipped to the window.
    final covered = [...spans, if (!invalidLeave) ...leaves]..sort((a, b) => a.$1.compareTo(b.$1));
    final bar = Rect.fromLTRB(0, top + 9, w, top + h - 9);
    // Gaps inside the window: hatched orange in the floating hours, red in the core.
    var cursor = from;
    final gaps = <(int, int)>[];
    for (final (a, b) in covered) {
      if (a > cursor) gaps.add((cursor, math.min(a, to)));
      cursor = math.max(cursor, b);
    }
    if (cursor < to && spans.isNotEmpty) gaps.add((cursor, to));
    final revealX = w * (1 - reveal);
    for (final (a, b) in gaps) {
      for (final (lo, hi, core) in [
        (a, math.min(b, coreStart), false),
        (math.max(a, coreStart), math.min(b, coreEnd), true),
        (math.max(a, coreEnd), b, false),
      ]) {
        if (hi <= lo) continue;
        final r = Rect.fromLTRB(x(hi), bar.top, x(lo), bar.bottom);
        if (core) {
          canvas.drawRect(r, Paint()..color = t.red);
        } else {
          canvas.save();
          canvas.clipRect(r);
          final hatch = Paint()
            ..color = t.orange
            ..strokeWidth = 2;
          for (var k = r.left - r.height; k < r.right; k += 6) {
            canvas.drawLine(Offset(k, r.bottom), Offset(k + r.height, r.top), hatch);
          }
          canvas.restore();
        }
      }
    }
    for (final (a, b) in spans) {
      final r = Rect.fromLTRB(math.max(x(b), revealX), bar.top, x(a), bar.bottom);
      if (r.width > 0) canvas.drawRect(r, Paint()..color = t.blue);
    }
    for (final (a, b) in leaves) {
      final r = Rect.fromLTRB(x(b), top + 4, x(a), top + h - 4);
      if (invalidLeave) {
        _dashedRect(canvas, RRect.fromRectAndRadius(r, const Radius.circular(4)), t.label2);
      } else {
        canvas.drawRect(Rect.fromLTRB(r.left, bar.top, r.right, bar.bottom), Paint()..color = t.yellow);
      }
    }
    canvas.restore();
    if (noted && spans.isNotEmpty) {
      final r = Rect.fromLTRB(x(spans.last.$2), bar.top, x(spans.first.$1), bar.bottom).inflate(3);
      _dashedRect(canvas, RRect.fromRectAndRadius(r, const Radius.circular(3)), t.label2);
    }

    // Ticks every two hours from the start, and the end.
    final ticks = <int>[for (var m = from; m < to; m += 120) m, to];
    for (final m in ticks) {
      final tp = TextPainter(
        text: TextSpan(text: fa(m ~/ 60), style: labelStyle),
        textDirection: TextDirection.rtl,
      )..layout();
      final cx = x(m);
      tp.paint(canvas, Offset((cx - tp.width / 2).clamp(0, w - tp.width), 58));
    }
  }

  void _dashedRect(Canvas canvas, RRect r, Color color) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    final path = Path()..addRRect(r);
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += 7) {
        canvas.drawPath(metric.extractPath(d, math.min(d + 4, metric.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(TimelinePainter o) => o.reveal != reveal || o.t != t || o.spans != spans;
}

/// The same day, as a sheet over any screen (Problems' «نمایش روز»).
Future<void> openDaySheet(BuildContext context, JDate date) =>
    showSheet<void>(context, (context, controller) => _DaySheet(date: date));

class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.date});
  final JDate date;
  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late Future<DayDetail> _detail = AppScope.read(context).api.day(widget.date);

  Future<void> _note({int? arrival, int? departure, bool clear = false}) async {
    final s = AppScope.read(context);
    try {
      final d = clear ? await s.note(widget.date) : await s.note(widget.date, arrival: arrival, departure: departure);
      setState(() => _detail = Future.value(d));
    } on ApiError catch (e) {
      if (mounted) showToast(context, e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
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
                  label: 'بستن',
                  onTap: () => Navigator.of(context).maybePop(),
                  child: const Icon(CupertinoIcons.xmark, size: 18),
                ),
                Expanded(
                  child: Text(
                    'جزئیات روز',
                    textAlign: TextAlign.center,
                    style: Type.body(t, w: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 44),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<DayDetail>(
              future: _detail,
              builder: (context, snap) {
                if (snap.hasError) return Padding(padding: const EdgeInsets.all(14), child: Problem('${snap.error}'));
                if (!snap.hasData) return const Loading();
                return _Body(detail: snap.data!, onNote: _note);
              },
            ),
          ),
        ],
      ),
    );
  }
}
