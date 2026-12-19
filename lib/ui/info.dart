/// «راهنما»: one guide (asked 1405/09/17: "for info in all pages, make it one"). Every tab's note (the
/// desktop's `info.rs`, 1405/08/26), the status colors once, the day's rules from the core and the
/// gestures, on one page: from the profile's one «راهنما» row and from Settings → «راهنما». The notes
/// follow the rules; change a rule, change its note. It replaced five guide rows on the profile (one per
/// tab) and Settings' separate help page, which repeated the colors.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/prefs.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'forms.dart';
import 'simulator.dart';
import 'widgets.dart';

class _Note {
  const _Note(this.title, this.lead, this.points);
  final String title, lead;
  final List<(String, String)> points;
}

_Note _note(String screen, Policy p) => switch (screen) {
  'today' => _Note('امروز', 'ساعت رفتن و کارکرد امروزت، تا همین حالا.', [
    ('ساعت رفتن', 'زودترین ساعتی که می‌توانی بروی و کسری نداشته باشی. پیش از ${clock(p.coreEnd)} نمی‌شود.'),
    (
      'ساعت ثابت',
      'کسری بین ${clock(p.coreStart)} و ${clock(p.coreEnd)} دو برابر حساب می‌شود؛ دیر آمدن ساعت رفتن را عقب می‌برد.',
    ),
    (
      'ترددت نیامده؟',
      'ترددهای دستگاه با تأخیر به سامانه می‌رسند. تا آن موقع ورود و خروجت را یادداشت کن؛ فقط روی همین گوشی می‌ماند.',
    ),
  ]),
  'calendar' => _Note('تقویم', 'همه‌ی روزهای دوره، یک‌جا. روی یک روز بزن تا جزئیاتش باز شود.', [
    ('جزئیات روز', 'ترددها، مرخصی‌ها و فرمول حساب. هر عددی که می‌بینی از همین‌ها درآمده.'),
    (
      'ثبت سریع',
      'ساعت‌های جاافتاده‌ی دوره را پیشنهاد می‌دهد. هر کدام را می‌بینی و عوض می‌کنی؛ فقط با تأیید خودت می‌رود.',
    ),
    ('نگه داشتن روی روز', 'فهرست کارهای همان روز: جزئیات، ورود و خروج دستی، مرخصی و بقیه‌ی درخواست‌ها.'),
    (
      'جدولی یا خانه‌خانه',
      'با دکمه‌ی کنار تراز، روزها را یکی زیر دیگری ببین، با ورود، خروج، کارکرد و نتیجه. جستجو کن (مثلاً ۱۲ مهر یا ۰۸:۳۰) یا فقط کسری‌ها، ناقص‌ها، مرخصی‌ها و تعطیل‌ها را نگه دار.',
    ),
  ]),
  'problems' => _Note('مشکلات', 'هرچه در این دوره درست نیست و باید درستش کنی.', [
    (
      'چه چیزهایی؟',
      'ورود یا خروج جاافتاده، ورود بعد از ${clock(p.coreStart)}، روز بدون تردد، مرخصی نامعتبر، درخواست ردشده و دورکاری‌ای که هنوز در سامانه نیست.',
    ),
    (
      'حدس نمی‌زنیم',
      'شناور تردد جاافتاده را خودش نمی‌گذارد. هر مشکل دکمه‌ای دارد که درخواستش را آماده می‌کند و فقط با تأیید تو می‌رود.',
    ),
    ('روز بدون تردد', 'مثل سامانه، کل روز (${span(p.required)}) کسری حساب می‌شود، تا ترددش را بفرستی یا مرخصی بگیری.'),
    (
      'مرخصی می‌خواهد',
      'ورود بعد از ${clock(p.coreStart)}${p.gapNeedsLeave ? '، و بیرون رفتن بیش از ${fa(p.gapFree)} دقیقه در ساعت شناور' : ''}.',
    ),
  ]),
  'balance' => _Note('تراز', 'جمع کسری و اضافه‌کار دوره. اضافه‌کار کسری همان دوره را جبران می‌کند.', [
    ('علامت', 'منفی یعنی کسری، مثبت یعنی اضافه‌کار.'),
    (
      'روز ناقص',
      'روزی که ورود یا خروجش جا افتاده، تا درست شود فقط با جفت‌های کاملش در تراز است؛ ترددی که جفت ندارد چیزی اضافه نمی‌کند. در «مشکلات» درستش کن.',
    ),
    ('دوره', 'با فلش‌ها دوره عوض می‌شود. شروع دوره را در تنظیمات ← محاسبه و دورکاری انتخاب کن.'),
  ]),
  _ => const _Note('درخواست‌ها', 'ورود و خروج دستی، مرخصی و ماموریت را از همین‌جا به سامانه بفرست.', [
    ('پیش از ارسال', 'درخواست را همان‌طور که می‌رود می‌بینی و تأیید می‌کنی. بعد، منتظر تأیید مدیرت می‌ماند.'),
    ('مرخصی روزانه', 'نوعش را از «نوع مرخصی» انتخاب کن. استحقاقی از سهمیه کم می‌کند؛ استعلاجی و بدون حقوق نه.'),
    ('صف ارسال', '«افزودن به صف» درخواست را نگه می‌دارد تا چند تا را با هم بفرستی.'),
    ('ویرایش و پس گرفتن', 'روی درخواست در انتظار بزن. هر کدام هم از برگه‌ی ارسال می‌رود.'),
  ]),
};

/// The guide's screens, in the tabs' order: (key, title, icon).
const guideScreens = [
  ('today', 'امروز', CupertinoIcons.clock),
  ('calendar', 'تقویم', CupertinoIcons.calendar),
  ('balance', 'تراز', CupertinoIcons.chart_bar),
  ('problems', 'مشکلات', CupertinoIcons.exclamationmark_triangle),
  ('requests', 'درخواست‌ها', CupertinoIcons.tray),
];

/// The one guide. Opening it marks it read (the profile's dot goes).
class GuidePage extends StatefulWidget {
  const GuidePage({super.key});
  @override
  State<GuidePage> createState() => _GuidePageState();
}

class _GuidePageState extends State<GuidePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => Prefs.instance.readNote('guide'));
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final p = AppScope.of(context).status?.policy ?? const Policy();
    return SubPage(
      title: 'راهنما',
      children: [
        // An imagined day under these rules (1405/09/25).
        Group(
          children: [
            GRow(
              leading: Stacked('امتحان کن', 'یک روز فرضی بساز و ببین چه می‌شود: ورود و خروج، بیرون رفتن، مرخصی'),
              chevron: true,
              onTap: () => push(context, const SimulatorPage()),
            ),
          ],
        ),
        for (final (key, _, icon) in guideScreens) _ScreenNote(note: _note(key, p), icon: icon),
        Section(
          cap: 'رنگ‌ها، در همه‌ی صفحه‌ها یکی',
          child: Group(
            children: const [
              GRow(leading: St(Tone.ok, 'کامل، بدون کسری')),
              GRow(leading: St(Tone.deficit, 'کسری')),
              GRow(leading: St(Tone.coreDeficit, 'کسری ساعت ثابت، دو برابر حساب می‌شود')),
              GRow(leading: St(Tone.leave, 'مرخصی، یا در انتظار تأیید')),
              GRow(leading: St(Tone.remote, 'دورکاری')),
              GRow(leading: St(Tone.remoteNoted, 'دورکاری از یادداشت خودت، هنوز در سامانه نیست')),
              GRow(leading: St(Tone.holiday, 'تعطیل رسمی')),
              GRow(leading: St(Tone.none, 'ناقص یا ثبت نشده')),
              GRow(leading: St(Tone.today, 'امروز')),
            ],
          ),
        ),
        Section(
          cap: 'حساب روز',
          foot: 'هر عددی که شناور نشان می‌دهد، در جزئیات همان روز با همه‌ی جمله‌هایش آمده.',
          child: Group(
            children: [
              GRow(leading: Stacked('لازم', 'هر روز کاری ${spanWords(p.required)}')),
              GRow(
                leading: Stacked(
                  'ورود شناور',
                  '${clock(p.floatStart)} تا ${clock(p.coreStart)}${p.coreDouble ? '؛ دیرتر از ${clock(p.coreStart)} تأخیر دو برابر کم می‌شود' : ''}',
                ),
              ),
              GRow(
                leading: Stacked(
                  'خروج شناور',
                  '${clock(p.coreEnd)} تا ${clock(p.floatEnd)}${p.coreDouble ? '؛ زودتر از ${clock(p.coreEnd)} دو برابر کم می‌شود' : ''}',
                ),
              ),
              GRow(leading: Stacked('بازه‌ی حساب', 'فقط ${clock(p.countFrom)} تا ${clock(p.countUntil)} حساب می‌شود')),
              GRow(leading: Stacked('بیرون رفتن کوتاه', 'تا ${fa(p.gapFree)} دقیقه حضور حساب می‌شود')),
              // Asked 1405/09/25: a longer break needs an hourly leave (a warning; the figure stays).
              if (p.gapNeedsLeave)
                GRow(
                  leading: Stacked(
                    'بیرون رفتن بیشتر',
                    'کامل کم می‌شود، و در ساعت شناور مرخصی ساعتی می‌خواهد؛ تا بگیری، در «مشکلات» می‌آید',
                  ),
                ),
            ],
          ),
        ),
        Section(
          cap: 'حرکت‌ها',
          child: Group(
            children: const [
              GRow(leading: Stacked('پایین کشیدن صفحه', 'خواندن دوباره‌ی سامانه')),
              GRow(leading: Stacked('کشیدن صفحه به چپ یا راست', 'تب کناری؛ به راست، تب بعدی (مثلاً از تقویم به تراز)')),
              GRow(leading: Stacked('کشیدن روی ماه تقویم', 'دوره‌ی بعد یا قبل؛ روی هفته، هفته‌ی بعد یا قبل')),
              GRow(leading: Stacked('کشیدن روی نمودار تراز', 'دوره‌ی بعد یا قبل')),
              GRow(leading: Stacked('کشیدن انگشت روی نوار تب‌ها', 'عدسی با انگشت می‌آید و آیکون زیرش بزرگ می‌شود')),
              GRow(leading: Stacked('زدن روی روز تقویم', 'جزئیات و درخواست‌های آن روز')),
              GRow(leading: Stacked('نگه داشتن روی روز تقویم', 'جزئیات و درخواست‌های همان روز، در یک فهرست')),
              GRow(leading: Stacked('کشیدن درخواست در انتظار به چپ', 'ویرایش یا پس گرفتن')),
              GRow(leading: Stacked('زدن دوباره روی تب', 'برگشتن به بالای همان صفحه')),
              GRow(leading: Stacked('دکمه‌ی پروفایل بالای هر صفحه', 'همین راهنما، ظاهر، تنظیمات و آزمایشی')),
              GRow(
                leading: Stacked(
                  'نقطه‌ی پای دکمه‌ی پروفایل',
                  'سبز یعنی سامانه جواب می‌دهد، خالی یعنی نه (بیرون از شبکه‌ی اداره)، قرمز یعنی «مزاحم نشو» روشن است',
                ),
              ),
              GRow(leading: Stacked('نگه داشتن آیکون برنامه', 'یادداشت ورود یا خروج، تقویم و تراز')),
              GRow(leading: Stacked('تکان دادن گوشی', 'گزارش مشکل، با تصویر همان صفحه')),
            ],
          ),
        ),
        Text(
          'این راهنما از روی قانون‌هایی نوشته شده که الان در تنظیمات ← قوانین روشن است.',
          style: Type.body(t, size: 13, c: t.label3),
        ),
      ],
    );
  }
}

/// One tab's note: its name and line, then its points.
class _ScreenNote extends StatelessWidget {
  const _ScreenNote({required this.note, required this.icon});
  final _Note note;
  final IconData icon;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Row(
            children: [
              Icon(icon, size: 20, color: t.tint),
              const SizedBox(width: 8),
              Text(note.title, style: Type.body(t, size: 20, w: FontWeight.w800)),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
          child: Text(note.lead, style: Type.body(t, size: 15, c: t.label2)),
        ),
        Group(children: [for (final (h, b) in note.points) GRow(dense: true, leading: Stacked(h, b))]),
      ],
    );
  }
}
