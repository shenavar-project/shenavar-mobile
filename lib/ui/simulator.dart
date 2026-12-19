/// «امتحان کن» (asked 1405/09/25: "add simulator to the mobile too. and make it fully, add day-off,
/// and other things too"): an imagined day today, built from an entry and an exit, breaks, hourly
/// leaves (morning, mid-day, evening) or a whole-day leave. The core judges it under the rules in
/// effect (`simulate_day`, the desktop's Help «امتحان کن» too) as a work day that is over, so the
/// page says what Problems would raise and what the balance would take. Dart only draws: every
/// figure is the core's. Nothing is stored or sent. From Settings and the Guide.
library;

import 'dart:async';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'day_panel.dart' show TimelinePainter;
import 'forms.dart';
import 'time_sheet.dart';
import 'widgets.dart';
import 'words.dart';

/// The sliders' ends and step, minutes since midnight (the desktop's).
const _arrive = (6 * 60, 12 * 60), _leave = (13 * 60, 21 * 60), _step = 5;

/// What the day is: worked (with breaks and hourly leaves), or a whole-day leave of a kind.
const _work = 'work';

class SimulatorPage extends StatefulWidget {
  const SimulatorPage({super.key});
  @override
  State<SimulatorPage> createState() => _SimulatorPageState();
}

class _SimulatorPageState extends State<SimulatorPage> {
  String _mode = _work;
  int _arrival = 8 * 60, _departure = 17 * 60;
  final _breaks = <(int, int)>[];
  final _leaves = <(int, int)>[];
  SimDay? _sim;
  String? _error;
  int _asked = 0;
  Timer? _wait;

  @override
  void initState() {
    super.initState();
    // Start from today: its arrival (or the one noted) and its zero-deficit exit.
    final t = AppScope.read(context).today;
    final first = t?.assumedIn ?? t?.firstIn;
    if (first != null) _arrival = first.clamp(_arrive.$1, _arrive.$2);
    if (t?.exit.state == 'leave_at' && t?.exit.at != null) _departure = t!.exit.at!.clamp(_leave.$1, _leave.$2);
    _ask();
  }

  @override
  void dispose() {
    _wait?.cancel();
    super.dispose();
  }

  /// The day the inputs describe: the stays between the breaks inside entry–exit.
  Json _day() {
    if (_mode != _work) {
      return {
        'stays': <Json>[],
        'leaves': <Json>[],
        'whole_day': {'type': _mode},
      };
    }
    final departure = _departure > _arrival ? _departure : _arrival + 1;
    final outs = _breaks.where((b) => b.$2 > b.$1 && b.$1 > _arrival && b.$2 < departure).toList()
      ..sort((a, b) => a.$1.compareTo(b.$1));
    final stays = <Json>[];
    var start = _arrival;
    for (final (out, back) in outs) {
      if (out > start) {
        stays.add({'start': start, 'end': out});
        start = back;
      }
    }
    stays.add({'start': start, 'end': departure});
    return {
      'stays': stays,
      'leaves': [
        for (final (a, b) in _leaves)
          if (b > a) {'start': a, 'end': b},
      ],
    };
  }

  /// Asks the core, a beat after the last change (a slider moves many times a second); an answer to
  /// an older day is dropped.
  void _ask({bool now = false}) {
    _wait?.cancel();
    _wait = Timer(now ? Duration.zero : const Duration(milliseconds: 90), () async {
      final n = ++_asked;
      try {
        final r = await AppScope.read(context).api.simulateDay(_day());
        if (mounted && n == _asked) {
          setState(() {
            _sim = r;
            _error = null;
          });
        }
      } on ApiError catch (e) {
        if (mounted && n == _asked) setState(() => _error = e.message);
      }
    });
  }

  void _change(VoidCallback f, {bool now = true}) {
    setState(f);
    _ask(now: now);
  }

  void _preset(int a, int d, {(int, int)? out, (int, int)? leave}) {
    HapticFeedback.selectionClick();
    _change(() {
      _mode = _work;
      _arrival = a;
      _departure = d;
      _breaks
        ..clear()
        ..addAll([?out]);
      _leaves
        ..clear()
        ..addAll([?leave]);
    });
  }

  Policy get _policy => _sim?.policy ?? AppScope.read(context).status?.policy ?? const Policy();

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = AppScope.of(context);
    final sim = _sim;
    final p = _policy;
    final kinds = <String, String>{
      _work: 'روز کاری',
      'daily': 'مرخصی روزانه',
      'sick': 'استعلاجی',
      if (s.status?.womenDay ?? false) 'women': 'استعلاجی خانم‌ها',
      'unpaid': 'بدون حقوق',
    };
    int hm(int h, int m) => h * 60 + m;

    return SubPage(
      title: 'امتحان کن',
      children: [
        _Headline(sim: sim, error: _error),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Section(
              cap: 'روز',
              child: Group(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final e in kinds.entries)
                          _Chip(
                            e.value,
                            on: _mode == e.key,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _change(() => _mode = e.key);
                            },
                          ),
                      ],
                    ),
                  ),
                  SizedBox(
                    height: 48,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
                      children: [
                        for (final (label, go) in [
                          ('۸:۲۰ تا ۱۷:۲۰', () => _preset(hm(8, 20), hm(17, 20))),
                          ('ورود ۱۰:۲۰', () => _preset(hm(10, 20), hm(17, 0))),
                          ('مرخصی صبح', () => _preset(hm(10, 30), hm(17, 0), leave: (p.floatStart, hm(10, 30)))),
                          ('یک ساعت بیرون', () => _preset(hm(8, 0), hm(18, 0), out: (hm(12, 0), hm(13, 0)))),
                          ('مرخصی عصر', () => _preset(hm(8, 0), hm(15, 0), leave: (hm(15, 0), p.floatEnd))),
                          ('۷:۰۰ تا ۱۶:۰۰', () => _preset(hm(7, 0), hm(16, 0))),
                        ])
                          Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: _Chip(label, onTap: go, quiet: true),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            // A worked day's hours; a whole-day leave has none (the block folds away).
            AnimatedSize(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _mode != _work
                  ? const SizedBox(width: double.infinity)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 22),
                        Entrance(
                          index: 2,
                          child: Section(
                            cap: 'ساعت‌ها',
                            child: Group(
                              children: [
                                _Slider(
                                  label: 'ورود',
                                  value: _arrival,
                                  range: _arrive,
                                  onChanged: (v) => _change(() => _arrival = v, now: false),
                                  onPick: () => _pick('ورود', _arrival, (v) => _arrival = v),
                                ),
                                _Slider(
                                  label: 'خروج',
                                  value: _departure,
                                  range: _leave,
                                  onChanged: (v) => _change(() => _departure = v, now: false),
                                  onPick: () => _pick('خروج', _departure, (v) => _departure = v),
                                ),
                                for (final (n, b) in _breaks.indexed)
                                  _SpanRow(
                                    key: ObjectKey(b),
                                    what: 'بیرون',
                                    span: b,
                                    onPick: (first) => _pickSpan(_breaks, n, first),
                                    onRemove: () => _change(() => _breaks.removeAt(n)),
                                  ),
                                if (_breaks.length < 3)
                                  _AddRow(
                                    '+ بیرون رفتن وسط روز',
                                    onTap: () => _change(() {
                                      final at = _arrival < 12 * 60 && _departure > 13 * 60
                                          ? 12 * 60
                                          : (_arrival + _departure) ~/ 2;
                                      _breaks.add((at, at + 30));
                                    }),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 22),
                        Entrance(
                          index: 3,
                          child: Section(
                            cap: 'مرخصی ساعتی',
                            child: Group(
                              children: [
                                for (final (n, l) in _leaves.indexed)
                                  _SpanRow(
                                    key: ObjectKey(l),
                                    what: 'مرخصی',
                                    span: l,
                                    tone: Tone.leave,
                                    onPick: (first) => _pickSpan(_leaves, n, first),
                                    onRemove: () => _change(() => _leaves.removeAt(n)),
                                  ),
                                if (_leaves.length < 3) ...[
                                  _AddRow(
                                    '+ صبح، تا ورود',
                                    onTap: () => _change(
                                      () => _leaves.add((
                                        p.floatStart,
                                        _arrival > p.floatStart ? _arrival : p.floatStart + 5,
                                      )),
                                    ),
                                  ),
                                  _AddRow(
                                    '+ عصر، از خروج',
                                    onTap: () => _change(
                                      () => _leaves.add((
                                        _departure < p.floatEnd ? _departure : p.floatEnd - 5,
                                        p.floatEnd,
                                      )),
                                    ),
                                  ),
                                  if (_breaks.isNotEmpty)
                                    _AddRow('+ روی بیرون رفتن', onTap: () => _change(() => _leaves.add(_breaks.first))),
                                ],
                              ],
                            ),
                          ),
                        ),
                        if (sim != null) ...[
                          const SizedBox(height: 22),
                          Entrance(
                            index: 4,
                            child: _Bar(day: _day(), policy: p, sim: sim),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
        if (sim != null) ...[_Issues(sim: sim), _Figures(sim: sim)],
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
          child: Text(
            'با قانون‌های «تنظیمات ← قوانین» حساب می‌شود، انگار روز تمام شده. چیزی ذخیره یا فرستاده نمی‌شود.',
            style: Type.note(t),
          ),
        ),
      ],
    );
  }

  Future<void> _pick(String title, int initial, void Function(int) put) async {
    final v = await pickTime(context, title: title, initial: initial, done: 'تغییر');
    if (v != null) _change(() => put(v));
  }

  Future<void> _pickSpan(List<(int, int)> list, int n, bool first) async {
    final (a, b) = list[n];
    final v = await pickTime(context, title: first ? 'از' : 'تا', initial: first ? a : b, done: 'تغییر');
    if (v != null && n < list.length) _change(() => list[n] = first ? (v, b) : (a, v));
  }
}

/// What the day comes to, in a line, and why (the core hours, the earliest exit).
class _Headline extends StatelessWidget {
  const _Headline({required this.sim, required this.error});
  final SimDay? sim;
  final String? error;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = sim;
    final (String head, Color color) = switch (s) {
      _ when error != null => (error!, t.red),
      null => ('در حال محاسبه…', t.label2),
      _ when s.state.dailyLeave => ('این روز مرخصی است: نه کسری، نه اضافه‌کار', t.yellow),
      _ when s.lateAbsent => ('در تراز: کل روز کسری (${span(s.taken!)}) تا مرخصی بگیری', t.red),
      _ when (s.taken ?? 0) > 0 => ('این روز ${span(s.taken!)} کسری می‌آورد', t.orange),
      _ when (s.taken ?? 0) < 0 => ('این روز ${span(-s.taken!)} اضافه‌کار می‌آورد', t.green),
      _ when s.taken != null => ('این روز بدون کسری تمام می‌شود', t.green),
      _ => ('حساب نمی‌شود: ${reasonText(s.state.reason)}', t.label2),
    };
    final p = s?.policy;
    final b = s?.state.breakdown;
    final sub = [
      if (p != null && b != null && b.doubled > 0)
        'از ساعت ثابت (${clock(p.coreStart)} تا ${clock(p.coreEnd)}) گذشتی، پس کسری روز دو برابر شد'
      else if (p != null && b != null && b.late + b.early > 0)
        '${span(b.late + b.early)} از آن غیبت در ساعت ثابت است و دو برابر کم می‌شود',
      if (s?.earliestExit case final e?) 'با این ورود، از ${clock(e)} بدون کسری هستی',
    ].join(' · ');
    return Glass(
      radius: 24,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(begin: const Offset(0, .2), end: Offset.zero).animate(a),
                child: child,
              ),
            ),
            child: Text(
              head,
              key: ValueKey(head),
              style: Type.body(t, size: 20, w: FontWeight.w800, c: color),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            child: sub.isEmpty
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(sub, style: Type.sub(t).copyWith(height: 1.5)),
                  ),
          ),
        ],
      ),
    );
  }
}

/// A choice or a preset, as a pill.
class _Chip extends StatelessWidget {
  const _Chip(this.label, {required this.onTap, this.on = false, this.quiet = false});
  final String label;
  final VoidCallback onTap;
  final bool on, quiet;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: on ? t.accent : (quiet ? t.fill2 : t.fill),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: Type.body(t, size: 14, w: FontWeight.w600, c: on ? t.onButton : t.label),
          ),
        ),
      ),
    );
  }
}

/// Entry or exit: a slider, and the time, pressed for an exact one.
class _Slider extends StatelessWidget {
  const _Slider({
    required this.label,
    required this.value,
    required this.range,
    required this.onChanged,
    required this.onPick,
  });
  final String label;
  final int value;
  final (int, int) range;
  final ValueChanged<int> onChanged;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final v = value.clamp(range.$1, range.$2);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(label)),
              CupertinoButton(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 30),
                onPressed: onPick,
                child: Text(
                  clock(value),
                  style: Type.body(t, w: FontWeight.w700, c: t.accent),
                ),
              ),
            ],
          ),
          Row(
            children: [
              Text(clock(range.$1), style: Type.body(t, size: 12, c: t.label3)),
              Expanded(
                child: Semantics(
                  label: label,
                  value: clock(value),
                  child: CupertinoSlider(
                    value: v.toDouble(),
                    min: range.$1.toDouble(),
                    max: range.$2.toDouble(),
                    divisions: (range.$2 - range.$1) ~/ _step,
                    activeColor: t.accent,
                    onChanged: (x) {
                      final m = x.round();
                      if (m != value) {
                        HapticFeedback.selectionClick();
                        onChanged(m);
                      }
                    },
                  ),
                ),
              ),
              Text(clock(range.$2), style: Type.body(t, size: 12, c: t.label3)),
            ],
          ),
        ],
      ),
    );
  }
}

/// A break or an hourly leave: its two times, each pressed to change, and a remove button.
class _SpanRow extends StatelessWidget {
  const _SpanRow({
    super.key,
    required this.what,
    required this.span,
    required this.onPick,
    required this.onRemove,
    this.tone = Tone.none,
  });
  final String what;
  final (int, int) span;
  final void Function(bool first) onPick;
  final VoidCallback onRemove;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final bad = span.$2 <= span.$1;
    Widget time(int m, bool first) => CupertinoButton(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      minimumSize: const Size(0, 32),
      onPressed: () => onPick(first),
      child: Text(
        clock(m),
        style: Type.body(t, w: FontWeight.w700, c: bad ? t.red : t.accent),
      ),
    );
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 10), child: child),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
        child: Row(
          children: [
            if (tone != Tone.none) ...[Dot(tone), const SizedBox(width: 8)],
            Text(what, style: Type.body(t, w: FontWeight.w600)),
            const Spacer(),
            Text('از', style: Type.sub(t)),
            time(span.$1, true),
            Text('تا', style: Type.sub(t)),
            time(span.$2, false),
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              minimumSize: const Size(32, 32),
              onPressed: () {
                HapticFeedback.lightImpact();
                onRemove();
              },
              child: Icon(CupertinoIcons.minus_circle_fill, color: t.red, size: 22, semanticLabel: 'حذف $what'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddRow extends StatelessWidget {
  const _AddRow(this.label, {required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return GRow(
      dense: true,
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      leading: Text(label, style: Type.body(t, c: t.accent)),
    );
  }
}

/// The imagined day on the day panel's bar.
class _Bar extends StatelessWidget {
  const _Bar({required this.day, required this.policy, required this.sim});
  final Json day;
  final Policy policy;
  final SimDay sim;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final p = policy;
    final spans = [for (final s in (day['stays'] as List).cast<Json>()) ((s['start'] as int), (s['end'] as int))];
    final leaves = [for (final l in (day['leaves'] as List).cast<Json>()) ((l['start'] as int), (l['end'] as int))];
    final invalid = sim.issues.contains('invalid_leave');
    final away = _away(p, spans, invalid ? const [] : leaves);
    return Section(
      cap: 'روی محور روز',
      child: Group(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 78,
                  child: CustomPaint(
                    painter: TimelinePainter(
                      t: t,
                      from: p.floatStart,
                      to: p.floatEnd,
                      coreStart: p.coreStart,
                      coreEnd: p.coreEnd,
                      spans: spans,
                      leaves: leaves,
                      invalidLeave: invalid,
                      noted: false,
                      reveal: 1,
                      labelStyle: Type.body(t, size: 11, c: t.label2),
                    ),
                  ),
                ),
                Container(height: .5, color: t.sep, margin: const EdgeInsets.only(top: 4, bottom: 8)),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    const St(Tone.presence, 'حضور'),
                    if (leaves.isNotEmpty) St(invalid ? Tone.none : Tone.leave, invalid ? 'مرخصی حساب‌نشده' : 'مرخصی'),
                    if (away.core)
                      St(Tone.coreDeficit, 'نبودن در ساعت ثابت (${clock(p.coreStart)} تا ${clock(p.coreEnd)})'),
                    if (away.floating) const St(Tone.deficit, 'نبودن در ساعت شناور'),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Where the bar shows time away (as `TimelinePainter` draws it: red in the core hours, orange in
/// the floating ones), for its legend. Drawing only; the core counts.
({bool core, bool floating}) _away(Policy p, List<(int, int)> spans, List<(int, int)> leaves) {
  final covered = [...spans, ...leaves]..sort((a, b) => a.$1.compareTo(b.$1));
  final gaps = <(int, int)>[];
  var cursor = p.floatStart;
  for (final (a, b) in covered) {
    if (a > cursor) gaps.add((cursor, a < p.floatEnd ? a : p.floatEnd));
    if (b > cursor) cursor = b;
  }
  if (cursor < p.floatEnd && spans.isNotEmpty) gaps.add((cursor, p.floatEnd));
  gaps.removeWhere((g) => g.$2 <= g.$1);
  bool inCore((int, int) g) => g.$1 < p.coreEnd && g.$2 > p.coreStart;
  bool inFloat((int, int) g) => g.$1 < p.coreStart || g.$2 > p.coreEnd;
  return (core: gaps.any(inCore), floating: gaps.any(inFloat));
}

/// What Problems would say about the day, and the hourly cap.
class _Issues extends StatelessWidget {
  const _Issues({required this.sim});
  final SimDay sim;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final p = sim.policy;
    final lines = <(Tone, String)>[
      for (final k in sim.issues)
        ...switch (k) {
          'late_entry' => [
            (
              Tone.coreDeficit,
              'ورود بعد از ${clock(p.coreStart)}: این روز مرخصی می‌خواهد'
                  '${p.lateEntryAbsent ? '، و تا بگیری کل روز کسری است' : ''}. '
                  'مرخصی ساعتی از ${clock(p.floatStart)} تا ورود مشکل را برمی‌دارد.',
            ),
          ],
          'long_gap' => [
            (
              Tone.deficit,
              'بیرون بودن ${sim.gaps.map((g) => '${clock(g.start)} تا ${clock(g.end)}').join(' و ')} بیش از '
                  '${fa(p.gapFree)} دقیقه است: مرخصی ساعتی می‌خواهد. حساب روز عوض نمی‌شود.',
            ),
          ],
          'invalid_leave' => [
            (
              Tone.deficit,
              'مرخصی ساعتی با ترددها جور نیست: صبح فقط از ${clock(p.floatStart)} تا ورود، عصر از خروج تا '
                  '${clock(p.floatEnd)}، یا وسط روز روی بیرون رفتن. بدون آن حساب شد.',
            ),
          ],
          'unpaired_punch' => [(Tone.none, 'ورود یا خروجی جفت ندارد.')],
          _ => <(Tone, String)>[],
        },
      if (sim.leaveOverCap)
        (
          Tone.wait,
          'مرخصی ساعتی بیشتر از ${span(p.hourlyLeaveMax)} است؛ پیش از ارسال هشدار می‌گیری و سامانه شاید نپذیرد.',
        ),
    ];
    return Section(
      cap: 'در «مشکلات»',
      child: Group(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            child: Column(
              key: ValueKey(lines.map((l) => l.$2).join()),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (lines.isEmpty)
                  const GRow(leading: St(Tone.ok, 'این روز مشکلی ندارد.'))
                else
                  for (final (tone, text) in lines)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 11, 16, 11),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(padding: const EdgeInsets.only(top: 7), child: Dot(tone)),
                          const SizedBox(width: 10),
                          Expanded(child: Text(text, style: Type.body(t, size: 15).copyWith(height: 1.6))),
                        ],
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The day's formula terms and the period's balance before and after.
class _Figures extends StatelessWidget {
  const _Figures({required this.sim});
  final SimDay sim;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final p = sim.policy;
    final b = sim.state.breakdown ?? (sim.state.incomplete ? sim.state.counted : null);
    Widget row(String k, String v, {Tone? tone, bool ltr = false}) => GRow(
      dense: true,
      leading: tone == null ? Text(k) : St(tone, k),
      trailing: Text(
        v,
        textDirection: ltr ? TextDirection.ltr : null,
        style: Type.body(t, c: t.label2, w: FontWeight.w600),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (b != null)
          Section(
            cap: 'این روز',
            child: Group(
              children: [
                row('حضور', span(b.presence)),
                if (b.outside > 0) row('بیرون از ${clock(p.countFrom)} تا ${clock(p.countUntil)}', span(b.outside)),
                if (b.bridged > 0) row('فاصله‌های کوتاه، حضور حساب شد', span(b.bridged)),
                if (b.leave > 0) row('+ مرخصی ساعتی', span(b.leave), tone: Tone.leave),
                row('− تأخیر بعد از ${clock(p.coreStart)}', span(b.late), tone: Tone.coreDeficit),
                row('− خروج پیش از ${clock(p.coreEnd)}', span(b.early), tone: Tone.coreDeficit),
                row('= کارکرد', span(b.worked)),
                if (b.doubled > 0) row('+ کسری ساعت ثابت، دوباره', span(b.doubled), tone: Tone.coreDeficit),
                row('نتیجه', resultText(b.result)),
                if (sim.lateAbsent) row('در تراز: بی‌مرخصی، کل روز', resultText(sim.taken!), tone: Tone.coreDeficit),
              ],
            ),
          )
        else if (sim.state.dailyLeave)
          Section(
            cap: 'این روز',
            child: Group(children: [row('مرخصی کل روز', resultText(0), tone: Tone.leave)]),
          ),
        if (b != null || sim.state.dailyLeave) const SizedBox(height: 22),
        Section(
          cap: 'تراز دوره',
          child: Group(
            children: [
              row('پیش از این روز', balance(sim.balanceBefore), ltr: true),
              row('پس از این روز', sim.balanceAfter == null ? '–' : balance(sim.balanceAfter!), ltr: true),
              row('از سهمیه مرخصی', sim.leaveUsed > 0 ? span(sim.leaveUsed) : 'هیچ'),
              if (sim.catchUpAfter case final c?)
                row('برای صفر شدن در ${fa(c.daysLeft)} روز کاری بعد', 'روزی ${span(c.perDay)} بیشتر'),
            ],
          ),
        ),
      ],
    );
  }
}
