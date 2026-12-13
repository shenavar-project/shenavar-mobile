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

String reasonText(String? r) => switch (r) {
  'no_punches' => 'بدون تردد',
  'unpaired_punch' => 'ورود یا خروج ثبت نشده',
  'invalid_leave' => 'مرخصی ساعتی با ترددها جور نیست',
  _ => 'ناقص',
};

String issueText(String kind) => switch (kind) {
  'unpaired_punch' => 'تردد ناقص: ورود یا خروج ثبت نشده',
  'no_punches' => 'روز کاری بدون تردد',
  'invalid_leave' => 'مرخصی ساعتی با ترددها جور نیست',
  'work_on_day_off' => 'کار در روز تعطیل، بیرون از تراز',
  'pending_request' => 'درخواست در انتظار تأیید',
  'rejected_request' => 'درخواست ردشده',
  'remote_not_entered' => 'دورکاری در سامانه ثبت نشده',
  'duplicate_leave' => 'مرخصی در سامانه دو بار ثبت شده',
  _ => 'مورد نامشخص',
};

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
  if (s.incomplete) return reasonText(s.reason);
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
      return ('ترددهای امروز ناقص است', reasonText(e.reason));
    default:
      return ('وضعیت امروز معلوم نیست', '');
  }
}

/// A leave's span as a row says it.
String leaveWhen(Leave l) => l.kind.hourly
    ? '${clock(l.kind.start!)} تا ${clock(l.kind.end!)} · ${span(l.kind.end! - l.kind.start!)}'
    : 'کل روز';
