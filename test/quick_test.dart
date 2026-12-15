import 'package:flutter_test/flutter_test.dart';
import 'package:shenavar/data/models.dart';
import 'package:shenavar/ui/quick.dart';

void main() {
  // «ثبت سریع» with nothing to propose says why (report 1405/09/24: "sometimes doesn't work").
  test('nothing to fill says why', () {
    QuickFill q(List<Map<String, Object?>> skipped) =>
        QuickFill.fromJson({'requests': const [], 'days': const [], 'skipped': skipped});

    expect(quickNothing(q(const []), null), 'روز ناقصی نیست.');
    expect(
      quickNothing(
        q([
          {
            'date': '2026-10-10',
            'jalali': {'year': 1405, 'month': 7, 'day': 18},
            'why': 'may_arrive',
          },
        ]),
        null,
      ),
      'شناور ساعتی پیشنهاد نداد. ۱۸ مهر: آخرین روز حضوری؛ تردد دستگاه شاید هنوز در راه باشد',
    );
    // A reason the phone doesn't know yet is left out rather than shown empty.
    expect(
      quickNothing(
        q([
          {
            'date': '2026-10-10',
            'jalali': {'year': 1405, 'month': 7, 'day': 18},
            'why': 'something_new',
          },
        ]),
        null,
      ),
      'روز ناقصی نیست.',
    );
    // The calendar still counts a day no entry or exit would fix (here a rejected request) and today:
    // both said, with where to look (seen on the demo after a quick fill went: «۱ روز مشکل‌دار»).
    Map<String, Object?> day(int d, List<String> issues, {bool today = false}) => {
      'date': '2026-10-${d.toString().padLeft(2, '0')}',
      'jalali': {'year': 1405, 'month': 7, 'day': d},
      'state': {'state': today ? 'in_progress' : 'complete'},
      'issues': issues,
      'is_today': today,
    };
    final month = Month.fromJson({
      'month': {'year': 1405, 'month': 7},
      'days': [
        day(11, ['rejected_request']),
        day(12, ['pending_request']),
        day(19, ['in_progress'], today: true),
      ],
    });
    expect(
      quickNothing(q(const []), month),
      'ثبت سریع فقط ورود و خروج جاافتاده را پر می‌کند. مشکل ۱۱ مهر از این جنس نیست؛ در «مشکلات» ببینش. '
      'امروز را ثبت سریع پر نمی‌کند، چون هنوز تمام نشده.',
    );
  });
}
