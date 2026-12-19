/// مشکلات (artboard 4): what needs doing, by punches and by requests, each with its one action.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'art.dart';
import 'day_panel.dart';
import 'quick.dart';
import 'request_form.dart';
import 'send.dart';
import 'profile.dart';
import 'widgets.dart';
import 'words.dart';

class ProblemsPage extends StatefulWidget {
  const ProblemsPage({super.key, this.pushed = false});

  /// Opened from Today (the «مشکلات داخل امروز» experiment), not as a tab: a back button leads.
  final bool pushed;
  @override
  State<ProblemsPage> createState() => _ProblemsPageState();
}

class _ProblemsPageState extends State<ProblemsPage> {
  bool _quick = false;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final issues = s.issues;
    final punch = issues.where((i) => i.aboutPunches).toList();
    final req = issues.where((i) => !i.aboutPunches).toList();
    final open = issues.where((i) => i.kind != 'pending_request').length;
    final tp = s.todayPeriod;
    return TabPage(
      title: 'مشکلات',
      gap: 18,
      lead: widget.pushed ? const BackLead() : const ProfileButton(),
      trail: TintButton(
        label: _quick ? 'در حال آماده‌سازی…' : 'ثبت سریع',
        icon: CupertinoIcons.bolt_fill,
        busy: _quick,
        onTap: tp == null || _quick
            ? null
            : () async {
                setState(() => _quick = true);
                try {
                  await runQuickFill(context, tp);
                } finally {
                  if (mounted) setState(() => _quick = false);
                }
              },
      ),
      headerLines: [
        if (tp != null) Text(periodTitle(tp.$1, tp.$2), style: Type.sub(t)),
        Text(
          open == 0 ? 'چیزی نیاز به اقدام ندارد' : '${fa(open)} مورد نیاز به اقدام دارد',
          style: Type.body(t, size: 20, w: FontWeight.w700).copyWith(height: 1.5),
        ),
      ],
      children: [
        if (issues.isEmpty)
          const _Empty()
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: Column(
              children: [
                if (punch.isNotEmpty)
                  Section(
                    cap: 'ترددها',
                    child: Group(children: _items(context, punch)),
                  ),
                if (punch.isNotEmpty && req.isNotEmpty) const SizedBox(height: 18),
                if (req.isNotEmpty)
                  Section(
                    cap: 'درخواست‌ها',
                    child: Group(children: _items(context, req)),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// Issues of the same kind with the same explanation and action make one card: the explanation
  /// once, then a row a day (asked 1405/09/22: "more icons and visuals, less texts").
  List<Widget> _items(BuildContext context, List<Issue> list) {
    final groups = <String, List<Issue>>{};
    for (final i in list) {
      final l = issueLook(context, i);
      groups.putIfAbsent('${l.kind}\u0000${l.desc}\u0000${l.action}', () => []).add(i);
    }
    return [
      for (final g in groups.values)
        g.length == 1
            ? IssueItem(key: ValueKey(g.first), issue: g.first)
            : IssueGroup(key: ValueKey(g.first), issues: g),
    ];
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Column(
        children: [
          const AllClearArt(),
          const SizedBox(height: 8),
          Text('همه چیز مرتب است', style: Type.body(t, size: 20, w: FontWeight.w700)),
          Text('روزی ناقص یا درخواست ردشده‌ای در این دوره نیست.', style: Type.sub(t)),
        ],
      ),
    );
  }
}

/// What an issue looks like and does: its tile's colors and symbol, its kind, the day, what is
/// wrong, why it matters, and its one action.
typedef IssueLook = ({
  Color bg,
  Color fg,
  IconData icon,
  String kind,
  String when,
  String title,
  String desc,
  String action,
  VoidCallback onAction,
});

IssueLook issueLook(BuildContext context, Issue issue) {
  final t = Tokens.of(context);
  final s = AppScope.of(context);
  final i = issue;
  final day = s.monthOf((i.jalali.year, i.jalali.month))?.days.where((d) => d.jalali == i.jalali).firstOrNull;
  final when = day == null ? dayMonth(i.jalali) : '${weekdayName(day.weekday)} ${dayMonth(i.jalali)}';
  const dark = Color(0xCC000000), white = Color(0xFFFFFFFF);
  final policy = s.status?.policy ?? const Policy();

  void showDay() => openDaySheet(context, i.jalali);

  // An unpaired punch's sides: entries left without an exit, exits without an entry.
  final openIns = [
    for (final p in i.unpaired)
      if (p.isIn) p.at,
  ];
  final loneOuts = [
    for (final p in i.unpaired)
      if (!p.isIn) p.at,
  ];
  final legacy = i.unpaired.isEmpty;
  final noExit = legacy ? i.firstIn != null && i.lastOut == null : openIns.isNotEmpty;
  final noEntry = legacy ? i.firstIn == null && i.lastOut != null : loneOuts.isNotEmpty;
  if (legacy && noExit) openIns.add(i.firstIn!);
  if (legacy && noEntry) loneOuts.add(i.lastOut!);
  // Two entries without an exit (or two exits without an entry): the system likely recorded one
  // the wrong way round; it is corrected there, not here (report 1405/09/25).
  final wrongSide = wrongSideText(i.unpaired);

  final (
    Color bg,
    Color fg,
    IconData icon,
    String kind,
    String title,
    String desc,
    String action,
    VoidCallback onAction,
  ) = switch (i.kind) {
    // Which side is missing, from the punches without a pair (asked 1405/09/25: «ورود ثبت نشده» or
    // «خروج ثبت نشده»); an older core sent none, and then the first entry and last exit tell.
    'unpaired_punch' when noExit && !noEntry => (
      t.gray,
      white,
      CupertinoIcons.arrow_left_square,
      'خروج ثبت نشده',
      openIns.length == 1
          ? 'ورود ${clock(openIns.single)} هست، خروجش نیست'
          : 'ورود ${openIns.map(clock).join(' و ')} هست، خروج نیست',
      wrongSide != null
          ? '$wrongSide تا درست شود، فقط جفت‌های کامل در تراز است.'
          : 'تا خروج ثبت شود، فقط جفت‌های کامل این روز در تراز است. شناور ساعت گمشده را حدس نمی‌زند.',
      wrongSide != null ? 'نمایش روز' : 'درخواست خروج دستی…',
      wrongSide != null
          ? showDay
          : () => openRequestForm(
              context,
              kind: ReqKind.punch,
              day: day,
              punchIn: false,
              at: s.status?.quickExit ?? 1020,
            ),
    ),
    'unpaired_punch' when noEntry && !noExit => (
      t.gray,
      white,
      CupertinoIcons.arrow_right_square,
      'ورود ثبت نشده',
      'خروج ${loneOuts.map(clock).join(' و ')} هست، ورودش نیست',
      wrongSide != null
          ? '$wrongSide تا درست شود، فقط جفت‌های کامل در تراز است.'
          : 'تا ورود ثبت شود، فقط جفت‌های کامل این روز در تراز است. شناور ساعت گمشده را حدس نمی‌زند.',
      wrongSide != null ? 'نمایش روز' : 'درخواست ورود دستی…',
      wrongSide != null
          ? showDay
          : () =>
                openRequestForm(context, kind: ReqKind.punch, day: day, punchIn: true, at: s.status?.quickEntry ?? 480),
    ),
    'unpaired_punch' => (
      t.gray,
      white,
      CupertinoIcons.arrow_right_arrow_left_square,
      'ورود و خروج ثبت نشده',
      noEntry && noExit
          ? 'خروج ${loneOuts.map(clock).join(' و ')} ورود ندارد و ورود ${openIns.map(clock).join(' و ')} خروج'
          : 'ورود و خروج با هم جور نیستند',
      'تا درست شود، فقط جفت‌های کامل این روز در تراز است. در جزئیات روز ببین کدام کم است.',
      'نمایش روز',
      showDay,
    ),
    'late_entry' => (
      t.red,
      white,
      CupertinoIcons.clock_fill,
      'ورود بعد از ${clock(policy.coreStart)}',
      i.firstIn != null ? 'ورود ${clock(i.firstIn!)}' : 'ورود دیر',
      [
        'ورود بعد از ${clock(policy.coreStart)} یعنی این روز مرخصی می‌خواهد.',
        if (day != null) lateNeeds(day, policy, hourly: lateTakesHourly(day, policy, s.status)),
      ].where((x) => x.isNotEmpty).join(' '),
      'درخواست مرخصی…',
      () => day == null ? openRequestForm(context, kind: ReqKind.wholeDay) : openLateLeave(context, day, policy),
    ),
    // A break longer than the free gap with no leave over it (asked 1405/09/25): a warning; the
    // fix is an hourly leave over the break, the day's figure doesn't change.
    'long_gap' => (
      t.orange,
      dark,
      CupertinoIcons.hourglass,
      'وقفه‌ی بلند',
      i.gaps.isEmpty
          ? 'وقفه‌ی این روز مرخصی ندارد'
          : 'از ${i.gaps.map((g) => '${clock(g.start)} تا ${clock(g.end)}').join(' و ')} بیرون بودی',
      [
        'بیرون رفتن بیش از ${fa(policy.gapFree)} دقیقه در ساعت شناور مرخصی ساعتی می‌خواهد. حساب روز عوض نمی‌شود؛ این مدت در هر حال از کارکرد کم می‌شود.',
        if (i.gaps.isNotEmpty && !policy.hourlyFits(i.gaps.first.length))
          'این وقفه از سقف مرخصی ساعتی (${span(policy.hourlyLeaveMax)}) بلندتر است.',
      ].join(' '),
      day != null && i.gaps.isNotEmpty ? 'درخواست مرخصی…' : 'نمایش روز',
      day != null && i.gaps.isNotEmpty
          ? () =>
                openRequestForm(context, kind: ReqKind.hourly, day: day, from: i.gaps.first.start, to: i.gaps.first.end)
          : showDay,
    ),
    'no_punches' => (
      t.gray,
      white,
      CupertinoIcons.person_crop_circle_badge_xmark,
      'روز کاری بدون تردد',
      'این روز ترددی ندارد',
      'روز کاری بی‌تردد ${span(policy.required)} کسری حساب می‌شود. سر کار بودی؟ ورود و خروج بخواه؛ نبودی؟ مرخصی.',
      'درخواست ورود و خروج…',
      () => openRequestForm(context, kind: ReqKind.punch, day: day, punchIn: true, at: s.status?.quickEntry ?? 480),
    ),
    'remote_not_entered' => (
      t.teal,
      dark,
      CupertinoIcons.house,
      'دورکاری در سامانه نیست',
      i.firstIn != null && i.lastOut != null
          ? 'یادداشتت: ${clock(i.firstIn!)} تا ${clock(i.lastOut!)}'
          : 'یادداشتت در سامانه نیست',
      'این روز فقط در شناور حساب است تا در سامانه ثبت شود.',
      'ثبت در سامانه…',
      () {
        if (day == null || (i.firstIn == null && i.lastOut == null)) return showDay();
        confirmSend(
          context,
          description: 'دورکاری',
          days: [
            SendDay(
              title: '$when · ${kindText(day.kind)}',
              note: 'از یادداشتت · سامانه برای این روز ترددی ندارد',
              tone: Tone.remoteNoted,
              requests: [
                if (i.firstIn != null) Request.punch(day.date, i.firstIn!, true),
                if (i.lastOut != null) Request.punch(day.date, i.lastOut!, false),
              ],
            ),
          ],
        );
      },
    ),
    'invalid_leave' => (
      t.orange,
      dark,
      CupertinoIcons.clock,
      'مرخصی نامعتبر',
      i.leaveStart != null
          ? 'مرخصی ساعتی ${clock(i.leaveStart!)} تا ${clock(i.leaveEnd!)} حساب نشد'
          : 'مرخصی ساعتی حساب نشد',
      'مرخصی صبح فقط از ${clock(policy.floatStart)} تا ورود${i.firstIn != null ? ' (${clock(i.firstIn!)})' : ''} معتبر است. تا درست شود، این روز بدون این مرخصی در تراز است.',
      'نمایش روز',
      showDay,
    ),
    'work_on_day_off' => (
      t.purple,
      white,
      CupertinoIcons.briefcase,
      'کار در روز تعطیل',
      i.firstIn != null && i.lastOut != null ? '${clock(i.firstIn!)} تا ${clock(i.lastOut!)}' : 'تردد در روز تعطیل',
      'بیرون از تراز حساب شده؛ سامانه آن را اضافه‌کار می‌شمارد.',
      'نمایش روز',
      showDay,
    ),
    'duplicate_leave' => (
      t.yellow,
      dark,
      CupertinoIcons.square_on_square,
      'مرخصی دو بار ثبت شده',
      'یک مرخصی دو بار در سامانه است',
      'شناور یکی را حساب می‌کند؛ دومی را در سامانه پس بگیر.',
      'نمایش روز',
      showDay,
    ),
    'rejected_request' => (
      t.red,
      white,
      CupertinoIcons.xmark,
      'درخواست رد شد',
      'درخواستی برای این روز رد شد',
      day?.state.complete == true
          ? 'این روز بدون آن حساب شد: ${resultText(day!.state.breakdown!.result)}.'
          : 'این روز بدون آن حساب می‌شود.',
      'درخواست دوباره…',
      () => openRequestForm(context, kind: ReqKind.hourly, day: day),
    ),
    'pending_request' => (
      t.yellow,
      dark,
      CupertinoIcons.hourglass,
      'در انتظار تأیید',
      'درخواست این روز هنوز تأیید نشده',
      'حساب شده، فقط تأیید مدیرت مانده.',
      'نمایش روز',
      showDay,
    ),
    _ => (t.gray, white, CupertinoIcons.question, issueText(i.kind), issueText(i.kind), '', 'نمایش روز', showDay),
  };
  return (
    bg: bg,
    fg: fg,
    icon: icon,
    kind: kind,
    when: when,
    title: title,
    desc: desc,
    action: action,
    onAction: onAction,
  );
}

/// One issue: its tile, what it is, and its one action (also Today's, with «مشکلات داخل امروز»).
class IssueItem extends StatelessWidget {
  const IssueItem({super.key, required this.issue});
  final Issue issue;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final l = issueLook(context, issue);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _Tile(l),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${l.kind} · ${l.when}', style: Type.cap(t)),
                Text(l.title, style: Type.body(t, w: FontWeight.w600).copyWith(height: 1.4)),
                if (l.desc.isNotEmpty) Text(l.desc, style: Type.body(t, size: 15, c: t.label2).copyWith(height: 1.6)),
                const SizedBox(height: 8),
                if (s.status?.canSubmit != false || l.action == 'نمایش روز') _Action(l.action, l.onAction),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Several issues of one kind: the kind with its count and explanation once, then a row a day
/// with what differs and the action.
class IssueGroup extends StatelessWidget {
  const IssueGroup({super.key, required this.issues});
  final List<Issue> issues;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final looks = [for (final i in issues) issueLook(context, i)];
    final first = looks.first;
    // A title the same on every day says nothing a row needs to repeat.
    final same = looks.every((l) => l.title == first.title);
    final act = s.status?.canSubmit != false || first.action == 'نمایش روز';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Tile(first),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(first.kind, style: Type.body(t, w: FontWeight.w600).copyWith(height: 1.4)),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          decoration: BoxDecoration(color: t.fill, borderRadius: BorderRadius.circular(10)),
                          child: Text(
                            '${fa(looks.length)} روز',
                            style: Type.body(t, size: 13, w: FontWeight.w600, c: t.label2),
                          ),
                        ),
                      ],
                    ),
                    if (same) Text(first.title, style: Type.body(t, size: 15, c: t.label2).copyWith(height: 1.5)),
                    if (first.desc.isNotEmpty)
                      Text(first.desc, style: Type.body(t, size: 15, c: t.label2).copyWith(height: 1.6)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final (k, l) in looks.indexed)
            Entrance(
              index: k,
              child: Container(
                margin: const EdgeInsetsDirectional.only(start: 50),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  border: k == 0 ? null : Border(top: BorderSide(color: t.sep, width: .5)),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.when, style: Type.body(t, size: 16, w: FontWeight.w600)),
                          if (!same) Text(l.title, style: Type.body(t, size: 13, c: t.label2)),
                        ],
                      ),
                    ),
                    if (act) _Action(l.action, l.onAction, compact: true),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The issue's symbol on its color.
class _Tile extends StatelessWidget {
  const _Tile(this.l);
  final IssueLook l;
  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    decoration: BoxDecoration(color: l.bg, borderRadius: BorderRadius.circular(10)),
    child: Icon(l.icon, size: 20, color: l.fg),
  );
}

/// An issue's one action, as a soft capsule; [compact], a round button with its symbol (a day's
/// row in a group, under the explanation that names the action), its name for screen readers.
class _Action extends StatelessWidget {
  const _Action(this.label, this.onTap, {this.compact = false});
  final String label;
  final VoidCallback onTap;
  final bool compact;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    if (compact) {
      return Pressable(
        onTap: onTap,
        semantics: label,
        scale: .9,
        builder: (context, p) => Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: Color.lerp(t.fill, t.label.withValues(alpha: .2), p * .4),
          ),
          child: Icon(label == 'نمایش روز' ? CupertinoIcons.chevron_left : CupertinoIcons.add, size: 18, color: t.tint),
        ),
      );
    }
    return Pressable(
      onTap: onTap,
      semantics: label,
      scale: .95,
      builder: (context, p) => Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Color.lerp(t.fill, t.label.withValues(alpha: .2), p * .4),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [Text(label, style: Type.body(t, size: 15, w: FontWeight.w600))],
        ),
      ),
    );
  }
}
