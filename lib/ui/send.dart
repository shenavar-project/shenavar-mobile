/// The confirm sheet (artboard 5): the only place a request leaves the phone (the desktop's
/// `send.rs`). It names the server and lists every request by day. Before sending, a day's row can
/// change its time, become a daily leave (when both its times are new), go as a telework mission
/// (a remote day, while the system files them), or be left out; each change is checked again by
/// the core (`preview_requests`: each request's check, each period's balance before → after).
/// It sends one request at a time and only on the button; a withdrawal goes only after its day's
/// new request is in. «ارسال دوباره» resends only what didn't reach the system.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'motion.dart';
import 'time_sheet.dart';
import 'widgets.dart';
import 'words.dart';

/// One day's requests and how the sheet introduces them.
class SendDay {
  const SendDay({required this.title, required this.requests, this.note, this.tone = Tone.today});
  final String title;
  final String? note;
  final Tone tone;
  final List<Request> requests;
}

/// «افزودن به صف»: requests kept in the app's memory (not on disk) to go together. The queue
/// empties when its batch starts sending, not when the sheet opens, so a canceled send keeps it.
class SendQueue {
  SendQueue._();
  static final items = ValueNotifier<List<(SendDay, String)>>(const []);

  static void add(SendDay day, String description) => items.value = [...items.value, (day, description)];

  /// The requests waiting (a day's entry and exit are two): the number on the icon that leads here.
  static int get count => items.value.fold(0, (n, e) => n + e.$1.requests.length);
  static void removeAt(int i) => items.value = [...items.value]..removeAt(i);

  /// Opens the confirm sheet for the whole queue.
  static Future<void> send(BuildContext context) {
    final q = items.value;
    final notes = {for (final e in q) e.$2}..remove('');
    return confirmSend(
      context,
      days: [for (final e in q) e.$1],
      description: notes.join('، '),
      onStart: () => items.value = const [],
    );
  }
}

/// Opens the confirm sheet. Returns true once something was sent. `strict` (the Excel import and
/// «ثبت سریع» on the desktop): nothing goes until every request passes its check.
Future<bool?> confirmSend(
  BuildContext context, {
  required List<SendDay> days,
  int? balanceBefore,
  int? balanceAfter,
  String? periodName,
  String description = '',
  bool strict = false,
  VoidCallback? onStart,
}) {
  return showSheet<bool>(
    context,
    (context, controller) =>
        _SendSheet(days: days, controller: controller, description: description, strict: strict, onStart: onStart),
  );
}

enum _Phase { review, sending, sent, offline }

enum _RowState { ready, sending, found, failed, skipped }

/// What a day becomes: as given, a whole-day leave, or (a remote day) a mission.
enum _Mode { asIs, daily, mission }

class _SendSheet extends StatefulWidget {
  const _SendSheet({
    required this.days,
    required this.controller,
    required this.description,
    required this.strict,
    this.onStart,
  });
  final List<SendDay> days;
  final ScrollController controller;
  final String description;
  final bool strict;
  final VoidCallback? onStart;

  @override
  State<_SendSheet> createState() => _SendSheetState();
}

class _SendSheetState extends State<_SendSheet> {
  late final List<List<Request>> _given = [
    for (final d in widget.days) [...d.requests],
  ];
  late final List<bool> _keep = [for (final _ in widget.days) true];
  late final List<_Mode?> _mode = [for (final _ in widget.days) null];
  late bool _asMission = AppScope.read(context).status?.remoteAsMission ?? false;
  _Phase _phase = _Phase.review;
  bool _sendNote = false;
  String? _error;
  Preview? _preview;
  bool _checking = true;
  int _ask = 0;

  /// The plan frozen at the first «ارسال»: per day, its requests and each one's state.
  List<List<Request>>? _plan;
  List<List<_RowState>>? _rows;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  DaySummary? _summary(String date) {
    final s = AppScope.read(context);
    for (final p in [s.period, s.todayPeriod]) {
      final m = p == null ? null : s.monthOf(p);
      final d = m?.days.where((d) => d.date == date).firstOrNull;
      if (d != null) return d;
    }
    return null;
  }

  /// A day's new entry and exit, when the batch has both (and nothing else for the day).
  (Request, Request)? _pair(List<Request> rs) {
    final ins = rs.where((r) => r.isPunch && r.isIn).toList();
    final outs = rs.where((r) => r.isPunch && !r.isIn).toList();
    if (ins.length != 1 || outs.length != 1 || rs.length != 2) return null;
    return (ins.first, outs.first);
  }

  bool _remote(int i) {
    final rs = _given[i];
    if (rs.isEmpty) return false;
    return _summary(rs.first.date)?.kind == DayKind.telework;
  }

  /// What a day sends, after its mode and the mission switch.
  List<Request> _effective(int i) {
    final rs = _given[i];
    final pair = _pair(rs);
    final canMission = AppScope.read(context).status?.canMission ?? false;
    final mode = _mode[i] ?? (pair != null && canMission && _asMission && _remote(i) ? _Mode.mission : _Mode.asIs);
    if (pair == null) return rs;
    return switch (mode) {
      _Mode.daily => [Request.daily(pair.$1.date)],
      _Mode.mission => [Request.mission(pair.$1.date, pair.$1.at!, pair.$2.at!)],
      _Mode.asIs => rs,
    };
  }

  List<List<Request>> get _days => [
    for (var i = 0; i < _given.length; i++) _keep[i] ? _effective(i) : const <Request>[],
  ];

  List<Request> get _flat => [for (final d in _days) ...d];

  String _withNote(Request r) => _sendNote ? widget.description : '';

  /// Asks the core what the batch would do (debounced by call number: the last one wins).
  Future<void> _check() async {
    if (!mounted) return;
    final n = ++_ask;
    setState(() => _checking = true);
    final flat = _flat;
    try {
      final p = flat.isEmpty ? null : await AppScope.read(context).api.preview(flat, strict: widget.strict);
      if (!mounted || n != _ask) return;
      setState(() {
        _preview = p;
        _checking = false;
      });
    } on ApiError {
      if (mounted && n == _ask) setState(() => _checking = false);
    }
  }

  /// The check of the k-th request of day i, in the flat list the preview answered for.
  String _checkOf(int i, int k) {
    final p = _preview;
    if (p == null || _plan != null) return 'ok';
    var at = 0;
    for (var d = 0; d < i; d++) {
      at += _days[d].length;
    }
    at += k;
    return at < p.checks.length ? p.checks[at] : 'ok';
  }

  bool get _blocked {
    final st = AppScope.read(context).status;
    if (st?.canWithdraw == false && _flat.any((r) => r.isWithdrawal)) return true;
    if (!widget.strict || _preview == null) return false;
    return _preview!.checks.any((c) => c != 'ok' && c != 'replaces' && !Preview.warn.contains(c));
  }

  Future<void> _send() async {
    final s = AppScope.read(context);
    HapticFeedback.mediumImpact();
    if (_plan == null) {
      widget.onStart?.call();
      _plan = _days;
      _rows = [
        for (final d in _plan!) [for (final _ in d) _RowState.ready],
      ];
    }
    final plan = _plan!, rows = _rows!;
    setState(() {
      _phase = _Phase.sending;
      _error = null;
    });
    var offline = false;
    for (var i = 0; i < plan.length && !offline; i++) {
      var dayFailed = false;
      for (var k = 0; k < plan[i].length; k++) {
        if (rows[i][k] == _RowState.found) continue;
        final r = plan[i][k];
        // A withdrawal only once the day's new request is in: never leave the day with neither.
        if (r.isWithdrawal && dayFailed) {
          _set(() => rows[i][k] = _RowState.skipped);
          continue;
        }
        _set(() => rows[i][k] = _RowState.sending);
        try {
          await s.api.submit(r.withNote(_withNote(r)));
          _set(() => rows[i][k] = _RowState.found);
          HapticFeedback.lightImpact();
        } on ApiError catch (e) {
          dayFailed = true;
          _set(() {
            rows[i][k] = _RowState.failed;
            _error = e.code == 'unconfirmed'
                ? 'فرستاده شد ولی در بایگانی پیدا نشد. پیش از ارسال دوباره، در سامانه نگاه کن.'
                : e.message;
          });
          if (e.offline) {
            offline = true;
            break;
          }
        }
      }
    }
    for (final d in rows) {
      for (var k = 0; k < d.length; k++) {
        if (d[k] == _RowState.sending) d[k] = _RowState.failed;
      }
    }
    if (!offline) await s.load();
    HapticFeedback.heavyImpact();
    _set(() => _phase = offline ? _Phase.offline : _Phase.sent);
  }

  void _set(VoidCallback f) {
    if (mounted) {
      setState(f);
    } else {
      f();
    }
  }

  int get _total => _plan == null ? _flat.length : [for (final d in _plan!) ...d].length;
  int get _done => _rows == null ? 0 : [for (final d in _rows!) ...d].where((r) => r == _RowState.found).length;
  bool get _anyFailed =>
      _rows != null && [for (final d in _rows!) ...d].any((r) => r == _RowState.failed || r == _RowState.skipped);

  Future<void> _editTime(int i, Request r) async {
    if (r.at == null || _phase != _Phase.review) return;
    final m = await pickTime(context, title: r.title, initial: r.at!, done: 'همین ساعت');
    if (m == null) return;
    setState(() {
      final k = _given[i].indexOf(r);
      if (k >= 0) _given[i][k] = r.withAt(m);
    });
    _check();
  }

  Future<void> _dayMenu(int i) async {
    final st = AppScope.read(context).status;
    final pair = _pair(_given[i]);
    final current = _mode[i] ?? _Mode.asIs;
    final pick = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: Text(widget.days[i].title),
        actions: [
          if (pair != null && current != _Mode.asIs)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop('as_is'),
              child: const Text('ورود و خروج'),
            ),
          if (pair != null && current != _Mode.daily)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop('daily'),
              child: const Text('مرخصی روزانه به جایش'),
            ),
          if (pair != null && (st?.canMission ?? false) && current != _Mode.mission)
            CupertinoActionSheetAction(
              onPressed: () => Navigator.of(context).pop('mission'),
              child: const Text('ماموریت دورکاری به جایش'),
            ),
          if (widget.days.length > 1 || _given.length > 1)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () => Navigator.of(context).pop('drop'),
              child: const Text('نفرستادن این روز'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('انصراف'),
        ),
      ),
    );
    if (pick == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      switch (pick) {
        case 'drop':
          _keep[i] = false;
        case 'daily':
          _mode[i] = _Mode.daily;
        case 'mission':
          _mode[i] = _Mode.mission;
        default:
          _mode[i] = _Mode.asIs;
      }
    });
    _check();
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final st = s.status;
    final demo = s.api.isDemo;
    final total = _total;
    final done = _done;
    final title = switch (_phase) {
      _Phase.review => 'ارسال به سامانه',
      _Phase.sending => 'در حال ارسال…',
      _Phase.sent => _anyFailed ? 'بخشی فرستاده شد' : 'فرستاده شد',
      _Phase.offline => 'سامانه در دسترس نیست',
    };
    final arrived = _phase == _Phase.sent && !_anyFailed;
    final serverTone = _phase == _Phase.offline ? t.gray : (arrived ? t.green : (demo ? t.teal : t.orange));
    final remoteDays = [
      for (var i = 0; i < _given.length; i++)
        if (_keep[i] && _pair(_given[i]) != null && _remote(i)) i,
    ];
    final withdrawRefused = st?.canWithdraw == false && _flat.any((r) => r.isWithdrawal);
    final children = <Widget>[
      // Where the requests go, ringed in its color.
      AnimatedContainer(
        duration: const Duration(milliseconds: 360),
        decoration: BoxDecoration(
          color: t.sheetCell,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _phase == _Phase.offline ? t.sep : serverTone.withValues(alpha: .55), width: 1.5),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Breathes while the requests go; pops a check and a burst of dots when they all arrived.
            Burst(
              on: arrived,
              color: serverTone,
              child: Pulse(
                on: _phase == _Phase.sending,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 360),
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(color: serverTone, borderRadius: BorderRadius.circular(10)),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    transitionBuilder: (child, a) => ScaleTransition(
                      scale: a,
                      child: FadeTransition(opacity: a, child: child),
                    ),
                    child: arrived
                        ? const PopIn(
                            key: ValueKey('arrived'),
                            child: Icon(CupertinoIcons.checkmark_alt, size: 22, color: Color(0xCC000000)),
                          )
                        : Icon(
                            key: ValueKey('$_phase$demo'),
                            _phase == _Phase.offline
                                ? CupertinoIcons.wifi_slash
                                : (demo ? CupertinoIcons.device_phone_portrait : CupertinoIcons.tray_2),
                            size: 20,
                            color: const Color(0xCC000000),
                          ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _phase == _Phase.offline ? 'از این شبکه جواب نمی‌دهد' : (demo ? 'سامانه‌ی آزمایشی' : 'سامانه'),
                    style: Type.body(t, w: FontWeight.w700),
                  ),
                  Directionality(
                    textDirection: demo ? TextDirection.rtl : TextDirection.ltr,
                    child: Text(s.api.server, style: Type.body(t, size: 15, c: t.label2)),
                  ),
                  Text(switch (_phase) {
                    _Phase.offline =>
                      'سامانه فقط از شبکه اداره در دسترس است. ${done == 0 ? 'هیچ درخواستی فرستاده نشد.' : '${fa(done)} درخواست رسید و بقیه نه.'}',
                    _Phase.sent =>
                      demo
                          ? 'به سامانه‌ی آزمایشی روی همین گوشی رفت؛ به سامانه‌ی واقعی چیزی نرفت.'
                          : 'در انتظار تأیید مدیرت است. تا آن موقع، این روز مثل تأییدشده حساب می‌شود.',
                    _ =>
                      demo
                          ? 'سامانه‌ی آزمایشی روی همین گوشی؛ چیزی بیرون نمی‌رود.'
                          : 'درخواست‌ها برای تأیید مدیرت می‌روند.',
                  }, style: Type.note(t)),
                ],
              ),
            ),
          ],
        ),
      ),
      if (_phase != _Phase.review) _progress(t, done, total, demo),
      if (withdrawRefused)
        Text(
          'این سامانه هنوز درخواست را پس نمی‌گیرد؛ این دسته فرستاده نمی‌شود.',
          style: Type.body(t, size: 15, c: t.red),
        ),
      Section(
        sheet: true,
        cap: '${fa(_keep.where((k) => k).length)} روز · ${fa(total)} درخواست',
        child: Column(
          children: [
            for (var i = 0; i < _given.length; i++)
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, a) => SizeTransition(
                  sizeFactor: a,
                  alignment: AlignmentDirectional.topCenter,
                  child: FadeTransition(opacity: a, child: child),
                ),
                child: _keep[i]
                    ? Padding(
                        key: ValueKey('day$i'),
                        padding: EdgeInsets.only(top: i == 0 ? 0 : 10),
                        child: Entrance(index: math.min(i, 8), child: _dayGroup(context, i)),
                      )
                    : SizedBox(key: ValueKey('gone$i'), width: double.infinity),
              ),
          ],
        ),
      ),
      Group(
        sheet: true,
        children: [
          if ((st?.canMission ?? false) && remoteDays.isNotEmpty)
            GRow(
              dense: true,
              leading: const Stacked('ارسال دورکاری به‌صورت ماموریت', 'روزهای دورکاری، به جای ورود و خروج'),
              trailing: Toggle(
                label: 'ارسال دورکاری به‌صورت ماموریت',
                value: _asMission,
                onChanged: _phase == _Phase.review
                    ? (v) {
                        setState(() {
                          _asMission = v;
                          for (final i in remoteDays) {
                            if (_mode[i] != _Mode.daily) _mode[i] = null;
                          }
                        });
                        _check();
                      }
                    : null,
              ),
            ),
          if (widget.description.isNotEmpty)
            GRow(
              dense: true,
              leading: Stacked('فرستادن توضیح به سامانه', 'توضیح: «${widget.description}»'),
              trailing: Toggle(
                label: 'فرستادن توضیح به سامانه',
                value: _sendNote,
                onChanged: _phase == _Phase.review ? (v) => setState(() => _sendNote = v) : null,
              ),
            ),
          for (final p in _preview?.periods ?? const <({JDate month, int before, int after})>[])
            GRow(
              dense: true,
              leading: Stacked(
                'تراز ${periodTitle(p.month.year, p.month.month)}',
                p.after == p.before
                    ? 'این ساعت‌ها از قبل در شناور حساب شده‌اند.'
                    : 'با همین درخواست‌ها، اگر تأیید شوند.',
              ),
              trailing: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      balance(p.before),
                      style: Type.body(t, size: 15, w: FontWeight.w600, c: t.label2),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: Icon(CupertinoIcons.arrow_right, size: 14, color: t.label2),
                    ),
                    CountTo(
                      key: ValueKey(p.after),
                      from: p.before,
                      to: p.after,
                      text: balance,
                      style: Type.body(t, size: 15, w: FontWeight.w700, c: p.after > 0 ? t.orange : t.label),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ];
    final blocked = _blocked;
    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Text(
              key: ValueKey('$_phase$_error$blocked'),
              switch (_phase) {
                _Phase.review when blocked && widget.strict => 'تا همه‌ی ردیف‌ها درست نشوند، چیزی نمی‌رود.',
                _Phase.review =>
                  total == 1 ? 'فقط همین یک درخواست فرستاده می‌شود.' : 'فقط همین ${fa(total)} درخواست فرستاده می‌شوند.',
                _Phase.offline => 'در اداره، «ارسال دوباره» را بزن. شناور خودش چیزی نمی‌فرستد.',
                _ => _error ?? '',
              },
              textAlign: TextAlign.center,
              style: Type.note(t),
            ),
          ),
        ),
        switch (_phase) {
          _Phase.review => Btn(
            _checking ? 'در حال بررسی…' : (total == 1 ? 'ارسال ۱ درخواست' : 'ارسال ${fa(total)} درخواست'),
            primary: true,
            onTap: total == 0 || blocked || (_checking && widget.strict) ? null : _send,
          ),
          _Phase.sending => const Btn('در حال ارسال…', primary: true),
          _Phase.offline => Btn('ارسال دوباره', primary: true, onTap: _send),
          _Phase.sent when _anyFailed => Row(
            children: [
              Expanded(child: Btn('بستن', onTap: () => Navigator.of(context).pop(true))),
              const SizedBox(width: 10),
              Expanded(child: Btn('ارسال دوباره', primary: true, onTap: _send)),
            ],
          ),
          _Phase.sent => Btn('بستن', onTap: () => Navigator.of(context).pop(true)),
        },
      ],
    );
    return SheetFrame(title: title, controller: widget.controller, footer: footer, children: children);
  }

  Widget _progress(Tokens t, int done, int total, bool demo) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 6,
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: total == 0 ? 0 : done / total),
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutCubic,
              builder: (context, v, _) => Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: t.fill)),
                  FractionallySizedBox(
                    widthFactor: v,
                    child: Sheen(
                      on: _phase == _Phase.sending,
                      child: SizedBox.expand(child: ColoredBox(color: _phase == _Phase.offline ? t.gray : t.green)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          _phase == _Phase.sending
              ? '${fa(done)} از ${fa(total)} فرستاده شد'
              : '${fa(done)} از ${fa(total)} رسید${_phase == _Phase.sent ? ' · بایگانی سامانه دوباره خوانده شد' : ''}',
          style: Type.note(t),
        ),
      ],
    ),
  );

  Widget _dayGroup(BuildContext context, int i) {
    final t = Tokens.of(context);
    final d = widget.days[i];
    final rs = _plan?[i] ?? _effective(i);
    final mode = _mode[i];
    final canChange = _phase == _Phase.review && (_pair(_given[i]) != null || _given.length > 1);
    return Group(
      sheet: true,
      children: [
        GRow(
          dense: true,
          leading: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(d.title, style: Type.body(t, w: FontWeight.w700)),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: St(key: ValueKey(mode), mode == _Mode.daily ? Tone.leave : d.tone, switch (mode) {
                  _Mode.daily => 'به جای ورود و خروج، مرخصی روزانه',
                  _Mode.mission => 'به جای ورود و خروج، ماموریت',
                  _ => d.note ?? '',
                }),
              ),
            ],
          ),
          trailing: canChange
              ? Pressable(
                  semantics: 'تغییر این روز',
                  onTap: () => _dayMenu(i),
                  builder: (context, p) => Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(color: Color.lerp(t.fill2, t.fill, p), shape: BoxShape.circle),
                    child: Icon(CupertinoIcons.ellipsis, size: 18, color: t.label),
                  ),
                )
              : null,
        ),
        for (var k = 0; k < rs.length; k++) _requestRow(context, i, k, rs[k]),
      ],
    );
  }

  Widget _requestRow(BuildContext context, int i, int k, Request r) {
    final t = Tokens.of(context);
    final state = _rows?[i][k] ?? _RowState.ready;
    final check = _checkOf(i, k);
    final checkText = Preview.text(check);
    final warn = Preview.warn.contains(check) || !widget.strict;
    final (Tone tone, String text) = switch (state) {
      _RowState.ready when _checking && _plan == null => (Tone.today, 'در حال بررسی…'),
      _RowState.ready when checkText.isNotEmpty => (warn ? Tone.wait : Tone.bad, checkText),
      _RowState.ready => (Tone.today, 'آماده'),
      _RowState.sending => (Tone.wait, 'در حال ارسال…'),
      _RowState.found => (Tone.ok, r.isWithdrawal ? 'پس گرفته شد' : 'در سامانه پیدا شد · در انتظار تأیید'),
      _RowState.failed => (Tone.off, 'فرستاده نشد'),
      _RowState.skipped => (Tone.off, 'نرفت، چون درخواست تازه نرسید'),
    };
    final editable = _phase == _Phase.review && r.isPunch && _mode[i] == null;
    return GRow(
      dense: true,
      leading: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(r.title),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .35), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: Row(
              key: ValueKey('$state$text'),
              mainAxisSize: MainAxisSize.min,
              children: [
                if (state == _RowState.ready && checkText.isEmpty && !_checking)
                  _Ring(color: t.accent)
                else if (state == _RowState.sending || (_checking && _plan == null))
                  const CupertinoActivityIndicator(radius: 5)
                else if (state == _RowState.found)
                  PopIn(child: Icon(CupertinoIcons.checkmark_circle_fill, size: 13, color: t.green))
                else if (state == _RowState.failed || state == _RowState.skipped)
                  Shake(child: Dot(tone))
                else
                  Dot(tone),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(text, style: Type.body(t, size: 13, c: t.label2)),
                ),
              ],
            ),
          ),
        ],
      ),
      trailing: editable
          ? Pressable(
              semantics: 'تغییر ساعت',
              onTap: () => _editTime(i, r),
              builder: (context, p) => Container(
                height: 36,
                constraints: const BoxConstraints(minWidth: 72),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Color.lerp(t.fill2, t.fill, p),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(r.when, style: Type.body(t, w: FontWeight.w600)),
              ),
            )
          : Text(r.when, style: Type.body(t, size: 15, w: FontWeight.w600)),
    );
  }
}

/// «آماده»: an empty accent ring.
class _Ring extends StatelessWidget {
  const _Ring({required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 9,
    height: 9,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      border: Border.all(color: color, width: 1.5),
    ),
  );
}
