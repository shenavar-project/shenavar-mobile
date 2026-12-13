/// «ثبت سریع»: the core's proposals for a period's missing times (`app_core::build::quick_fill`),
/// opened in the confirm sheet, where every time can be changed or a day left out. Nothing here
/// guesses a punch: the phone only shows what the core proposed.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'send.dart';
import 'today.dart' show showToast;
import 'words.dart';

Future<void> runQuickFill(BuildContext context, (int, int) period) async {
  final s = AppScope.read(context);
  try {
    final q = await s.api.quickFill(period.$1, period.$2);
    if (!context.mounted) return;
    if (q.days.isEmpty) {
      showToast(context, 'در این دوره روزی برای ثبت سریع نیست.');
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
  }
}
