/// «قوانین»: the rules the core counts by (`policy.toml`, with the user's changes over it), edited
/// as one draft as on the desktop (`pages::rules::RulesTab`): their times are checked against each
/// other, so nothing is saved until «ذخیره», and the core refuses times out of order
/// (`policy::validate`). A changed rule says its default and can go back to it.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'forms.dart';
import 'time_sheet.dart';
import 'widgets.dart';

class RulesPage extends StatefulWidget {
  const RulesPage({super.key});
  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  Json? _saved, _defaults, _draft;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final r = await AppScope.read(context).api.rules();
      if (!mounted) return;
      setState(() {
        _saved = Map.of(r['rules'] as Json);
        _defaults = r['defaults'] as Json;
        _draft = Map.of(_saved!);
      });
    } on ApiError catch (e) {
      setState(() => _error = e.message);
    }
  }

  bool get _dirty => _draft != null && _keys.any((k) => !_same(_draft![k], _saved![k]));

  static const _keys = [
    'required',
    'work_days',
    'float_start',
    'core_start',
    'core_end',
    'float_end',
    'count_from',
    'count_until',
    'evening_leave_enabled',
    'daily_leave',
    'no_punches_deficit',
    'women_days_per_period',
    'sick_days_per_year',
    'core_double',
    'fixed_shortage_double',
    'gap_free',
    'gap_needs_leave',
    'hourly_leave_max',
    'late_entry_absent',
  ];

  static bool _same(Object? a, Object? b) {
    if (a is List && b is List) return a.length == b.length && a.toSet().containsAll(b);
    return a == b;
  }

  void _put(String key, Object value) {
    HapticFeedback.selectionClick();
    setState(() {
      _draft![key] = value;
      _error = null;
    });
  }

  Future<void> _save() async {
    final s = AppScope.read(context);
    setState(() => _saving = true);
    try {
      final r = await s.api.setRules(_draft!);
      _saved = Map.of(r['rules'] as Json);
      _draft = Map.of(_saved!);
      await s.load();
      if (mounted) say(context, 'قوانین ذخیره شد');
    } on ApiError {
      _error = 'ساعت‌ها باید به این ترتیب باشند: شروع حساب، ورود شناور، شروع ساعت ثابت، پایان ساعت ثابت، خروج شناور، پایان حساب.';
    }
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final d = _draft;
    if (d == null) {
      return SubPage(title: 'قوانین', children: [if (_error != null) Problem(_error!) else const Loading()]);
    }
    final def = _defaults!;
    bool changed(String k) => !_same(d[k], def[k]);

    /// A rule's row: its name, what it is now, and (once changed) its default as a button.
    Widget rule(String k, String label, String value, {String? note, VoidCallback? onTap, Widget? trailing}) {
      final c = changed(k);
      return GRow(
        onTap: onTap,
        leading: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(child: Text(label)),
                AnimatedScale(
                  duration: const Duration(milliseconds: 220),
                  scale: c ? 1 : 0,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 6),
                    child: Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: t.orange, shape: BoxShape.circle),
                    ),
                  ),
                ),
              ],
            ),
            if (note != null) Text(note, style: Type.note(t)),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              child: c
                  ? GestureDetector(
                      onTap: () => _put(k, def[k] as Object),
                      child: Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          'بازگشت به پیش‌فرض (${_show(k, def[k])})',
                          style: Type.body(t, size: 13, c: t.accent),
                        ),
                      ),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
        trailing: trailing ?? Text(value, style: Type.body(t, c: onTap == null ? t.label2 : t.accent)),
      );
    }

    Widget time(String k, String label, {String? note}) => rule(
      k,
      label,
      clock(_i(d[k])),
      note: note,
      onTap: () async {
        final v = await pickTime(context, title: label, initial: _i(d[k]), done: 'تغییر');
        if (v != null) _put(k, v);
      },
    );

    Widget toggle(String k, String label, {String? note}) => rule(
      k,
      label,
      '',
      note: note,
      trailing: Toggle(value: d[k] == true, label: label, onChanged: (v) => _put(k, v)),
    );

    Widget step(String k, String label, int min, int max, int stepBy, String Function(int) show, {String? note}) =>
        rule(
          k,
          label,
          '',
          note: note,
          trailing: _Steps(
            value: _i(d[k]),
            min: min,
            max: max,
            step: stepBy,
            text: show(_i(d[k])),
            onChanged: (v) => _put(k, v),
          ),
        );

    final work = (d['work_days'] as List<dynamic>).cast<String>();
    return SubPage(
      title: 'قوانین',
      trailing: AnimatedOpacity(
        duration: const Duration(milliseconds: 200),
        opacity: _dirty ? 1 : 0,
        child: CupertinoButton(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          onPressed: _dirty ? () => setState(() => _draft = Map.of(_saved!)) : null,
          child: const Text('برگرداندن'),
        ),
      ),
      footer: AnimatedSlide(
        duration: const Duration(milliseconds: 320),
        curve: _dirty ? Curves.easeOutBack : Curves.easeInCubic,
        offset: Offset(0, _dirty ? 0 : 2),
        child: Btn(
          _saving ? 'در حال ذخیره…' : 'ذخیره‌ی قوانین',
          primary: true,
          onTap: _saving || !_dirty ? null : _save,
        ),
      ),
      children: [
        if (_error != null) Text(_error!, style: Type.body(t, size: 15, c: t.red)),
        Section(
          cap: 'روز کاری',
          child: Group(
            children: [
              step('required', 'کار لازم هر روز', 60, 720, 15, (v) => span(v)),
              rule(
                'work_days',
                'روزهای کاری',
                work.length == 5 && work.contains('saturday') && work.contains('wednesday')
                    ? 'شنبه تا چهارشنبه'
                    : [
                        for (final w in weekdays)
                          if (work.contains(w)) weekdayName(w),
                      ].join('، '),
                onTap: () => _pickDays(work),
              ),
              step(
                'gap_free',
                'بیرون رفتن کوتاه',
                0,
                30,
                1,
                (v) => '${fa(v)} دقیقه',
                note: 'این‌قدر یا کمتر، حضور حساب می‌شود',
              ),
              toggle(
                'gap_needs_leave',
                'بیرون رفتن بیشتر، مرخصی می‌خواهد',
                note: 'در ساعت شناور، بی‌مرخصی ساعتی، در «مشکلات» می‌آید. حساب روز عوض نمی‌شود.',
              ),
            ],
          ),
        ),
        Section(
          cap: 'ساعت‌ها',
          foot: 'به این ترتیب: شروع حساب ≤ ورود شناور ≤ ساعت ثابت ≤ خروج شناور ≤ پایان حساب.',
          child: Group(
            children: [
              time('count_from', 'شروع حساب', note: 'پیش از این حساب نمی‌شود'),
              time('float_start', 'شروع ورود شناور'),
              time('core_start', 'شروع ساعت ثابت'),
              time('core_end', 'پایان ساعت ثابت'),
              time('float_end', 'پایان خروج شناور'),
              time('count_until', 'پایان حساب', note: 'بعد از این حساب نمی‌شود'),
            ],
          ),
        ),
        Section(
          cap: 'کسری',
          child: Group(
            children: [
              toggle('core_double', 'کسری ساعت ثابت دو برابر', note: 'تأخیر بعد از شروع و رفتن پیش از پایانش'),
              toggle('fixed_shortage_double', 'کسری روز ثابت دو برابر', note: 'روزی که از ساعت ثابت بیرون می‌زند'),
              toggle('no_punches_deficit', 'روز بی‌تردد، کسری کامل', note: 'روز کاری گذشته بدون تردد و مرخصی'),
              toggle(
                'late_entry_absent',
                'ورود بعد از ساعت ثابت، کل روز',
                note: 'روز گذشته‌ای که بعد از شروع ساعت ثابت آمدی، تا مرخصی بگیری کل روز کسری است',
              ),
            ],
          ),
        ),
        Section(
          cap: 'مرخصی',
          child: Group(
            children: [
              toggle('evening_leave_enabled', 'مرخصی ساعتی عصر', note: 'از خروج تا پایان خروج شناور'),
              step('daily_leave', 'مرخصی روزانه از سهمیه', 60, 720, 15, (v) => span(v)),
              step(
                'hourly_leave_max',
                'سقف مرخصی ساعتی',
                0,
                600,
                15,
                (v) => v == 0 ? 'بی‌سقف' : span(v),
                note: 'بلندترش پیش از ارسال هشدار می‌گیرد؛ سامانه تصمیم می‌گیرد',
              ),
              step('sick_days_per_year', 'سقف استعلاجی در سال', 0, 30, 1, (v) => '${fa(v)} روز'),
              step('women_days_per_period', 'روز بانوان در دوره', 0, 5, 1, (v) => '${fa(v)} روز'),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _pickDays(List<String> work) async {
    final next = await showSheet<List<String>>(
      context,
      (context, controller) => _DaysSheet(initial: work, controller: controller),
    );
    if (next != null && next.isNotEmpty) _put('work_days', next);
  }

  static int _i(Object? v) => (v as num?)?.toInt() ?? 0;

  static String _show(String k, Object? v) => switch (v) {
    bool b => b ? 'روشن' : 'خاموش',
    List<dynamic> l => l.length == 5 ? 'شنبه تا چهارشنبه' : fa(l.length),
    num n when k.contains('days') => '${fa(n)} روز',
    num n when k == 'gap_free' => '${fa(n)} دقیقه',
    num n when k == 'hourly_leave_max' && n == 0 => 'بی‌سقف',
    num n when k == 'required' || k == 'daily_leave' || k == 'hourly_leave_max' => span(n.toInt()),
    num n => clock(n.toInt()),
    _ => '',
  };
}

/// − value + for a rule, compact.
class _Steps extends StatelessWidget {
  const _Steps({
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.text,
    required this.onChanged,
  });
  final int value, min, max, step;
  final String text;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    Widget b(IconData i, int to, String name) => CupertinoButton(
      padding: EdgeInsets.zero,
      minimumSize: const Size(40, 40),
      onPressed: to < min || to > max ? null : () => onChanged(to),
      child: Icon(i, size: 18, semanticLabel: name),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        b(CupertinoIcons.plus_circle, value + step, 'بیشتر'),
        SizedBox(
          width: 58,
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: Type.body(t, size: 15, w: FontWeight.w600),
          ),
        ),
        b(CupertinoIcons.minus_circle, value - step, 'کمتر'),
      ],
    );
  }
}

class _DaysSheet extends StatefulWidget {
  const _DaysSheet({required this.initial, required this.controller});
  final List<String> initial;
  final ScrollController controller;
  @override
  State<_DaysSheet> createState() => _DaysSheetState();
}

class _DaysSheetState extends State<_DaysSheet> {
  late final _on = {...widget.initial};
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return SheetFrame(
      title: 'روزهای کاری',
      controller: widget.controller,
      footer: Btn(
        'تغییر',
        primary: true,
        onTap: _on.isEmpty
            ? null
            : () => Navigator.of(context).pop([
                for (final w in weekdays)
                  if (_on.contains(w)) w,
              ]),
      ),
      children: [
        Group(
          sheet: true,
          children: [
            for (final w in weekdays)
              GRow(
                dense: true,
                leading: Text(weekdayName(w)),
                trailing: AnimatedOpacity(
                  duration: const Duration(milliseconds: 160),
                  opacity: _on.contains(w) ? 1 : 0,
                  child: Icon(CupertinoIcons.checkmark_alt, color: t.accent),
                ),
                onTap: () => setState(() => _on.contains(w) ? _on.remove(w) : _on.add(w)),
              ),
          ],
        ),
      ],
    );
  }
}
