/// What a day, a punch, a request or a problem is called, and the color it wears: the desktop's
/// words (`ui/src/status.rs`, `pages/today.rs`), so both apps say the same thing.
library;

import '../core/fa.dart';
import '../data/models.dart';
import '../theme/tokens.dart';

String kindText(DayKind k) => switch (k) {
  DayKind.work => 'حضوری',
  DayKind.telework => 'دورکاری',
  DayKind.weekend => 'تعطیل آخر هفته',
  DayKind.holiday => 'تعطیل رسمی',
  DayKind.unknown => '',
};

/// `۱۹ مهر`.
String dayMonth(JDate d) => '${fa(d.day)} ${monthName(d.month)}';

/// `یکشنبه ۱۹ مهر ۱۴۰۵`.
String longDate(JDate d, String weekday) => '${weekdayName(weekday)} ${dayMonth(d)} ${fa(d.year)}';

/// `دوره مهر ۱۴۰۵`.
String periodTitle(int year, int month) => 'دوره ${monthName(month)} ${fa(year)}';

String approvalText(Approval a) => switch (a) {
  Approval.approved => 'تأییدشده',
  Approval.pending => 'در انتظار تأیید',
  Approval.rejected => 'ردشده',
  Approval.unknown => 'نامشخص',
};

Tone approvalTone(Approval a) => switch (a) {
  Approval.approved => Tone.ok,
  Approval.pending => Tone.wait,
  Approval.rejected => Tone.bad,
  Approval.unknown => Tone.none,
};

/// Which side a day's punches lack, from those without a pair (asked 1405/09/25: «ورود ثبت نشده» or
/// «خروج ثبت نشده», not «ورود یا خروج»): an entry without a pair lacks its exit. Null with none.
String? missingText(List<Punch> unpaired) {
  final noExit = unpaired.any((p) => p.isIn), noEntry = unpaired.any((p) => !p.isIn);
  if (noEntry && noExit) return 'ورود و خروج ثبت نشده';
  if (noExit) return 'خروج ثبت نشده';
  if (noEntry) return 'ورود ثبت نشده';
  return null;
}

String reasonText(String? r, [List<Punch> unpaired = const []]) => switch (r) {
  'no_punches' => 'بدون تردد',
  'unpaired_punch' => missingText(unpaired) ?? 'تردد بی‌جفت',
  'invalid_leave' => 'مرخصی ساعتی با ترددها جور نیست',
  _ => 'ناقص',
};

String issueText(String kind) => switch (kind) {
  'unpaired_punch' => 'تردد ناقص',
  'late_entry' => 'ورود بعد از ساعت ثابت؛ مرخصی بگیر',
  'long_gap' => 'وقفه‌ی بلند بی‌مرخصی؛ مرخصی ساعتی بگیر',
  'no_punches' => 'روز کاری بدون تردد',
  'invalid_leave' => 'مرخصی ساعتی با ترددها جور نیست',
  'work_on_day_off' => 'کار در روز تعطیل، بیرون از تراز',
  'pending_request' => 'درخواست در انتظار تأیید',
  'rejected_request' => 'درخواست ردشده',
  'remote_not_entered' => 'دورکاری در سامانه ثبت نشده',
  'duplicate_leave' => 'مرخصی در سامانه دو بار ثبت شده',
  _ => 'مورد نامشخص',
};

/// What a late entry's day needs, after «این روز مرخصی می‌خواهد.» (1405/09/25): the hourly leave
/// must reach the entry ([hourly]: it fits the cap) or the whole day, and what the balance counts
/// meanwhile.
String lateNeeds(DaySummary d, Policy p, {required bool hourly}) {
  final from = clock(p.floatStart);
  final kind = hourly
      ? 'مرخصی ساعتی باید از $from تا ورودت باشد؛ کوتاه‌ترش کافی نیست.'
      : (d.firstIn != null && !p.hourlyFits(d.firstIn! - p.floatStart)
            ? 'از $from تا ورودت بیشتر از ${span(p.hourlyLeaveMax)} است، سقف مرخصی ساعتی؛ پس کل روز.'
            : '');
  final meanwhile = d.lateAbsent ? 'تا مرخصی نگیری، کل روز کسری حساب می‌شود.' : '';
  return [kind, meanwhile].where((x) => x.isNotEmpty).join(' ');
}

/// A day whose punches without a pair are more than one entry (or more than one exit): one of them
/// was likely recorded with the wrong direction by the system (report 1405/09/25). Null otherwise.
String? wrongSideText(List<Punch> unpaired) {
  final ins = unpaired.where((p) => p.isIn).toList();
  final outs = unpaired.where((p) => !p.isIn).toList();
  if (ins.length > 1) {
    return 'سامانه ${clock(ins.last.at)} را ورود ثبت کرده، نه خروج. اگر خروج بوده، اصلاحش را از سامانه بخواه؛ '
        'خروج تازه از شناور این روز را کامل نمی‌کند.';
  }
  if (outs.length > 1) {
    return 'سامانه ${clock(outs.first.at)} را خروج ثبت کرده، نه ورود. اگر ورود بوده، اصلاحش را از سامانه بخواه؛ '
        'ورود تازه از شناور این روز را کامل نمی‌کند.';
  }
  return null;
}

/// What keeps a period's balance from being final (asked 1405/09/25, "notify user that [it]
/// doesn't calculate incomplete days"): past incomplete days count only what is whole in them, and
/// days entered after the core start count whole until a leave. Null when there are none.
String? unsettledText(Month m, Policy p) {
  String names(List<DaySummary> ds) {
    final n = ds.take(3).map((d) => dayMonth(d.jalali)).join('، ');
    return ds.length > 3 ? '$n و ${fa(ds.length - 3)} روز دیگر' : n;
  }

  final partly = m.days.where((d) => d.state.incomplete && !d.isToday && d.workday && !d.lateAbsent).toList();
  final late = m.days.where((d) => d.lateAbsent).toList();
  final lines = [
    if (partly.length == 1) '${names(partly)} ناقص است و کامل حساب نمی‌شود؛ فقط بخش کاملش در تراز است.',
    if (partly.length > 1) '${names(partly)} ناقص‌اند و کامل حساب نمی‌شوند؛ فقط بخش کاملشان در تراز است.',
    if (late.isNotEmpty)
      'ورود ${names(late)} بعد از ${clock(p.coreStart)} بود؛ تا مرخصی بگیری، ${late.length == 1 ? 'کل روز' : 'کل هر روز'} کسری است.',
  ];
  if (lines.isEmpty) return null;
  return '${lines.join(' ')} پس این تراز هنوز نهایی نیست.';
}

/// A calendar day's color (the desktop's `day_class`).
Tone dayTone(DaySummary d) {
  final s = d.state;
  if (s.off) return d.kind == DayKind.holiday ? Tone.holiday : Tone.hidden;
  if (s.dailyLeave) return Tone.leave;
  if (s.inProgress) return Tone.today;
  if (s.incomplete) return Tone.none;
  if (s.complete) {
    final b = s.breakdown!;
    if (b.result > 0) return b.core ? Tone.coreDeficit : Tone.deficit;
    if (d.kind == DayKind.telework) return d.noted ? Tone.remoteNoted : Tone.remote;
    return d.noted ? Tone.remoteNoted : Tone.ok;
  }
  if (s.future && d.isToday) return Tone.today;
  if (s.future && d.kind == DayKind.telework) return Tone.remote;
  return Tone.hidden;
}

/// What a calendar cell writes under its dot: the hours worked, or a word.
String dayHours(DaySummary d) {
  final s = d.state;
  if (d.kind == DayKind.holiday && s.off) return 'تعطیل';
  if (s.dailyLeave) return 'مرخصی';
  if (s.incomplete) return s.reason == 'no_punches' && d.workday ? 'بی‌تردد' : 'ناقص';
  if (s.complete) return span(s.breakdown!.worked);
  if (s.inProgress && d.firstIn != null) return 'از ${clock(d.firstIn!)}';
  if (s.future && d.isToday) return 'امروز';
  return '';
}

/// A whole-day leave's name after «مرخصی»: the day's kind (daily when an older core sent none),
/// the women's day in the connected system's word (the new one says «بانوان»).
String wholeDayName(LeaveKind? k, {bool es = false}) => switch (k?.type) {
  'sick' => 'استعلاجی',
  'women' => es ? 'بانوان' : 'استعلاجی خانم‌ها',
  'unpaid' => 'بدون حقوق',
  _ => 'روزانه',
};

/// A day's result as the day panel's headline says it.
String dayResult(DaySummary d, {bool es = false}) {
  final s = d.state;
  if (s.complete) return resultText(s.breakdown!.result);
  if (s.dailyLeave) return 'مرخصی ${wholeDayName(d.leave, es: es)}';
  if (s.off) return d.holiday ?? kindText(d.kind);
  if (s.incomplete) return reasonText(s.reason, d.unpaired);
  if (s.inProgress) return 'در جریان';
  if (s.future) return 'هنوز نرسیده';
  return '—';
}

/// The headline and the line under it on Today (the desktop's `headline`).
(String, String) headline(Today t) {
  final e = t.exit;
  switch (e.state) {
    case 'leave_at':
      final since = t.assumedIn != null
          ? 'از ورود ${clock(t.assumedIn!)} (یادداشت خودت)'
          : t.firstIn != null
          ? 'از ورود ${clock(t.firstIn!)}'
          : '';
      final left = (e.inMinutes ?? 0) > 0
          ? 'هنوز ${span(e.inMinutes!)} مانده'
          : 'از ${clock(e.at!)} به بعد بدون کسری هستی';
      return (
        (e.inMinutes ?? 0) > 0 ? 'ساعت ${clock(e.at!)} می‌توانی بروی' : 'از ساعت ${clock(e.at!)} می‌توانی بروی',
        [since, left].where((x) => x.isNotEmpty).join(' · '),
      );
    case 'no_punch_yet':
      return (
        'ورودت هنوز نرسیده',
        'تردد دستگاه معمولاً یک روز بعد به سامانه می‌رسد. ساعت ورودت را پایین بنویس تا ساعت رفتنت را حساب کنیم.',
      );
    case 'evening_leave_booked':
      final l = t.leaves.where((l) => l.kind.hourly && (l.kind.end ?? 0) >= 960).firstOrNull;
      return (
        l == null ? 'مرخصی عصر ثبت شده' : 'ساعت ${clock(l.kind.start!)} می‌توانی بروی',
        'مرخصی عصری از وقتی بروی تا آخر ساعت شناور حساب می‌شود.',
      );
    case 'out_of_reach':
      return (
        'امروز به صفر نمی‌رسی؛ تا ${clock(e.until!)} هم ${span(e.left!)} کسری می‌ماند',
        'بعد از ساعت ${clock(e.until!)} حساب نمی‌شود. کسری را روزهای دیگر جبران کن یا با مرخصی ساعتی پرش کن.',
      );
    case 'done':
      return ('امروز تمام شد · ${resultText(e.breakdown!.result)}', 'کارکرد ${span(e.breakdown!.worked)}');
    case 'day_off':
      return ('امروز تعطیل است', 'خوش بگذره.');
    case 'daily_leave':
      return ('امروز مرخصی هستی', 'این روز بدون کسری حساب می‌شود.');
    case 'incomplete':
      return ('ترددهای امروز ناقص است', reasonText(e.reason, t.unpaired));
    default:
      return ('وضعیت امروز معلوم نیست', '');
  }
}

/// A leave's span as a row says it.
String leaveWhen(Leave l) => l.kind.hourly
    ? '${clock(l.kind.start!)} تا ${clock(l.kind.end!)} · ${span(l.kind.end! - l.kind.start!)}'
    : 'کل روز';

/// The calendar's table (the desktop's sheet, `pages::month::sheet_row`): one day as a row, a
/// column per thing, in the desktop's words, and the text it is found by.
class DayRow {
  DayRow._(
    this.day, {
    required this.status,
    required this.entry,
    required this.entryMiss,
    required this.exit,
    required this.exitMiss,
    required this.worked,
    required this.result,
    required this.note,
    required this.hay,
  });

  factory DayRow.of(DaySummary d, {bool es = false}) {
    final s = d.state;
    // A day that expects punches says which one is missing; a day off or a whole-day leave simply
    // has none to show.
    final expected = s.complete || s.incomplete || s.inProgress;
    final stillIn = d.isToday && s.inProgress;
    // The punches without a pair besides the first entry and the last exit (report 1405/09/25: an
    // afternoon punch the system recorded as an entry was nowhere on screen).
    final ins = [
      for (final p in d.unpaired)
        if (p.isIn && p.at != d.firstIn) p.at,
    ];
    final outs = [
      for (final p in d.unpaired)
        if (!p.isIn && p.at != d.lastOut) p.at,
    ];
    final (List<int> entry, bool entryMiss) = d.firstIn != null
        ? ([d.firstIn!, ...ins], false)
        : (ins, ins.isEmpty && expected);
    final (List<int> exit, bool exitMiss) = d.lastOut != null
        ? ([...outs, d.lastOut!], false)
        : (outs, outs.isEmpty && !stillIn && expected);
    final exitText = d.lastOut == null && stillIn && outs.isEmpty ? 'هنوز نرفته' : _times(exit);
    final String status, note;
    int? worked, result;
    if (s.complete && s.counted != null) {
      // Late with no leave (1405/09/25): its hours, and the whole day in the balance.
      status = 'مرخصی می‌خواهد';
      worked = s.breakdown?.worked;
      result = s.counted!.result;
      note = 'ورود بعد از ساعت ثابت بدون مرخصی · در تراز کل روز';
    } else if (s.complete) {
      final r = s.breakdown!.result;
      status = r > 0 ? 'کسری' : (r < 0 ? 'اضافه‌کار' : 'کامل');
      worked = s.breakdown!.worked;
      result = r;
      note = d.holiday ?? '';
    } else if (s.incomplete && s.counted != null) {
      // A past problem day: what the balance counted for it until it is fixed.
      status = 'ناقص';
      worked = s.counted!.worked;
      result = s.counted!.result;
      note =
          '${reasonText(s.reason, d.unpaired)} · '
          '${s.reason == 'invalid_leave' ? 'در تراز بدون این مرخصی' : 'در تراز فقط جفت‌های کامل'}';
    } else if (s.incomplete) {
      status = 'ناقص';
      note = reasonText(s.reason, d.unpaired);
    } else if (s.dailyLeave) {
      status = 'مرخصی ${wholeDayName(d.leave, es: es)}';
      note = '';
    } else if (s.inProgress) {
      status = 'در جریان';
      note = '';
    } else if (s.off && d.kind == DayKind.holiday) {
      status = 'تعطیل';
      note = d.holiday ?? '';
    } else if (s.off) {
      status = kindText(d.kind);
      note = d.holiday ?? '';
    } else if (s.future && d.kind == DayKind.telework) {
      status = 'دورکاری';
      note = '';
    } else {
      status = 'پیش رو';
      note = '';
    }
    final j = d.jalali;
    String two(int n) => n.toString().padLeft(2, '0');
    String padded(List<int> ts) => ts.map((m) => '${two(m ~/ 60)}:${two(m % 60)}').join(' ');
    // Everything the row says, folded so «۱۲», «12», «۸:۳۰» and «08:30» all find it.
    final hay = fold(
      [
        weekdayName(d.weekday),
        '${j.day}',
        monthName(j.month),
        '${j.year}/${j.month}/${j.day}',
        '${j.year}/${two(j.month)}/${two(j.day)}',
        '${j.month}/${j.day}',
        status,
        _times(entry),
        padded(entry),
        exitText,
        padded(exit),
        worked == null ? '' : span(worked),
        result == null ? '' : balance(result),
        note,
        kindText(d.kind),
      ].join(' '),
    );
    return DayRow._(
      d,
      status: status,
      entry: entry.isEmpty ? '—' : _times(entry),
      entryMiss: entryMiss,
      exit: exitText.isEmpty ? '—' : exitText,
      exitMiss: exitMiss,
      worked: worked == null ? '—' : span(worked),
      result: result == null ? '—' : balance(result),
      note: note,
      hay: hay,
    );
  }

  final DaySummary day;
  final String status, entry, exit, worked, note, hay;

  /// The result signed as the balance shows it (`−۰:۲۴` a deficit, `+۰:۱۲` overtime), or «—».
  final String result;

  /// A punch the day expects and doesn't have (drawn dashed, as missing).
  final bool entryMiss, exitMiss;

  static String _times(List<int> ts) => ts.map(clock).join(' · ');
}

/// Which days the calendar's table shows: one choice at a time, as a spreadsheet's autofilter
/// (the desktop's `Which`).
enum DayFilter {
  all('همه'),
  work('کاری'),
  deficit('کسری'),
  incomplete('ناقص'),
  leave('مرخصی'),
  off('تعطیل'),
  telework('دورکاری');

  const DayFilter(this.label);
  final String label;

  bool keeps(DaySummary d) => switch (this) {
    DayFilter.all => true,
    DayFilter.work => d.workday,
    DayFilter.deficit => d.state.complete && (d.state.figure?.result ?? 0) > 0,
    DayFilter.incomplete => d.state.incomplete,
    DayFilter.leave => d.state.dailyLeave,
    DayFilter.off => d.state.off,
    DayFilter.telework => d.kind == DayKind.telework,
  };
}
