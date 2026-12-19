/// تنظیمات (artboard 8), the iOS Settings way: a short grouped list that drills into pages.
/// Every control is the core's own setter (the desktop's Settings, `config.toml`), so a change
/// recomputes every figure. Only what works on a phone is here: the tray, title bar, skins and
/// Excel stay on the desktop. Appearance follows the phone's own setting. The phone has its own
/// experiments («آزمایشی», `experiments.dart`), also reached from the profile.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/models.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'experiments.dart';
import 'forms.dart';
import 'rules.dart';
import 'time_sheet.dart';
import 'today.dart' show SyncLine;
import 'words.dart';
import 'update.dart';
import 'widgets.dart';
import '../theme/skins.dart' show skinById;
import 'info.dart';
import 'look.dart';
import 'report.dart';
import 'changes.dart';
import 'licenses.dart';
import 'disclaimer.dart' show DisclaimerPoints, disclaimerTitle;
import 'simulator.dart';
import 'lock.dart';
import '../state/prefs.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final st = s.status ?? const Status();
    final prefs = PrefsScope.of(context);
    Widget val(String v) => Text(v, style: Type.body(t, c: t.label2));
    final remote = [
      for (final w in weekdays)
        if (st.remoteWeekdays.contains(w)) weekdayName(w),
    ];
    return SubPage(
      title: 'تنظیمات',
      children: [
        // A newer version waiting: first, as a phone's own settings show one.
        if (s.updater.found != null) const UpdateRow(),
        Pressable(
          onTap: () => push(context, const AccountPage()),
          semantics: 'حساب',
          scale: .98,
          builder: (context, p) => AccountCard(store: s, pressed: p),
        ),
        Group(
          children: [
            GRow(
              leading: _Label(CupertinoIcons.paintbrush_fill, t.accent, 'ظاهر'),
              trailing: val(
                '${skinById(prefs.skin).name}${prefs.theme == 'auto'
                    ? ''
                    : prefs.theme == 'dark'
                    ? '، تیره'
                    : '، روشن'}',
              ),
              chevron: true,
              onTap: () => push(context, const AppearancePage()),
            ),
            // Any icon, from here too (asked 1405/09/21: "add icon selection in the settings too").
            const IconRow(),
          ],
        ),
        Group(
          children: [
            GRow(
              leading: _Label(CupertinoIcons.house, t.teal, 'محاسبه و دورکاری'),
              trailing: val(remote.isEmpty ? 'بدون دورکاری' : remote.join('، ')),
              chevron: true,
              onTap: () => push(context, const _CalcPage()),
            ),
            GRow(
              leading: _Label(CupertinoIcons.slider_horizontal_3, t.orange, 'قوانین'),
              chevron: true,
              onTap: () => push(context, const RulesPage()),
            ),
          ],
        ),
        Group(
          children: [
            GRow(
              leading: _Label(CupertinoIcons.bell, t.red, 'اعلان‌ها'),
              trailing: val(st.notifications ? 'روشن' : 'خاموش'),
              chevron: true,
              onTap: () => push(context, const _NotifyPage()),
            ),
            GRow(
              leading: _Label(CupertinoIcons.arrow_2_circlepath, t.blue, 'همگام‌سازی و امنیت'),
              chevron: true,
              onTap: () => push(context, const _SyncPage()),
            ),
          ],
        ),
        Section(
          cap: 'گزارش مشکل',
          foot: 'یک فایل zip با لاگ‌ها و ترددها، بدون رمز و نشست. از برگه‌ی اشتراک خودت می‌فرستی‌اش.',
          child: Group(
            children: [
              GRow(
                leading: _Label(CupertinoIcons.ant_fill, t.orange, 'گزارش مشکل'),
                chevron: true,
                onTap: () => openReport(context, screen: 'settings', picture: false),
              ),
              SwitchRow(
                label: 'تکان بده و گزارش بده',
                note: 'با تکان دادن گوشی، از هر صفحه‌ای باز می‌شود.',
                value: prefs.shakeReport,
                onChanged: (v) => prefs.shakeReport = v,
              ),
            ],
          ),
        ),
        Group(
          children: [
            GRow(
              leading: _Label(CupertinoIcons.question, t.purple, 'راهنما'),
              chevron: true,
              onTap: () => push(context, const GuidePage()),
            ),
            // An imagined day under the rules in effect (1405/09/25).
            GRow(
              leading: _Label(CupertinoIcons.slider_horizontal_3, t.accent, 'امتحان کن'),
              chevron: true,
              onTap: () => push(context, const SimulatorPage()),
            ),
            GRow(
              leading: _Label(CupertinoIcons.lab_flask, t.gray, 'آزمایشی'),
              chevron: true,
              onTap: () => push(context, const ExperimentsPage()),
            ),
            GRow(
              leading: _Label(CupertinoIcons.info, t.gray, 'درباره'),
              chevron: true,
              onTap: () => push(context, const _AboutPage()),
            ),
          ],
        ),
      ],
    );
  }
}

/// A settings row's start: an icon on its colored tile, then the name (as iOS Settings).
class _Label extends StatelessWidget {
  const _Label(this.icon, this.color, this.text);
  final IconData icon;
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: Icon(icon, size: 18, color: const Color(0xFFFFFFFF)),
      ),
      const SizedBox(width: 12),
      Flexible(child: Text(text)),
    ],
  );
}

class AccountCard extends StatelessWidget {
  const AccountCard({super.key, required this.store, required this.pressed});
  final Store store;
  final double pressed;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final st = store.status;
    final pf = store.profile;
    return Container(
      constraints: const BoxConstraints(minHeight: 84),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 14),
      decoration: BoxDecoration(color: Color.lerp(t.cell, t.fill2, pressed), borderRadius: BorderRadius.circular(26)),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [t.accent.withValues(alpha: .35), t.fill],
              ),
            ),
            child: Text(
              st?.initials ?? '؟',
              style: Type.body(t, size: 19, w: FontWeight.w700, c: t.label2),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  st?.fullName.isNotEmpty == true ? st!.fullName : (st?.username ?? ''),
                  style: Type.body(t, size: 20, w: FontWeight.w700),
                ),
                if (pf?.personnelNo.isNotEmpty == true)
                  Text(
                    'شماره پرسنلی ${fa(pf!.personnelNo)}${pf.workGroup != null ? ' · ${pf.workGroup}' : ''}',
                    style: Type.note(t),
                  ),
                SyncLine(store: store),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_left, size: 15, color: t.label3),
        ],
      ),
    );
  }
}

/// «حساب»: what the system knows of the user (only rows with a value), where it is, sign out.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final st = s.status ?? const Status();
    final pf = s.profile ?? const Profile();
    Widget row(String label, String? value, {bool ltr = false}) => GRow(
      leading: Text(label),
      trailing: Flexible(
        child: Text(
          value ?? '',
          textDirection: ltr ? TextDirection.ltr : null,
          textAlign: TextAlign.end,
          style: Type.body(t, c: t.label2),
        ),
      ),
    );
    final work = [
      if (pf.jobTitle != null) row('پست سازمانی', pf.jobTitle),
      if (pf.workGroup != null) row('گروه کاری', pf.workGroup),
      if (pf.part != null) row('قسمت', pf.part),
      if (pf.birthDate != null) row('تاریخ تولد', '${dayMonth(pf.birthDate!)} ${fa(pf.birthDate!.year)}'),
    ];
    final contact = [
      if (pf.phone != null) row('شماره تماس', fa(pf.phone!), ltr: true),
      if (pf.email != null) row('پست الکترونیکی', pf.email, ltr: true),
    ];
    return SubPage(
      title: 'حساب',
      children: [
        Group(
          children: [
            row('نام', st.fullName.isEmpty ? '—' : st.fullName),
            row('شماره پرسنلی', fa(pf.personnelNo.isEmpty ? st.username : pf.personnelNo)),
          ],
        ),
        if (work.isNotEmpty)
          Section(
            cap: 'کار',
            child: Group(children: work),
          ),
        if (contact.isNotEmpty)
          Section(
            cap: 'تماس',
            child: Group(children: contact),
          ),
        Section(
          cap: 'سامانه',
          foot: s.api.isDemo
              ? 'نسخه نمایشی: سامانه‌ای آزمایشی روی همین گوشی، بدون شبکه.'
              : 'برای سامانه‌ی دیگر، از حساب خارج شو و دوباره وارد شو.',
          child: Group(
            children: [
              row('نشانی', s.api.isDemo ? 'آزمایشی' : s.api.server, ltr: !s.api.isDemo),
              row('نوع', st.es ? 'سامانه جدید' : 'سامانه قدیم'),
            ],
          ),
        ),
        Group(
          children: [
            GRow(
              leading: Center(
                child: Text('خروج از حساب', style: Type.body(t, c: t.red)),
              ),
              onTap: () async {
                final ok = await confirmAction(
                  context,
                  title: 'از حسابت خارج می‌شوی؟',
                  message: 'یادداشت‌های ساعت روی این گوشی پاک می‌شوند. رمز هم فراموش می‌شود.',
                  action: 'خروج از حساب',
                );
                if (!ok || !context.mounted) return;
                Navigator.of(context).popUntil((r) => r.isFirst);
                await s.signOut();
              },
            ),
          ],
        ),
      ],
    );
  }
}

/// «محاسبه و دورکاری»: the remote days, the period, «ثبت سریع»'s times, the request reason, the
/// time zone. Each saved the moment it changes.
class _CalcPage extends StatefulWidget {
  const _CalcPage();
  @override
  State<_CalcPage> createState() => _CalcPageState();
}

class _CalcPageState extends State<_CalcPage> {
  /// The one-off remote dates with their Jalali names, from the core.
  List<({String date, JDate jalali, String weekday})> _dates = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadDates();
  }

  Future<void> _loadDates() async {
    final s = AppScope.read(context);
    final iso = s.status?.remoteDates ?? const [];
    if (iso.isEmpty) {
      setState(() => _dates = const []);
      return;
    }
    final r = await s.api.call('dates', {'dates': iso}) as List<dynamic>;
    if (!mounted) return;
    setState(
      () => _dates = [
        for (final d in r.cast<Json>())
          (date: d['date'] as String, jalali: JDate.fromJson(d['jalali'] as Json), weekday: d['weekday'] as String),
      ]..sort((a, b) => a.jalali.compareTo(b.jalali)),
    );
  }

  Future<void> _save(String method, Map<String, Object?> args, {String? fail}) async {
    final why = await AppScope.read(context).set(method, args);
    if (!mounted) return;
    setState(() => _error = why == null ? null : (fail ?? 'ثبت نشد: $why'));
    if (why == null) HapticFeedback.lightImpact();
  }

  Future<void> _remote(List<String> weekdays, List<String> dates) async {
    final st = AppScope.read(context).status!;
    await _save('set_remote', {'weekdays': weekdays, 'dates': dates, 'remind': st.notifyRemote});
    await _loadDates();
  }

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final st = s.status ?? const Status();
    final p = st.policy;
    final day = st.periodStartDay;
    final periodKind = day == 1 ? 1 : (day == 21 ? 21 : 0);
    final zone = st.utcOffsetMinutes == null ? 'phone' : (st.utcOffsetMinutes == 210 ? 'tehran' : 'other');
    return SubPage(
      title: 'محاسبه و دورکاری',
      children: [
        if (_error != null)
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            child: Text(_error!, style: Type.body(t, size: 15, c: t.red)),
          ),
        Section(
          cap: 'روزهای دورکاری هر هفته',
          foot: 'ساعت‌های دورکاری را خودت یادداشت می‌کنی و از «امروز» یا جزئیات روز به سامانه می‌فرستی.',
          child: Group(
            children: [
              for (final w in weekdays.take(5))
                GRow(
                  leading: Text(weekdayName(w)),
                  trailing: AnimatedOpacity(
                    duration: const Duration(milliseconds: 180),
                    opacity: st.remoteWeekdays.contains(w) ? 1 : 0,
                    child: Icon(CupertinoIcons.checkmark_alt, color: t.accent, size: 22),
                  ),
                  onTap: () {
                    final next = [...st.remoteWeekdays];
                    next.contains(w) ? next.remove(w) : next.add(w);
                    _remote(next, st.remoteDates);
                  },
                ),
            ],
          ),
        ),
        Section(
          cap: 'روزهای دورکاری تکی',
          foot: _dates.isEmpty ? null : 'برای حذف، روی روز به چپ بکش.',
          child: Group(
            children: [
              for (final d in _dates)
                Dismissible(
                  key: ValueKey(d.date),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    color: t.red,
                    alignment: AlignmentDirectional.centerEnd,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: const Text(
                      'حذف',
                      style: TextStyle(color: Color(0xFFFFFFFF), fontWeight: FontWeight.w600),
                    ),
                  ),
                  onDismissed: (_) {
                    setState(() => _dates = [..._dates]..remove(d));
                    _remote(st.remoteWeekdays, [...st.remoteDates]..remove(d.date));
                  },
                  child: GRow(leading: Text('${weekdayName(d.weekday)} ${dayMonth(d.jalali)} ${fa(d.jalali.year)}')),
                ),
              GRow(
                leading: Text('افزودن روز…', style: Type.body(t, c: t.accent)),
                onTap: () async {
                  final today = s.today?.jalali ?? const JDate(1405, 1, 1);
                  final picked = await pickDate(context, title: 'روز دورکاری', initial: today, done: 'افزودن');
                  if (picked == null) return;
                  await _remote(st.remoteWeekdays, [...st.remoteDates, picked.path]);
                },
              ),
            ],
          ),
        ),
        if (st.canMission)
          Section(
            cap: 'ثبت روز دورکاری در سامانه',
            foot: 'ماموریت: یک درخواست با ساعت شروع و پایان، به جای ورود و خروج جدا.',
            child: Group(
              children: [
                SegRow<bool>(
                  value: st.remoteAsMission,
                  choices: const {false: 'ورود و خروج', true: 'ماموریت'},
                  onChanged: (v) => _save('set_remote_as_mission', {'on': v}),
                ),
              ],
            ),
          ),
        Section(
          cap: 'شروع دوره',
          foot: 'دوره‌ی سامانه از ۲۱ هر ماه تا ۲۰ ماه بعد است؛ تراز و تقویم با همین دوره حساب می‌شوند.',
          child: Group(
            children: [
              SegRow<int>(
                value: periodKind,
                choices: const {1: 'ماه شمسی', 21: 'دوره سامانه', 0: 'روز دیگر'},
                onChanged: (v) =>
                    _save('set_period_start_day', {'day': v == 0 ? (day == 1 || day == 21 ? 16 : day) : v}),
              ),
              if (periodKind == 0)
                StepperRow(
                  label: 'روز شروع',
                  value: day,
                  text: fa(day),
                  min: 2,
                  max: 29,
                  onChanged: (v) => _save('set_period_start_day', {'day': v}),
                ),
            ],
          ),
        ),
        Section(
          cap: 'ثبت سریع',
          foot:
              'ورود بین ${clock(p.countFrom)} و ${clock(p.coreStart)}، خروج بین ${clock(p.coreEnd)} و ${clock(p.countUntil)}؛ تا ساعت ثابت کسری دو برابر نخورد.',
          child: Group(
            children: [
              GRow(
                leading: const Text('ورود پیش‌فرض'),
                trailing: Text(clock(st.quickEntry), style: Type.body(t, c: t.accent)),
                onTap: () async {
                  final v = await pickTime(context, title: 'ورود پیش‌فرض', initial: st.quickEntry, done: 'ذخیره');
                  if (v != null) {
                    await _save('set_quick_times', {
                      'entry': v,
                      'exit': st.quickExit,
                    }, fail: 'ورود باید بین ${clock(p.countFrom)} و ${clock(p.coreStart)} باشد.');
                  }
                },
              ),
              GRow(
                leading: const Text('خروج پیش‌فرض'),
                trailing: Text(clock(st.quickExit), style: Type.body(t, c: t.accent)),
                onTap: () async {
                  final v = await pickTime(context, title: 'خروج پیش‌فرض', initial: st.quickExit, done: 'ذخیره');
                  if (v != null) {
                    await _save('set_quick_times', {
                      'entry': st.quickEntry,
                      'exit': v,
                    }, fail: 'خروج باید بین ${clock(p.coreEnd)} و ${clock(p.countUntil)} باشد.');
                  }
                },
              ),
            ],
          ),
        ),
        Section(
          cap: 'درخواست‌ها',
          foot: 'سامانه بدون علت، درخواست تردد دستی را نمی‌پذیرد.',
          child: Group(
            children: [
              GRow(
                leading: const Text('علت درخواست'),
                trailing: Flexible(
                  child: Text(
                    st.requestReason.isEmpty ? 'ثبت دستی تردد' : st.requestReason,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Type.body(t, c: t.label2),
                  ),
                ),
                chevron: true,
                onTap: () async {
                  final v = await editText(
                    context,
                    title: 'علت درخواست',
                    initial: st.requestReason,
                    placeholder: 'ثبت دستی تردد',
                    note: 'خالی بگذاری، «ثبت دستی تردد» فرستاده می‌شود.',
                  );
                  if (v != null) await _save('set_request_reason', {'text': v});
                },
              ),
            ],
          ),
        ),
        Section(
          cap: 'ساعت',
          foot: 'ایران ساعت تابستانی ندارد؛ اگر ساعت گوشی جابه‌جا است، «تهران» را بزن.',
          child: Group(
            children: [
              SegRow<String>(
                value: zone,
                choices: const {'phone': 'ساعت گوشی', 'tehran': 'تهران', 'other': 'دیگر'},
                onChanged: (v) => _save('set_utc_offset', {
                  'minutes': switch (v) {
                    'phone' => null,
                    'tehran' => 210,
                    _ => st.utcOffsetMinutes ?? 240,
                  },
                }),
              ),
              if (zone == 'other')
                StepperRow(
                  label: 'اختلاف با گرینویچ',
                  value: st.utcOffsetMinutes ?? 210,
                  text: offsetText(st.utcOffsetMinutes ?? 210),
                  min: -720,
                  max: 840,
                  step: 30,
                  onChanged: (v) => _save('set_utc_offset', {'minutes': v}),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// «اعلان‌ها»: what the phone itself tells (the leave time, birthdays, the women's day). The
/// desktop's background ones need a running sync, which the phone doesn't keep.
class _NotifyPage extends StatelessWidget {
  const _NotifyPage();

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final st = s.status ?? const Status();
    Future<void> set(String m, Map<String, Object?> a) async {
      final why = await s.set(m, a, reload: false);
      if (why != null && context.mounted) say(context, 'ثبت نشد: $why');
      s.scheduleReminders();
    }

    final before = st.notifyBeforeMinutes;
    return SubPage(
      title: 'اعلان‌ها',
      children: [
        Section(
          cap: 'ساعت رفتن',
          foot: 'اعلان روی همین گوشی زمان‌بندی می‌شود، از ساعتی که «امروز» حساب کرده.',
          child: Group(
            children: [
              SwitchRow(
                label: 'وقتی می‌توانی بروی',
                value: st.notifications,
                onChanged: (v) async {
                  if (v && !await s.askNotifications()) {
                    if (context.mounted) say(context, 'اجازه‌ی اعلان را از تنظیمات گوشی بده.');
                    return;
                  }
                  await set('set_notifications', {'on': v});
                },
              ),
              if (st.notifications)
                StepperRow(
                  label: 'خبر قبلش',
                  value: before,
                  text: before == 0 ? 'هیچ' : '${fa(before)} دقیقه',
                  min: 0,
                  max: 60,
                  step: 5,
                  onChanged: (v) => set('set_notify_options', {'before_minutes': v, 'sync_failure': false}),
                ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !st.notifications
              ? const SizedBox(width: double.infinity)
              : Section(
                  cap: 'صدای اعلان',
                  foot: 'با انتخاب هر کدام، یک بار پخش می‌شود. بلندی‌اش همان بلندی اعلان‌های گوشی است.',
                  child: Group(
                    children: [
                      _SoundRow(
                        name: 'بی‌صدا',
                        on: soundOf(st) == 'silent',
                        onTap: () => set('set_notify_sound', {'on': false}),
                      ),
                      for (final (id, name, note) in sounds)
                        _SoundRow(
                          name: name,
                          note: note,
                          on: soundOf(st) == id,
                          onTap: () async {
                            s.playSound(id);
                            if (!st.notifySound) await set('set_notify_sound', {'on': true});
                            await set('set_sound', {'id': id});
                          },
                        ),
                    ],
                  ),
                ),
        ),
        Section(
          cap: 'تولد',
          child: Group(
            children: [
              SwitchRow(
                label: 'تولد خودم',
                note: 'روز تولدت، «امروز» جشن می‌گیرد.',
                value: st.notifyOwnBirthday,
                onChanged: (v) => set('set_birthday_options', {'days_before': st.birthdayDaysBefore, 'own': v}),
              ),
              SwitchRow(
                label: 'کارت تولد همکاران',
                note: 'با پیام آماده برای کپی.',
                value: st.birthdayPopup,
                onChanged: (v) => set('set_birthday_popup', {'on': v}),
              ),
              StepperRow(
                label: 'تولدهای پیش رو',
                note: 'در «امروز»، این چند روز زودتر.',
                value: st.birthdayDaysBefore,
                text: st.birthdayDaysBefore == 0 ? 'همان روز' : '${fa(st.birthdayDaysBefore)} روز',
                min: 0,
                max: 30,
                onChanged: (v) => set('set_birthday_options', {'days_before': v, 'own': st.notifyOwnBirthday}),
              ),
            ],
          ),
        ),
        Section(
          cap: 'روز بانوان',
          foot: 'یک روز در هر دوره، بدون کم شدن از سهمیه. روشنش کن تا در فرم مرخصی بیاید.',
          child: Group(
            children: [
              SwitchRow(
                label: 'روز بانوان برای من',
                value: st.womenDay,
                onChanged: (v) =>
                    set('set_women_day', {'on': v, 'notify': st.notifyWomenDay, 'days_before': st.womenDayRemindDays}),
              ),
              if (st.womenDay) ...[
                SwitchRow(
                  label: 'یادآوری پیش از پایان دوره',
                  value: st.notifyWomenDay,
                  onChanged: (v) =>
                      set('set_women_day', {'on': true, 'notify': v, 'days_before': st.womenDayRemindDays}),
                ),
                if (st.notifyWomenDay)
                  StepperRow(
                    label: 'چند روز مانده',
                    value: st.womenDayRemindDays,
                    text: fa(st.womenDayRemindDays),
                    min: 1,
                    max: 10,
                    onChanged: (v) => set('set_women_day', {'on': true, 'notify': true, 'days_before': v}),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// «همگام‌سازی و امنیت»: the other session and the certificate check.
class _SyncPage extends StatelessWidget {
  const _SyncPage();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final st = s.status ?? const Status();
    Future<void> set(String m, bool on) async {
      final why = await s.set(m, {'on': on}, reload: false);
      if (why != null && context.mounted) say(context, 'ثبت نشد: $why');
    }

    return SubPage(
      title: 'همگام‌سازی و امنیت',
      children: [
        Section(
          cap: 'همگام‌سازی',
          foot: 'شناور وقتی باز می‌شود، وقتی به آن برمی‌گردی و وقتی صفحه را پایین می‌کشی، سامانه را می‌خواند. بسته که باشد، چیزی نمی‌خواند.',
          child: Group(
            children: [
              SwitchRow(
                label: 'بستن نشست دیگر',
                note: 'سامانه‌ی جدید یک نشست می‌پذیرد؛ با ورود شناور، مرورگر از سامانه بیرون می‌رود.',
                value: st.closeOtherSession,
                onChanged: (v) => set('set_close_other_session', v),
              ),
            ],
          ),
        ),
        const Section(cap: 'قفل برنامه', child: _LockRow()),
        Section(
          cap: 'امنیت',
          foot: st.acceptInvalidCerts
              ? 'روشن است: هر کسی سر راه شبکه می‌تواند خودش را سامانه جا بزند و رمزت را ببیند.'
              : 'فقط وقتی گواهی سامانه خراب است و مدیر شبکه گفته، روشنش کن.',
          child: Group(
            children: [
              GRow(
                leading: Stacked(
                  'پذیرفتن گواهی بدون بررسی',
                  null,
                  titleStyle: Type.body(t, c: st.acceptInvalidCerts ? t.red : t.label),
                ),
                trailing: Toggle(
                  value: st.acceptInvalidCerts,
                  label: 'پذیرفتن گواهی بدون بررسی',
                  onChanged: (v) async {
                    if (v &&
                        !await confirmAction(
                          context,
                          title: 'گواهی سامانه بررسی نشود؟',
                          message: 'اتصال دیگر امن نیست و رمزت در شبکه دیده می‌شود.',
                          action: 'بدون بررسی وصل شو',
                        )) {
                      return;
                    }
                    await set('set_accept_invalid_certs', v);
                  },
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// «قفل برنامه»: offered only where the phone has a lock; turned on only after it opened once, so
/// a phone can't lock itself out of Shenavar.
class _LockRow extends StatefulWidget {
  const _LockRow();
  @override
  State<_LockRow> createState() => _LockRowState();
}

class _LockRowState extends State<_LockRow> {
  late final Future<bool> _available = AppLock.available();

  @override
  Widget build(BuildContext context) {
    final prefs = PrefsScope.of(context);
    return FutureBuilder<bool>(
      future: _available,
      builder: (context, snap) {
        final ok = snap.data ?? false;
        return Group(
          children: [
            SwitchRow(
              label: 'قفل با قفل گوشی',
              note: !snap.hasData
                  ? null
                  : ok
                  ? 'با باز شدن برنامه، و وقتی بعد از یک دقیقه برمی‌گردی، اثر انگشت، چهره یا رمز گوشی را می‌خواهد.'
                  : 'گوشی قفل صفحه ندارد. اول در تنظیمات گوشی یک قفل بگذار.',
              value: prefs.appLock,
              onChanged: !ok
                  ? null
                  : (v) async {
                      if (v && !await AppLock.unlock()) return;
                      prefs.appLock = v;
                    },
            ),
          ],
        );
      },
    );
  }
}

class _AboutPage extends StatelessWidget {
  const _AboutPage();
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    // The phone's own version; the core it carries is built from the desktop's checkout and says so.
    final core = AppScope.of(context).status?.appVersion ?? '';
    return SubPage(
      title: 'درباره',
      children: [
        Center(
          child: Column(
            children: [
              const ShenavarMark(size: 84),
              const SizedBox(height: 12),
              Text('Shenavar', style: Type.body(t, size: 28, w: FontWeight.w800)),
              Text('نسخه $versionLabel', style: Type.sub(t)),
              if (core.isNotEmpty)
                Text('هسته‌ی محاسبه ${fa(core)}، همان شناور رایانه', style: Type.body(t, size: 13, c: t.label3)),
            ],
          ),
        ),
        const UpdateRow(),
        Group(
          children: [
            GRow(
              leading: _Label(CupertinoIcons.sparkles, t.accent, 'تغییرات'),
              chevron: true,
              onTap: () => push(context, const ChangesPage()),
            ),
            GRow(
              leading: _Label(CupertinoIcons.doc_text, t.gray, 'مجوزها'),
              chevron: true,
              onTap: () => push(context, const LicensesPage()),
            ),
          ],
        ),
        Group(
          children: const [
            GRow(
              leading: Stacked(
                'همان حساب‌های شناور رایانه',
                'هسته‌ی شناور روی خود گوشی است؛ قانون‌ها و عددها یکی‌اند.',
              ),
            ),
            GRow(leading: Stacked('رمزت روی گوشی قفل است', 'با کلید همین گوشی رمزگذاری شده و جایی فرستاده نمی‌شود.')),
            GRow(leading: Stacked('هیچ چیز خودکار نمی‌رود', 'هر درخواست فقط از برگه‌ی ارسال و با دکمه‌ی خودت می‌رود.')),
          ],
        ),
        // The disclaimer accepted at the start (1405/09/25), to read again.
        const Section(cap: disclaimerTitle, child: DisclaimerPoints()),
      ],
    );
  }
}

/// The app's mark: its icon, the desktop's (a clock floating on a wave, `assets/brand/icon.png`
/// from `make icons`), with iOS's continuous corners and a soft shadow in its own blue.
class ShenavarMark extends StatelessWidget {
  const ShenavarMark({super.key, this.size = 84});
  final double size;
  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * .2237);
    return Container(
      width: size,
      height: size,
      decoration: ShapeDecoration(
        shape: RoundedSuperellipseBorder(borderRadius: radius),
        shadows: [
          BoxShadow(
            color: const Color(0xFF2B86E3).withValues(alpha: .32),
            blurRadius: size * .28,
            offset: Offset(0, size * .12),
          ),
        ],
      ),
      child: ClipRSuperellipse(
        borderRadius: radius,
        child: Image.asset(
          'assets/brand/icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          semanticLabel: 'Shenavar',
        ),
      ),
    );
  }
}

/// A notification sound to pick: its name and line, a check on the chosen one.
class _SoundRow extends StatelessWidget {
  const _SoundRow({required this.name, required this.on, required this.onTap, this.note});
  final String name;
  final String? note;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Semantics(
      selected: on,
      child: GRow(
        leading: Stacked(name, note),
        trailing: AnimatedScale(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutBack,
          scale: on ? 1 : 0,
          child: Icon(CupertinoIcons.checkmark_alt, color: t.tint, size: 22),
        ),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
      ),
    );
  }
}
