/// درخواست تازه (artboard 7, the sheet): a kind, a day, the times, a description; then the
/// confirm sheet, which alone sends. The kinds follow the connected system, as on the desktop
/// (1405/08/26, 1405/09/07): manual punch; hourly leave; one «مرخصی روزانه» with a «نوع مرخصی»
/// picker over the whole-day kinds the system files; overtime only while it files them; a
/// telework mission only on the new system. Also edits a pending request («ویرایش»).
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'send.dart';
import 'time_sheet.dart';
import 'widgets.dart';
import 'words.dart';

enum ReqKind { punch, hourly, wholeDay, overtime, mission }

extension ReqKindText on ReqKind {
  String get label => switch (this) {
    ReqKind.punch => 'ورود یا خروج دستی',
    ReqKind.hourly => 'مرخصی ساعتی',
    ReqKind.wholeDay => 'مرخصی روزانه',
    ReqKind.overtime => 'مجوز اضافه‌کار',
    ReqKind.mission => 'ماموریت دورکاری',
  };

  IconData get icon => switch (this) {
    ReqKind.punch => CupertinoIcons.hand_draw,
    ReqKind.hourly => CupertinoIcons.clock,
    ReqKind.wholeDay => CupertinoIcons.sun_max,
    ReqKind.overtime => CupertinoIcons.moon_stars,
    ReqKind.mission => CupertinoIcons.house,
  };
}

/// A day entered after the core start needs a leave reaching the entry (1405/09/25): the hourly
/// one from the floating start to the entry when it fits the cap and the system files hourly
/// leaves, else a whole day.
bool lateTakesHourly(DaySummary d, Policy p, Status? s) {
  final first = d.firstIn;
  return first != null &&
      first > p.floatStart &&
      p.hourlyFits(first - p.floatStart) &&
      offeredKinds(s).contains(ReqKind.hourly);
}

/// The form for a late entry's leave, filled as [lateTakesHourly] says; the user may still pick
/// another kind there.
Future<void> openLateLeave(BuildContext context, DaySummary d, Policy p) {
  final s = AppScope.read(context).status;
  if (lateTakesHourly(d, p, s)) {
    return openRequestForm(context, kind: ReqKind.hourly, day: d, from: p.floatStart, to: d.firstIn);
  }
  return openRequestForm(context, kind: ReqKind.wholeDay, day: d);
}

/// The kinds the connected system files, in the menus' order.
List<ReqKind> offeredKinds(Status? s) {
  final leaves = s?.offeredLeaves ?? const [];
  return [
    ReqKind.punch,
    if (leaves.any((l) => l.kind == 'hourly')) ReqKind.hourly,
    if (leaves.any((l) => l.wholeDay)) ReqKind.wholeDay,
    if (s?.canOvertime ?? true) ReqKind.overtime,
    if (s?.canMission ?? false) ReqKind.mission,
  ];
}

/// The form. `editing` is a pending request it stands in for: the result goes as the system's own
/// edit where it has one (`can_modify`, leaves and missions), else as the new request and then the
/// old one withdrawn, once the new one is in. [from] and [to] fill an hourly request's times (a late
/// entry's leave, from the floating start to the entry).
Future<void> openRequestForm(
  BuildContext context, {
  ReqKind kind = ReqKind.hourly,
  DaySummary? day,
  bool? punchIn,
  int? at,
  int? from,
  int? to,
  String? leaveKind,
  Request? editing,
  JDate? editingDay,
}) {
  return showSheet<void>(
    context,
    (context, controller) => _RequestForm(
      controller: controller,
      kind: kind,
      day: day,
      punchIn: punchIn,
      at: at,
      from: from,
      to: to,
      leaveKind: leaveKind,
      editing: editing,
      editingDay: editingDay,
    ),
  );
}

class _RequestForm extends StatefulWidget {
  const _RequestForm({
    required this.controller,
    required this.kind,
    this.day,
    this.punchIn,
    this.at,
    this.from,
    this.to,
    this.leaveKind,
    this.editing,
    this.editingDay,
  });
  final ScrollController controller;
  final ReqKind kind;
  final DaySummary? day;
  final bool? punchIn;
  final int? at, from, to;
  final String? leaveKind;
  final Request? editing;
  final JDate? editingDay;

  @override
  State<_RequestForm> createState() => _RequestFormState();
}

class _RequestFormState extends State<_RequestForm> {
  late ReqKind _kind = widget.kind;
  DaySummary? _day, _until;
  late bool _in = widget.punchIn ?? false;
  late int _at = widget.at ?? 1020;
  int _from = 900, _to = 1020;
  String? _leave = 'daily';
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    _day = widget.day;
    if (widget.leaveKind != null) _leave = widget.leaveKind;
    final e = widget.editing;
    if (e != null) {
      _note.text = e.note;
      if (e.start != null) _from = e.start!;
      if (e.end != null) _to = e.end!;
      if (e.at != null) _at = e.at!;
      _in = e.isIn;
    }
    if (_kind == ReqKind.overtime) {
      _from = 1020;
      _to = 1140;
    }
    if (widget.from != null) _from = widget.from!;
    if (widget.to != null) _to = widget.to!;
  }

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  /// The days a request can name: work days of the previous and the current period.
  List<DaySummary> _days(Store s) {
    final p = s.todayPeriod;
    final out = <DaySummary>[];
    if (p == null) return out;
    final prev = p.$2 == 1 ? (p.$1 - 1, 12) : (p.$1, p.$2 - 1);
    for (final m in [s.monthOf(prev), s.monthOf(p)]) {
      if (m != null) out.addAll(m.days.where((d) => d.workday && !out.any((o) => o.date == d.date)));
    }
    return out;
  }

  Future<T?> _choose<T>(String title, Map<T, (String, String?)> choices, T current) => showCupertinoModalPopup<T>(
    context: context,
    builder: (context) => CupertinoActionSheet(
      title: Text(title),
      actions: [
        for (final e in choices.entries)
          CupertinoActionSheetAction(
            isDefaultAction: e.key == current,
            onPressed: () => Navigator.of(context).pop(e.key),
            child: Column(
              children: [
                Text(e.value.$1),
                if (e.value.$2 != null)
                  Text(e.value.$2!, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400)),
              ],
            ),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('انصراف'),
      ),
    ),
  );

  Future<DaySummary?> _pickDay(List<DaySummary> days, DaySummary? current) async {
    if (days.isEmpty) return null;
    var i = current == null ? days.indexWhere((d) => d.isToday) : days.indexWhere((d) => d.date == current.date);
    if (i < 0) i = days.length - 1;
    final t = Tokens.of(context);
    final picked = await showCupertinoModalPopup<int>(
      context: context,
      builder: (context) {
        var sel = i;
        return Container(
          height: 320,
          padding: const EdgeInsets.only(top: 6),
          color: t.dark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
          child: SafeArea(
            top: false,
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    CupertinoButton(
                      onPressed: () => Navigator.of(context).pop(sel),
                      child: Text(
                        'انتخاب',
                        style: Type.body(t, w: FontWeight.w700, c: t.tint),
                      ),
                    ),
                  ],
                ),
                Expanded(
                  child: CupertinoPicker(
                    itemExtent: 40,
                    scrollController: FixedExtentScrollController(initialItem: i),
                    onSelectedItemChanged: (v) {
                      HapticFeedback.selectionClick();
                      sel = v;
                    },
                    children: [
                      for (final d in days)
                        Center(child: Text(longDate(d.jalali, d.weekday), style: Type.body(t, size: 19))),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
    return picked == null ? null : days[picked];
  }

  Future<void> _pickTime(String title, int initial, ValueChanged<int> set) async {
    final m = await pickTime(context, title: title, initial: initial, done: 'همین ساعت');
    if (m != null) setState(() => set(m));
  }

  Request? _request() {
    final d = _day;
    if (d == null) return null;
    final until = _until != null && _until!.date.compareTo(d.date) > 0 ? _until!.date : null;
    return switch (_kind) {
      ReqKind.punch => Request.punch(d.date, _at, _in),
      ReqKind.hourly => _to > _from ? Request.hourly(d.date, _from, _to) : null,
      ReqKind.overtime => _to > _from ? Request.overtime(d.date, _from, _to) : null,
      ReqKind.mission => _to > _from ? Request.mission(d.date, _from, _to) : null,
      ReqKind.wholeDay => Request.wholeDay(_leave ?? 'daily', d.date, until: until),
    };
  }

  /// What goes: the request, or for an edit the system's own edit, or the new one then the old
  /// one withdrawn.
  List<Request> _batch(Request req, Status? st) {
    final old = widget.editing;
    if (old == null) return [req];
    final withdraw = switch (old.type) {
      'manual_punch' => Request.withdrawPunch(old.date, old.at!, old.isIn),
      'mission' => Request.withdrawMission(old.date, old.start!, old.end!),
      _ => Request.withdrawLeave(old.id ?? '', old.date, until: old.until),
    };
    final inPlace = (st?.canModify ?? false) && old.type != 'manual_punch';
    return inPlace ? [Request.edit(withdraw, req)] : [req, withdraw];
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final st = s.status;
    final policy = st?.policy ?? const Policy();
    final days = _days(s);
    final kinds = offeredKinds(st);
    if (!kinds.contains(_kind)) _kind = kinds.first;
    final wholeKinds = (st?.offeredLeaves ?? const []).where((l) => l.wholeDay).toList();
    if (_kind == ReqKind.wholeDay && !wholeKinds.any((l) => l.kind == _leave) && wholeKinds.isNotEmpty) {
      _leave = wholeKinds.first.kind;
    }
    _day ??= days.where((d) => d.isToday).firstOrNull ?? (days.isEmpty ? null : days.last);
    final req = _request();
    final es = st?.es ?? false;
    final leaveType = wholeKinds.where((l) => l.kind == _leave).firstOrNull ?? LeaveType(_leave ?? 'daily', '');

    Widget pill(String text, VoidCallback? onTap, {bool on = false, IconData? icon}) => Pressable(
      onTap: onTap,
      semantics: text,
      scale: .95,
      builder: (context, p) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(color: Color.lerp(t.fill2, t.fill, p), borderRadius: BorderRadius.circular(10)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Text(
                text,
                key: ValueKey(text),
                style: Type.body(t, w: on ? FontWeight.w600 : FontWeight.w400, c: on ? t.tint : t.label),
              ),
            ),
            if (icon != null) ...[const SizedBox(width: 6), Icon(icon, size: 14, color: on ? t.tint : t.label2)],
          ],
        ),
      ),
    );

    final editing = widget.editing != null;
    final rows = <Widget>[
      GRow(
        dense: true,
        leading: const Text('نوع'),
        trailing: pill(
          _kind.label,
          editing
              ? null
              : () async {
                  final k = await _choose<ReqKind>('نوع درخواست', {for (final k in kinds) k: (k.label, null)}, _kind);
                  if (k == null) return;
                  setState(() {
                    _kind = k;
                    if (k == ReqKind.overtime && _from < policy.floatEnd) {
                      _from = policy.floatEnd;
                      _to = policy.floatEnd + 120;
                    }
                    if (k == ReqKind.mission) {
                      _from = st?.quickEntry ?? 480;
                      _to = st?.quickExit ?? 1020;
                    }
                  });
                },
          on: true,
          icon: editing ? null : CupertinoIcons.chevron_up_chevron_down,
        ),
      ),
      if (_kind == ReqKind.wholeDay && wholeKinds.length > 1)
        GRow(
          dense: true,
          leading: const Text('نوع مرخصی'),
          trailing: pill(leaveType.label(es), () async {
            final k = await _choose<String>('نوع مرخصی', {
              for (final l in wholeKinds) l.kind: (l.label(es), l.hint),
            }, _leave ?? 'daily');
            if (k != null) setState(() => _leave = k);
          }, icon: CupertinoIcons.chevron_up_chevron_down),
        ),
      GRow(
        dense: true,
        leading: Text(_kind == ReqKind.wholeDay ? 'از' : 'روز'),
        trailing: pill(_day == null ? 'انتخاب روز' : longDate(_day!.jalali, _day!.weekday), () async {
          final d = await _pickDay(days, _day);
          if (d != null) setState(() => _day = d);
        }),
      ),
    ];
    switch (_kind) {
      case ReqKind.punch:
        rows.add(
          GRow(
            dense: true,
            leading: const Text('کدام'),
            trailing: CupertinoSlidingSegmentedControl<bool>(
              groupValue: _in,
              onValueChanged: (v) => setState(() => _in = v ?? _in),
              children: {
                true: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text('ورود', style: Type.body(t, size: 15)),
                ),
                false: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text('خروج', style: Type.body(t, size: 15)),
                ),
              },
            ),
          ),
        );
        rows.add(
          GRow(
            dense: true,
            leading: const Text('ساعت'),
            trailing: pill(clock(_at), () => _pickTime(_in ? 'ساعت ورود' : 'ساعت خروج', _at, (m) => _at = m)),
          ),
        );
      case ReqKind.hourly || ReqKind.overtime || ReqKind.mission:
        final what = switch (_kind) {
          ReqKind.overtime => 'اضافه‌کار',
          ReqKind.mission => 'ماموریت',
          _ => 'مرخصی',
        };
        rows.add(
          GRow(
            dense: true,
            leading: const Text('از'),
            trailing: pill(clock(_from), () => _pickTime('شروع $what', _from, (m) => _from = m)),
          ),
        );
        rows.add(
          GRow(
            dense: true,
            leading: const Text('تا'),
            trailing: pill(clock(_to), () => _pickTime('پایان $what', _to, (m) => _to = m)),
          ),
        );
      case ReqKind.wholeDay:
        rows.add(
          GRow(
            dense: true,
            leading: const Text('تا'),
            trailing: pill(
              _until == null || _day == null || _until!.date.compareTo(_day!.date) <= 0
                  ? 'همان روز'
                  : longDate(_until!.jalali, _until!.weekday),
              () async {
                final later = days.where((d) => _day == null || d.date.compareTo(_day!.date) >= 0).toList();
                final d = await _pickDay(later, _until ?? _day);
                if (d != null) setState(() => _until = d);
              },
            ),
          ),
        );
    }

    final leaves = s.leaves;
    // What the request means, in the rules' own terms (the desktop's leave hints).
    final (Tone tone, String head, String body) = switch (_kind) {
      ReqKind.hourly ||
      ReqKind.overtime ||
      ReqKind.mission when _to <= _from => (Tone.bad, 'ساعت پایان باید بعد از شروع باشد', 'ساعت‌ها را درست کن.'),
      // Longer than the hourly cap (asked 1405/09/25): only a warning, the system decides.
      ReqKind.hourly when !policy.hourlyFits(_to - _from) => (
        Tone.wait,
        'مرخصی ساعتی · ${span(_to - _from)}',
        'بیشتر از ${span(policy.hourlyLeaveMax)}، سقف مرخصی ساعتی است و سامانه شاید نپذیرد. برای بیشتر، مرخصی روزانه بگیر.',
      ),
      ReqKind.hourly when _to >= policy.floatEnd => (
        Tone.ok,
        'مرخصی عصر · ${span(_to - _from)}',
        'از خروجت تا ${clock(policy.floatEnd)} حضور حساب می‌شود و تعجیل را صفر می‌کند.',
      ),
      ReqKind.hourly when _from <= policy.floatStart => (
        Tone.ok,
        'مرخصی صبح · ${span(_to - _from)}',
        'از ${clock(policy.floatStart)} تا ورودت حضور حساب می‌شود و تأخیر را صفر می‌کند. فقط از ${clock(policy.floatStart)} تا ساعت ورود معتبر است.',
      ),
      ReqKind.hourly => (
        Tone.wait,
        'مرخصی وسط روز · ${span(_to - _from)}',
        'فقط فاصله‌ی بین ترددهای آن روز را پر می‌کند؛ بیشترش حساب نمی‌شود.',
      ),
      ReqKind.overtime => (
        Tone.today,
        'اضافه‌کار · ${span(_to - _from)}',
        'اجازه‌ی کار بیشتر برای آن ساعت‌ها؛ مدیرت تأییدش می‌کند.',
      ),
      ReqKind.mission => (
        Tone.remote,
        'ماموریت دورکاری · ${span(_to - _from)}',
        'ساعت‌هایش حضور حساب می‌شود، با همان قانون‌های روز.',
      ),
      ReqKind.wholeDay => (
        Tone.leave,
        '${leaveType.label(es)} · کل روز',
        switch (_leave) {
          'daily' => 'آن روز بدون کسری حساب می‌شود و ${span(policy.dailyLeave)} از سهمیه کم می‌شود.',
          'sick' =>
            'آن روز بدون کسری حساب می‌شود و سهمیه کم نمی‌شود.${leaves?.sickAllowed != null ? ' امسال ${fa(leaves!.sickUsed ?? 0)} از ${fa(leaves.sickAllowed!)} روز گرفته‌ای.' : ''}',
          'women' =>
            'آن روز بدون کسری حساب می‌شود و سهمیه کم نمی‌شود.${leaves?.womenAllowed != null ? ' این دوره ${fa(leaves!.womenUsed ?? 0)} از ${fa(leaves.womenAllowed!)} روز.' : ''}',
          _ => 'آن روز بدون کسری حساب می‌شود و سهمیه کم نمی‌شود؛ حقوق ندارد.',
        },
      ),
      ReqKind.punch => (
        Tone.today,
        _in ? 'ورود دستی · ${clock(_at)}' : 'خروج دستی · ${clock(_at)}',
        _in && _at > policy.coreStart
            ? 'ورود بعد از ${clock(policy.coreStart)} تأخیر ساعت ثابت است و دو برابر کم می‌شود.'
            : (!_in && _at < policy.coreEnd
                  ? 'خروج پیش از ${clock(policy.coreEnd)} دو برابر کم می‌شود.'
                  : 'برای تأیید پیش مدیرت می‌رود.'),
      ),
    };
    final cost = switch (_kind) {
      ReqKind.hourly when _to > _from => _to - _from,
      ReqKind.wholeDay when _leave == 'daily' => policy.dailyLeave,
      _ => 0,
    };
    final left = leaves?.toEndOfYear;

    Future<void> review() async {
      final d = _day!;
      final batch = _batch(req!, st);
      final sent = await confirmSend(
        context,
        description: _note.text.trim(),
        days: [
          SendDay(
            title: '${weekdayName(d.weekday)} ${dayMonth(d.jalali)} · ${kindText(d.kind)}',
            note: editing ? 'ویرایش درخواست در انتظار' : 'درخواست تازه',
            requests: batch,
          ),
        ],
      );
      if (sent == true && context.mounted) Navigator.of(context).pop();
    }

    return SheetFrame(
      title: editing ? 'ویرایش درخواست' : 'درخواست تازه',
      controller: widget.controller,
      footer: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Btn('بازبینی و ارسال…', primary: true, onTap: req == null ? null : review),
          if (!editing) ...[
            const SizedBox(height: 4),
            CupertinoButton(
              onPressed: req == null
                  ? null
                  : () {
                      final d = _day!;
                      SendQueue.add(
                        SendDay(
                          title: '${weekdayName(d.weekday)} ${dayMonth(d.jalali)} · ${kindText(d.kind)}',
                          note: req.title,
                          requests: [req],
                        ),
                        _note.text.trim(),
                      );
                      HapticFeedback.mediumImpact();
                      AppScope.read(context).toast.value = 'به صف اضافه شد · ${fa(SendQueue.count)} درخواست در صف';
                      Navigator.of(context).pop();
                    },
              child: Text(
                'افزودن به صف',
                style: Type.body(t, w: FontWeight.w600, c: t.tint),
              ),
            ),
          ],
        ],
      ),
      children: [
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Group(sheet: true, children: rows),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          child: Container(
            key: ValueKey('$head$body'),
            decoration: BoxDecoration(color: t.sheetCell, borderRadius: BorderRadius.circular(24)),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                St(tone, head, style: Type.body(t, size: 15, w: FontWeight.w600)),
                const SizedBox(height: 6),
                Text(body, style: Type.note(t)),
                if (left != null && cost > 0) ...[
                  const SizedBox(height: 6),
                  Text('مانده پس از آن: ${daysHours(left - cost, policy.dailyLeave)}', style: Type.note(t)),
                ],
              ],
            ),
          ),
        ),
        Group(
          sheet: true,
          children: [
            GRow(
              dense: true,
              leading: Row(
                children: [
                  const Text('توضیح'),
                  const SizedBox(width: 14),
                  Expanded(
                    child: CupertinoTextField.borderless(
                      controller: _note,
                      placeholder: 'اختیاری، مثلاً کار شخصی',
                      style: Type.body(t, size: 15),
                      placeholderStyle: Type.body(t, size: 15, c: t.label3),
                      padding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const Foot('توضیح فقط وقتی به سامانه می‌رود که در برگه‌ی ارسال روشنش کنی.'),
      ],
    );
  }
}

/// `۲۱ روز و ۵ ساعت`: a leave balance in days of [day] minutes.
String daysHours(int minutes, int day) {
  if (day <= 0) return span(minutes);
  final neg = minutes < 0;
  final m = minutes.abs();
  final d = m ~/ day, r = m % day;
  final h = r ~/ 60, mm = r % 60;
  final parts = <String>[if (d > 0) '${fa(d)} روز', if (h > 0) '${fa(h)} ساعت', if (mm > 0) '${fa(mm)} دقیقه'];
  final s = parts.isEmpty ? '۰' : parts.join(' و ');
  return neg ? 'منفی $s' : s;
}
