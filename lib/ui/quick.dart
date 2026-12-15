/// «ثبت سریع»: the core's proposals for a period's missing times (`app_core::build::quick_fill`),
/// opened in the confirm sheet, where every time can be changed or a day left out. Nothing here
/// guesses a punch: the phone only shows what the core proposed.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'send.dart';
import 'today.dart' show showToast;
import 'words.dart';

/// Opens the confirm sheet with the core's proposals for [period], or says why there are none.
Future<void> runQuickFill(BuildContext context, (int, int) period) async {
  final s = AppScope.read(context);
  try {
    final q = await s.api.quickFill(period.$1, period.$2);
    if (!context.mounted) return;
    if (q.requests.isEmpty) {
      showToast(context, quickNothing(q, s.monthOf(period)));
      return;
    }
    final m = s.monthOf(period);
    await confirmSend(
      context,
      strict: true,
      balanceBefore: q.balanceBefore,
      balanceAfter: q.balanceAfter,
      periodName: periodTitle(period.$1, period.$2),
      days: [
        for (final d in q.days)
          SendDay(
            title: () {
              final day = m?.days.where((x) => x.date == d.date).firstOrNull;
              return day == null
                  ? dayMonth(d.jalali)
                  : '${weekdayName(day.weekday)} ${dayMonth(d.jalali)} · ${kindText(day.kind)}';
            }(),
            note: d.whyText,
            tone: d.why == 'remote' ? Tone.remoteNoted : Tone.none,
            requests: q.requests.where((r) => r.date == d.date).toList(),
          ),
      ],
    );
  } on ApiError catch (e) {
    if (context.mounted) showToast(context, e.message);
  } catch (e, stack) {
    // Not the core's refusal: said rather than a button that does nothing, and printed to the phone's
    // log (not the core's, so a report carries the screen and the user's words, not this error).
    FlutterError.reportError(FlutterErrorDetails(exception: e, stack: stack, library: 'quick fill'));
    if (context.mounted) {
      showToast(context, 'ثبت سریع آماده نشد. دوباره امتحان کن؛ اگر باز نشد، «گزارش مشکل» را بفرست.');
    }
  }
}

/// Why «ثبت سریع» proposed nothing (the desktop's toast): each day it left alone and why. Days the
/// calendar still counts as having a problem that no entry or exit would fix (a rejected request, an
/// overlapping leave) are named with where to see them, and today, never filled while its exit may
/// still come, is said: so the button never seems to do nothing beside «۱ روز مشکل‌دار».
String quickNothing(QuickFill q, Month? m) {
  final why = [
    for (final k in q.skipped)
      if (k.whyText.isNotEmpty) '${dayMonth(k.jalali)}: ${k.whyText}',
  ];
  if (why.isNotEmpty) return 'شناور ساعتی پیشنهاد نداد. ${why.join('؛ ')}';
  bool open(DaySummary d) => d.issues.any((i) => i != 'pending_request');
  final days = m?.days ?? const <DaySummary>[];
  final today = days.any((d) => d.isToday && open(d));
  final others = [
    for (final d in days)
      if (!d.isToday && open(d)) dayMonth(d.jalali),
  ];
  const notToday = 'امروز را ثبت سریع پر نمی‌کند، چون هنوز تمام نشده.';
  if (others.isEmpty) return today ? 'روز ناقصی نیست. $notToday' : 'روز ناقصی نیست.';
  final list = others.length == 1
      ? others.first
      : '${others.sublist(0, others.length - 1).join('، ')} و ${others.last}';
  return 'ثبت سریع فقط ورود و خروج جاافتاده را پر می‌کند. مشکل $list از این جنس نیست؛ در «مشکلات» ببینش.'
      '${today ? ' $notToday' : ''}';
}
