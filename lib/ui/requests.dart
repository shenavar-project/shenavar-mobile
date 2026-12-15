/// درخواست‌ها (artboard 7): the leave balance, the queue, then the period's requests by state
/// (waiting, rejected, approved), the telework missions and the overtime permits. A waiting request
/// opens «ویرایش» and «پس گرفتن» (what the system allows: `can_modify`, `can_withdraw`), each
/// through the confirm sheet. «+» opens a new request.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'art.dart';
import 'profile.dart';
import 'request_form.dart';
import 'send.dart';
import 'widgets.dart';
import 'words.dart';

class _Row {
  const _Row(this.when, this.title, this.note, this.status, {this.request, this.kind, this.leaveKind, this.until});
  final JDate when;
  final String title, note;
  final Approval status;

  /// The request as the system has it, for «ویرایش» and «پس گرفتن» (waiting ones only).
  final Request? request;
  final ReqKind? kind;
  final String? leaveKind;
  final JDate? until;
}

class RequestsPage extends StatelessWidget {
  const RequestsPage({super.key, this.pushed = false});

  /// Opened from the calendar (the «درخواست‌ها داخل تقویم» experiment), not as a tab.
  final bool pushed;

  List<_Row> _rows(Leaves l, Policy p, bool es) {
    final out = <_Row>[];
    // A leave of several days is one request: its rows share the archive's number.
    final byId = <String, List<Leave>>{};
    for (final x in l.leaves) {
      byId.putIfAbsent(x.id.isEmpty ? '${x.date}${x.kind.type}' : x.id, () => []).add(x);
    }
    for (final group in byId.values) {
      group.sort((a, b) => a.jalali.compareTo(b.jalali));
      final x = group.first, last = group.last;
      final days = group.length;
      final type = x.kind.type;
      final note = switch (type) {
        'hourly' => '${clock(x.kind.start!)} تا ${clock(x.kind.end!)} · ${span(x.kind.end! - x.kind.start!)}',
        'sick' || 'women' || 'unpaid' => '${fa(days)} روز · از سهمیه کم نمی‌شود',
        _ => '${fa(days)} روز · ${span(p.dailyLeave * days)} از سهمیه',
      };
      final when = days > 1 ? '${dayMonth(x.jalali)} تا ${dayMonth(last.jalali)}' : dayMonth(x.jalali);
      final reqType = switch (type) {
        'hourly' => 'hourly_leave',
        'sick' => 'sick_leave',
        'women' => 'women_leave',
        'unpaid' => 'unpaid_leave',
        _ => 'daily_leave',
      };
      out.add(
        _Row(
          x.jalali,
          '${x.kind.name} · $when',
          note,
          x.status,
          until: days > 1 ? last.jalali : null,
          kind: type == 'hourly' ? ReqKind.hourly : ReqKind.wholeDay,
          leaveKind: type == 'unpaid' ? 'unpaid' : type,
          request: Request.existing(
            reqType,
            x.date,
            id: x.id,
            until: days > 1 ? last.date : null,
            start: x.kind.start,
            end: x.kind.end,
          ),
        ),
      );
    }
    // Waiting punches one by one (each can be edited); decided ones a day's entry and exit as one.
    final byDay = <(JDate, Approval), List<PunchRequest>>{};
    for (final r in l.punchRequests) {
      if (r.status == Approval.pending) {
        out.add(
          _Row(
            r.jalali,
            '${r.isIn ? 'ورود دستی' : 'خروج دستی'} · ${dayMonth(r.jalali)}',
            clock(r.at),
            r.status,
            kind: ReqKind.punch,
            request: Request.existing('manual_punch', r.date, at: r.at, kind: r.isIn ? 'in' : 'out'),
          ),
        );
        continue;
      }
      byDay.putIfAbsent((r.jalali, r.status), () => []).add(r);
    }
    for (final e in byDay.entries) {
      final rs = e.value..sort((a, b) => a.at.compareTo(b.at));
      final ins = rs.where((r) => r.isIn).toList(), outs = rs.where((r) => !r.isIn).toList();
      final title = ins.isNotEmpty && outs.isNotEmpty
          ? 'ورود و خروج دستی'
          : (ins.isNotEmpty ? 'ورود دستی' : 'خروج دستی');
      final note = ins.isNotEmpty && outs.isNotEmpty
          ? '${clock(ins.first.at)} تا ${clock(outs.last.at)}'
          : rs.map((r) => clock(r.at)).join('، ');
      out.add(_Row(e.key.$1, '$title · ${dayMonth(e.key.$1)}', note, e.key.$2));
    }
    for (final m in l.missions) {
      out.add(
        _Row(
          m.jalali,
          'ماموریت دورکاری · ${dayMonth(m.jalali)}',
          '${clock(m.start)} تا ${clock(m.end)} · حضور حساب می‌شود',
          m.status,
          kind: ReqKind.mission,
          request: Request.existing('mission', m.date, start: m.start, end: m.end),
        ),
      );
    }
    for (final o in l.overtime) {
      out.add(
        _Row(o.jalali, 'مجوز اضافه‌کار · ${dayMonth(o.jalali)}', '${clock(o.start)} تا ${clock(o.end)}', o.status),
      );
    }
    out.sort((a, b) => b.when.compareTo(a.when));
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final l = s.leaves;
    final policy = s.status?.policy ?? const Policy();
    final rows = l == null ? const <_Row>[] : _rows(l, policy, s.status?.es ?? false);
    Widget section(String cap, Approval a, {String? foot}) {
      final list = rows.where((r) => r.status == a).toList();
      if (list.isEmpty) return const SizedBox.shrink();
      return Section(
        cap: cap,
        foot: foot,
        child: Group(
          children: [
            for (final r in list)
              GRow(
                leading: Stacked(r.title, r.note, titleStyle: Type.body(t, w: FontWeight.w600)),
                trailing: St(approvalTone(a), a == Approval.pending ? 'در انتظار' : approvalText(a)),
                chevron: a == Approval.pending && r.request != null,
                onTap: a == Approval.pending && r.request != null
                    ? () => actOnPending(
                        context,
                        title: r.title,
                        note: r.note,
                        request: r.request!,
                        kind: r.kind ?? ReqKind.punch,
                        leaveKind: r.leaveKind,
                        multiDay: r.until != null,
                      )
                    : null,
              ),
          ],
        ),
      );
    }

    return TabPage(
      title: 'درخواست‌ها',
      gap: 20,
      lead: pushed ? const BackLead() : const ProfileButton(),
      trail: GlassButton(
        label: 'درخواست تازه',
        onTap: s.status?.canSubmit == false ? null : () => openRequestForm(context),
        child: const Icon(CupertinoIcons.add, size: 22),
      ),
      children: l == null
          ? [const Loading()]
          : [
              _Balance(leaves: l, policy: policy),
              const _Queue(),
              section('در انتظار تأیید', Approval.pending, foot: 'برای ویرایش یا پس گرفتن، روی درخواست بزن.'),
              section('ردشده', Approval.rejected),
              section('تأییدشده', Approval.approved),
              if (rows.isEmpty)
                const Column(
                  children: [SizedBox(height: 12), EmptyTrayArt(), Foot('در این دوره درخواستی نیست. با «+» یکی بساز.')],
                ),
            ],
    );
  }
}

/// «صف ارسال»: what «افزودن به صف» kept, to go together.
class _Queue extends StatelessWidget {
  const _Queue();
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return ValueListenableBuilder<List<(SendDay, String)>>(
      valueListenable: SendQueue.items,
      builder: (context, q, _) => AnimatedSize(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        child: q.isEmpty
            ? const SizedBox(width: double.infinity)
            : Section(
                cap: 'صف ارسال · ${fa(q.length)} درخواست',
                foot: 'صف فقط تا وقتی شناور باز است می‌ماند. برای برداشتن، به چپ بکش.',
                child: Group(
                  children: [
                    for (var i = 0; i < q.length; i++)
                      Dismissible(
                        key: ObjectKey(q[i]),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: t.red,
                          alignment: AlignmentDirectional.centerEnd,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: const Text(
                            'برداشتن',
                            style: TextStyle(color: Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                          ),
                        ),
                        onDismissed: (_) => SendQueue.removeAt(i),
                        child: GRow(
                          leading: Stacked(q[i].$1.note ?? '', q[i].$1.title),
                          trailing: Text(
                            q[i].$1.requests.map((r) => r.when).join('، '),
                            style: Type.body(t, size: 15, c: t.label2),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Btn('ارسال صف…', primary: true, onTap: () => SendQueue.send(context)),
                    ),
                  ],
                ),
              ),
      ),
    );
  }
}

class _Balance extends StatelessWidget {
  const _Balance({required this.leaves, required this.policy});
  final Leaves leaves;
  final Policy policy;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final left = leaves.toEndOfYear;
    final used = leaves.used;
    final pending = leaves.leaves
        .where((l) => l.status == Approval.pending && (l.kind.type == 'hourly' || l.kind.type == 'daily'))
        .fold<int>(0, (a, l) => a + (l.kind.hourly ? l.kind.end! - l.kind.start! : policy.dailyLeave));
    final whole = (left ?? 0) + used;
    final usedShare = whole <= 0 ? 0.0 : used / whole;
    final pendShare = whole <= 0 ? 0.0 : pending / whole;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(color: t.cell, borderRadius: BorderRadius.circular(26)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('مانده مرخصی ${fa(AppScope.of(context).today?.jalali.year ?? 1405)}', style: Type.sub(t)),
          Text(
            left == null ? 'سامانه نگفته' : daysHours(left, policy.dailyLeave),
            style: Type.body(t, size: 28, w: FontWeight.w800).copyWith(height: 1.4),
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 1100),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => LayoutBuilder(
                  builder: (context, box) => Stack(
                    children: [
                      Positioned.fill(child: ColoredBox(color: t.fill)),
                      PositionedDirectional(
                        start: 0,
                        top: 0,
                        bottom: 0,
                        width: box.maxWidth * usedShare * v,
                        child: ColoredBox(color: t.accent),
                      ),
                      PositionedDirectional(
                        start: box.maxWidth * usedShare * v,
                        top: 0,
                        bottom: 0,
                        width: box.maxWidth * pendShare * v,
                        child: ColoredBox(color: t.yellow),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _Key(color: t.accent, text: 'استفاده‌شده این دوره ${daysHours(used, policy.dailyLeave)}'),
              if (pending > 0) St(Tone.wait, 'در انتظار تأیید ${daysHours(pending, policy.dailyLeave)}'),
              if (leaves.sickAllowed != null)
                _Key(
                  color: t.teal,
                  text: 'استعلاجی امسال ${fa(leaves.sickUsed ?? 0)} از ${fa(leaves.sickAllowed!)} روز',
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(text, style: Type.body(t, size: 13, c: t.label2)),
      ],
    );
  }
}

/// A waiting request's actions, as an action sheet: «ویرایش» and «پس گرفتن», as far as the system
/// allows (`can_modify`, `can_withdraw`). Both go through the confirm sheet. A leave of several
/// days is only withdrawn whole (its edit is the form for one day).
Future<void> actOnPending(
  BuildContext context, {
  required String title,
  required String note,
  required Request request,
  required ReqKind kind,
  String? leaveKind,
  bool multiDay = false,
}) async {
  final s = AppScope.read(context);
  final st = s.status;
  final req = request;
  final canWithdraw = st?.canWithdraw ?? true;
  final canModify = st?.canModify ?? false;
  final editable = req.type == 'manual_punch' ? canWithdraw : (canModify || canWithdraw);
  DaySummary? day;
  for (final p in [s.todayPeriod, s.period]) {
    final m = p == null ? null : s.monthOf(p);
    day ??= m?.days.where((d) => d.date == req.date).firstOrNull;
  }
  HapticFeedback.selectionClick();
  final pick = await showCupertinoModalPopup<String>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: Text(title),
      message: Text(
        !canWithdraw && !editable
            ? 'این سامانه هنوز درخواست را ویرایش یا پس نمی‌گیرد؛ از خود سامانه این کار را بکن.'
            : note,
      ),
      actions: [
        if (editable && day != null && !multiDay)
          CupertinoActionSheetAction(onPressed: () => Navigator.of(context).pop('edit'), child: const Text('ویرایش')),
        if (canWithdraw)
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop('withdraw'),
            child: const Text('پس گرفتن'),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('انصراف'),
      ),
    ),
  );
  if (!context.mounted || pick == null) return;
  if (pick == 'edit') {
    await openRequestForm(
      context,
      kind: kind,
      day: day,
      leaveKind: leaveKind,
      punchIn: req.isPunch ? req.isIn : null,
      editing: req,
    );
    return;
  }
  final withdraw = switch (req.type) {
    'manual_punch' => Request.withdrawPunch(req.date, req.at!, req.isIn),
    'mission' => Request.withdrawMission(req.date, req.start!, req.end!),
    _ => Request.withdrawLeave(req.id ?? '', req.date, until: req.until),
  };
  await confirmSend(
    context,
    days: [
      SendDay(title: title, note: 'پس گرفتن درخواست در انتظار', tone: Tone.wait, requests: [withdraw]),
    ],
  );
}
