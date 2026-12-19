/// The calendar's other layout (asked 1405/09/28: "we have table view for the calendar in the
/// desktop, do the same for mobile too"): the desktop's sheet (`pages::month::sheet`), the period's
/// days one under another, a row each like a spreadsheet, searched as you type and filtered by
/// status or kind. On a phone's width the entry and exit keep a column each and the note goes under
/// its row; nothing scrolls sideways (a sideways drag is the shell's and the period's).
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'widgets.dart';
import 'words.dart';

/// The two layouts' switch, at the end of the calendar's headline: cells or a table.
class LayoutSwitch extends StatelessWidget {
  const LayoutSwitch({super.key, required this.table, required this.onChanged});
  final bool table;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    Widget icon(IconData i, String label, bool on) => Semantics(
      label: label,
      selected: on,
      button: true,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Icon(i, size: 18, color: on ? t.label : t.label2),
      ),
    );
    return CupertinoSlidingSegmentedControl<bool>(
      groupValue: table,
      backgroundColor: t.fill,
      // A lighter thumb in the dark, as iOS's own (a cell-colored one sank into the track).
      thumbColor: t.dark ? Color.lerp(t.cell, t.label, .28)! : t.cell,
      padding: const EdgeInsets.all(3),
      children: {
        false: icon(CupertinoIcons.square_grid_2x2, 'نمایش خانه‌خانه', !table),
        true: icon(CupertinoIcons.list_bullet, 'نمایش جدولی', table),
      },
      onValueChanged: (v) {
        if (v == null || v == table) return;
        HapticFeedback.selectionClick();
        onChanged(v);
      },
    );
  }
}

/// The period's days as a table: the search, the filters and their count, then a header row and
/// one row per day (striped by its place among those shown). A tap opens the day's panel, a long
/// press its requests, as the month's cells do.
class CalendarTable extends StatelessWidget {
  const CalendarTable({
    super.key,
    required this.month,
    required this.search,
    required this.filter,
    required this.onFilter,
    required this.onTap,
    required this.onLong,
  });
  final Month month;

  /// The search, kept by the calendar while it is open: switching layouts or periods keeps it.
  final TextEditingController search;
  final DayFilter filter;
  final ValueChanged<DayFilter> onFilter;
  final ValueChanged<DaySummary> onTap;
  final ValueChanged<DaySummary> onLong;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final es = AppScope.of(context).status?.es ?? false;
    final rows = [for (final d in month.days) DayRow.of(d, es: es)];
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: search,
      builder: (context, value, _) {
        final q = value.text.trim();
        final shown = [
          for (final r in rows)
            if (filter.keeps(r.day) && (q.isEmpty || foldMatches(r.hay, q))) r,
        ];
        final filtered = q.isNotEmpty || filter != DayFilter.all;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            CupertinoSearchTextField(
              controller: search,
              placeholder: 'جستجو: ۱۲ مهر، ۰۸:۳۰، تعطیل، کسری…',
              style: Type.body(t, size: 15),
              placeholderStyle: Type.body(t, size: 15, c: t.label3),
              backgroundColor: t.cell,
              borderRadius: BorderRadius.circular(12),
              itemColor: t.label2,
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final f in DayFilter.values)
                  _FilterChip(
                    f.label,
                    on: f == filter,
                    onTap: () {
                      HapticFeedback.selectionClick();
                      onFilter(f);
                    },
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Semantics(
                liveRegion: true,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  layoutBuilder: (current, previous) =>
                      Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
                  child: Text(
                    filtered ? '${fa(shown.length)} روز از ${fa(rows.length)}' : '${fa(rows.length)} روز',
                    key: ValueKey((shown.length, filtered)),
                    style: Type.cap(t),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(22 * t.round),
              child: ColoredBox(
                color: t.cell,
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment.topCenter,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _HeaderRow(),
                      for (final (n, r) in shown.indexed)
                        _DayRowView(
                          key: ValueKey(r.day.date),
                          row: r,
                          odd: n.isOdd,
                          index: n,
                          onTap: () {
                            FocusScope.of(context).unfocus();
                            onTap(r.day);
                          },
                          onLong: () {
                            FocusScope.of(context).unfocus();
                            onLong(r.day);
                          },
                        ),
                      if (shown.isEmpty)
                        _Nothing(
                          text: q.isEmpty ? 'با این فیلترها روزی نیست.' : 'روزی با «$q» پیدا نشد.',
                          onClear: () {
                            search.clear();
                            onFilter(DayFilter.all);
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The columns' widths, shared by the header and the rows: the date fixed, the rest by flex.
const _dateW = 48.0;
const _flex = (status: 13, entry: 10, exit: 10, worked: 9, result: 10);

class _HeaderRow extends StatelessWidget {
  const _HeaderRow();

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = Type.body(t, size: 12, w: FontWeight.w700, c: t.label2);
    Widget c(String text, int flex) => Expanded(
      flex: flex,
      child: Text(text, style: s, maxLines: 1),
    );
    // Read row by row by a screen reader; the header would only repeat the rows' labels.
    return ExcludeSemantics(
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 8),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: t.sep, width: .5)),
        ),
        child: Row(
          children: [
            SizedBox(
              width: _dateW,
              child: Text('روز', style: s),
            ),
            c('وضعیت', _flex.status),
            c('ورود', _flex.entry),
            c('خروج', _flex.exit),
            c('کارکرد', _flex.worked),
            c('نتیجه', _flex.result),
          ],
        ),
      ),
    );
  }
}

class _DayRowView extends StatelessWidget {
  const _DayRowView({
    super.key,
    required this.row,
    required this.odd,
    required this.index,
    required this.onTap,
    required this.onLong,
  });
  final DayRow row;
  final bool odd;
  final int index;
  final VoidCallback onTap, onLong;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final d = row.day;
    final off = d.state.off;
    final future = d.state.future && !d.isToday;
    final ink = off || future ? t.label2 : t.label;
    final text = Type.body(t, size: 13, c: ink).copyWith(height: 1.3);
    final note = row.note.isNotEmpty && row.note != row.status ? row.note : null;

    Widget time(String v, bool miss) => Text(
      miss ? 'ندارد' : v,
      style: miss
          ? text.copyWith(
              color: t.gray,
              fontWeight: FontWeight.w600,
              decoration: TextDecoration.underline,
              decorationStyle: TextDecorationStyle.dashed,
              decorationColor: t.gray,
            )
          : text,
    );

    final label = [
      longDate(d.jalali, d.weekday),
      row.status,
      'ورود ${row.entryMiss ? 'ندارد' : row.entry}',
      'خروج ${row.exitMiss ? 'ندارد' : row.exit}',
      if (row.worked != '—') 'کارکرد ${row.worked}',
      if (row.result != '—') 'نتیجه ${dayResult(d)}',
      ?note,
    ].join('، ');

    // Rows come in one after another (as the desktop's, the first sixteen staggered).
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 260 + index.clamp(0, 16) * 22),
      curve: Curves.easeOutCubic,
      builder: (context, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(offset: Offset(0, (1 - v) * 10), child: child),
      ),
      child: Semantics(
        label: label,
        button: true,
        excludeSemantics: true,
        child: _Press(
          onTap: onTap,
          onLong: onLong,
          builder: (pressed) => AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
            color: pressed
                ? t.fill
                : d.isToday
                ? t.accent.withValues(alpha: .09)
                : off
                ? t.fill2
                : odd
                ? t.fill2.withValues(alpha: t.fill2.a * .55)
                : const Color(0x00000000),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: _dateW,
                      child: _Date(day: d),
                    ),
                    Expanded(
                      flex: _flex.status,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(end: 4),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Dot(d.isToday && d.state.future ? Tone.today : dayTone(d), size: 7),
                            ),
                            const SizedBox(width: 5),
                            Expanded(child: Text(row.status, style: text, maxLines: 2)),
                          ],
                        ),
                      ),
                    ),
                    Expanded(flex: _flex.entry, child: time(row.entry, row.entryMiss)),
                    Expanded(flex: _flex.exit, child: time(row.exit, row.exitMiss)),
                    Expanded(
                      flex: _flex.worked,
                      child: Text(row.worked, style: text.copyWith(fontWeight: FontWeight.w700)),
                    ),
                    Expanded(
                      flex: _flex.result,
                      // The sign leads, left to right, as the balance writes it.
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: Text(
                            row.result,
                            style: text.copyWith(color: t.label2, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: _dateW, top: 3),
                    child: Text(
                      note,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Type.body(t, size: 12, c: t.label2).copyWith(height: 1.35),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The day's number over its weekday; today's number in the accent's pill, as on the month.
class _Date extends StatelessWidget {
  const _Date({required this.day});
  final DaySummary day;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final off = day.state.off || (day.state.future && !day.isToday);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: day.isToday ? const EdgeInsets.symmetric(horizontal: 7) : EdgeInsets.zero,
          decoration: day.isToday ? BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(999)) : null,
          child: Text(
            fa(day.jalali.day),
            style: Type.body(
              t,
              size: 15,
              w: FontWeight.w800,
              c: day.isToday ? const Color(0xFFFFFFFF) : (off ? t.label2 : t.label),
            ).copyWith(height: 1.3),
          ),
        ),
        Text(weekdayName(day.weekday), maxLines: 1, style: Type.body(t, size: 11, c: t.label2).copyWith(height: 1.3)),
      ],
    );
  }
}

/// A row's press: lit while held, a tap or a long press.
class _Press extends StatefulWidget {
  const _Press({required this.onTap, required this.onLong, required this.builder});
  final VoidCallback onTap, onLong;
  final Widget Function(bool pressed) builder;
  @override
  State<_Press> createState() => _PressState();
}

class _PressState extends State<_Press> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => _set(true),
    onTapCancel: () => _set(false),
    onTapUp: (_) => _set(false),
    onTap: () {
      HapticFeedback.selectionClick();
      widget.onTap();
    },
    onLongPress: () {
      _set(false);
      widget.onLong();
    },
    child: widget.builder(_down),
  );
}

class _FilterChip extends StatelessWidget {
  const _FilterChip(this.label, {required this.on, required this.onTap});
  final String label;
  final bool on;
  final VoidCallback onTap;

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
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          decoration: BoxDecoration(color: on ? t.accent : t.cell, borderRadius: BorderRadius.circular(999)),
          child: Text(
            label,
            style: Type.body(t, size: 14, w: FontWeight.w600, c: on ? t.onButton : t.label),
          ),
        ),
      ),
    );
  }
}

/// No day shown: why, and the way back to all of them.
class _Nothing extends StatelessWidget {
  const _Nothing({required this.text, required this.onClear});
  final String text;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
      child: Column(
        children: [
          Text(text, textAlign: TextAlign.center, style: Type.sub(t)),
          const SizedBox(height: 6),
          CupertinoButton(
            onPressed: onClear,
            child: Text(
              'پاک کردن فیلترها',
              style: Type.body(t, size: 15, w: FontWeight.w600, c: t.tint),
            ),
          ),
        ],
      ),
    );
  }
}
