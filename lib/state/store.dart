/// One store for the app: the core, who is signed in, and what the screens last read. Screens
/// listen through [AppScope]; nothing here calculates a number of its own (the widgets' lines
/// are the core's figures, only formatted).
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../core/fa.dart';
import '../core/fa.dart' as f show balance;
import '../data/api.dart';
import '../data/core.dart' show Core;
import '../data/models.dart';
import '../data/update.dart';
import '../theme/tokens.dart' show Tone;
import '../theme/widget_scenes.dart';
import '../ui/words.dart' show dayTone;
import 'prefs.dart';
import '../version.dart';

/// The profile's dot (asked 1405/09/28): online (green), offline (an empty ring), or «مزاحم نشو» (red).
enum Presence {
  online('به سامانه وصلی'),
  offline('به سامانه وصل نیستی'),
  quiet('مزاحم نشو روشن است');

  const Presence(this.words);

  /// What it says, for a screen reader and the profile sheet.
  final String words;
}

/// The period [by] months after [p] (before, when negative), across years: the desktop's
/// `shift_month`.
(int, int) shiftPeriod((int, int) p, int by) {
  final i = p.$1 * 12 + p.$2 - 1 + by;
  return (i ~/ 12, i % 12 + 1);
}

class Store extends ChangeNotifier {
  Store({ShenavarApi? api, Updater? updater}) : api = api ?? ShenavarApi(), updater = updater ?? Updater() {
    // Today's line follows the version found; the download's ticks stay with the sheet.
    String? shown;
    this.updater.addListener(() {
      final v = this.updater.found?.version;
      if (v != shown) {
        shown = v;
        notifyListeners();
      }
    });
  }

  /// The updater (`android.json` on the latest release): Android's release builds, and a sideloaded
  /// iPhone's, which only hears of a version.
  final Updater updater;

  static const _platform = MethodChannel('shenavar/platform');

  ShenavarApi api;
  bool booting = true;
  bool signedIn = false;
  bool syncing = false;
  String? error;

  Status? status;
  Today? today;
  List<Issue> issues = const [];
  Leaves? leaves;
  Profile? profile;

  /// The women's day still to take this period, while its reminder is due (`women_day_due`).
  Json? womenDayDue;

  /// Remote days noted on the phone that the system doesn't have yet.
  List<Json> remoteMissing = const [];
  final _months = <(int, int), Month>{};

  /// The period the calendar and balance show, `(year, month)`.
  (int, int)? period;

  /// The tab shown, so a problem's tile or Today's balance row can switch it.
  final tab = ValueNotifier<int>(0);

  /// A short line the shell shows at its foot (a note taken from the widget, a setting saved).
  final toast = ValueNotifier<String?>(null);

  /// The opening animation has ended (`app.dart`): a line set before it (an icon's quick action on a
  /// cold start) waits for it, or it would show under the animation.
  final onScreen = ValueNotifier<bool>(false);

  /// The phone was shaken while the app was in front (native, `shake`): «گزارش مشکل».
  final shakes = ValueNotifier<int>(0);

  /// The phone's own Do Not Disturb is on: Android's interruption filter (`device_quiet`, and
  /// `quiet` when it changes). iOS tells an app its Focus only with a capability it doesn't have.
  bool deviceQuiet = false;

  /// The profile's dot: red with «مزاحم نشو» (Shenavar's or the phone's), green while the system
  /// answered the last call that went to it, else an empty ring.
  Presence get presence {
    if (status?.doNotDisturb == true || deviceQuiet) return Presence.quiet;
    if (signedIn && status?.reachable == true) return Presence.online;
    return Presence.offline;
  }

  Timer? _pinger;

  /// Every five minutes while the app is in front, whether the system answers (between syncs,
  /// which say so too). Stopped while the app is away ([away]).
  void _keepPinging() {
    _pinger?.cancel();
    _pinger = Timer.periodic(const Duration(minutes: 5), (_) => ping());
  }

  /// The app left the screen: no pings until it's back.
  void away() {
    _pinger?.cancel();
    _pinger = null;
  }

  /// Asks the system whether it answers (`ping`), for the dot; quiet when it doesn't.
  Future<void> ping() async {
    if (!signedIn || syncing || !Prefs.instance.disclaimerOk) return;
    try {
      status = await api.ping();
      notifyListeners();
    } on ApiError {
      // The dot keeps what it showed.
    }
  }

  /// «مزاحم نشو» on or off: the core keeps it (this phone's only); the reminders follow.
  Future<void> setDoNotDisturb(bool on) async {
    status = await api.set('set_do_not_disturb', {'on': on});
    notifyListeners();
    scheduleReminders();
  }

  Month? monthOf((int, int) p) => _months[p];
  Month? get current => period == null ? null : _months[period!];

  /// The period today is in: the core's (`status.period`, named by the month it ends in, so with
  /// periods from the 21st, 21 Azar is in Dey's), else today's Jalali month (an older core).
  (int, int)? get todayPeriod {
    final p = status?.period;
    if (p != null) return (p.year, p.month);
    return today == null ? null : (today!.jalali.year, today!.jalali.month);
  }

  Future<void> boot() async {
    await Prefs.instance.load();
    // The widgets in the skin: sent now if they have another's, then after each change of the skin
    // or «ابزارک‌ها با سبک».
    Prefs.instance.addListener(_sceneSoon);
    _sceneSoon();
    final saved = await _readSession();
    final persona = saved?['persona'] as String?;
    api = ShenavarApi(persona: persona);
    try {
      var s = await api.open();
      // The demo's data is made fresh on every open: sign the persona in again.
      if (persona != null) s = await api.login(persona, 'demo');
      status = s;
      signedIn = s.loggedIn;
      // Accepted in the core's config but not in prefs (prefs lost): take the core's word.
      if (s.disclaimerAccepted && !Prefs.instance.disclaimerOk) Prefs.instance.disclaimer = disclaimerRevision;
      if (signedIn) {
        await load();
        if (persona == null) refresh();
      }
    } on ApiError catch (e) {
      error = e.message;
    }
    // Signed in from before this version: the intro is for fresh installs only.
    if (signedIn && !Prefs.instance.introSeen) Prefs.instance.introSeen = true;
    booting = false;
    notifyListeners();
    unawaited(updater.check());
    _platform.setMethodCallHandler((call) async {
      if (call.method == 'launch') await _launch(call.arguments as String?);
      if (call.method == 'shake') shakes.value++;
      if (call.method == 'quiet') {
        deviceQuiet = call.arguments == true;
        notifyListeners();
      }
    });
    deviceQuiet = await _platform.invokeMethod<bool>('device_quiet').catchError((_) => false) ?? false;
    _keepPinging();
    _launch(await _platform.invokeMethod<String>('launch').catchError((_) => null));
  }

  /// The real system: its address, then the personnel number and password. `force` ends the
  /// user's session elsewhere (the question `session_taken` asks).
  Future<void> signIn({
    required String baseUrl,
    required String username,
    required String password,
    bool force = false,
  }) async {
    if (api.isDemo) {
      api = ShenavarApi();
      await api.open();
    }
    await api.setBaseUrl(baseUrl.trim());
    status = await api.login(username.trim(), password, force: force);
    await _signedIn(null);
    refresh();
  }

  /// Signs in from the desktop's QR code (the scanner, or a `shenavar://pair` link confirmed).
  Future<void> signInWithCode(String text) async {
    if (api.isDemo) {
      api = ShenavarApi();
      await api.open();
    }
    status = await api.pairJoin(text, await Core.deviceName());
    await _signedIn(null);
    refresh();
  }

  /// A `shenavar://pair` link opened from outside (the camera app read the desktop's code): the
  /// login page asks before using it.
  final pairLink = ValueNotifier<String?>(null);

  /// The demo: the mock in the same process, as one of its personas.
  Future<void> signInDemo(String persona) async {
    api = ShenavarApi(persona: persona);
    await api.open();
    status = await api.login(persona, 'demo');
    await _signedIn(persona);
  }

  Future<void> _signedIn(String? persona) async {
    signedIn = true;
    _months.clear();
    period = null;
    await _writeSession({'persona': persona});
    await load();
  }

  Future<void> signOut() async {
    try {
      await api.logout();
    } on ApiError {
      // Signed out on the phone whatever the system says.
    }
    signedIn = false;
    status = null;
    today = null;
    issues = const [];
    leaves = null;
    profile = null;
    womenDayDue = null;
    remoteMissing = const [];
    _months.clear();
    period = null;
    tab.value = 0;
    await _writeSession(null);
    if (api.isDemo) {
      api = ShenavarApi();
      await api.open();
    }
    _publishWidget();
    scheduleReminders();
    notifyListeners();
  }

  /// Reads everything the tabs draw, side by side.
  Future<void> load() async {
    // Showing today's period: still showing it after a new day begins a new one (the 21st, with
    // pay periods), rather than the one just closed.
    final wasNow = period == null || period == todayPeriod;
    try {
      final r = await Future.wait<Object?>([
        api.status(),
        api.today(),
        api.issues(),
        api.leaves(),
        api.profile(),
        api.womenDayDue(),
        api.remoteNotEntered(),
      ]);
      status = r[0] as Status;
      today = r[1] as Today;
      issues = r[2] as List<Issue>;
      leaves = r[3] as Leaves;
      profile = r[4] as Profile;
      womenDayDue = r[5] as Json?;
      remoteMissing = r[6] as List<Json>;
      if (wasNow) period = todayPeriod;
      if (period != null) await loadMonth(period!);
      if (todayPeriod != null && todayPeriod != period) await loadMonth(todayPeriod!);
      error = null;
    } on ApiError catch (e) {
      error = e.message;
    }
    _publishWidget();
    scheduleReminders();
    notifyListeners();
  }

  /// [load] after something changed the figures. The months shown stay on screen until their new
  /// copies come (clearing them first dropped the calendar to its spinner and played its entrance
  /// again on every pull to refresh); the others are dropped, to be read again when opened.
  Future<void> _reload() async {
    final stale = _months.keys.toSet();
    await load();
    _months.removeWhere((p, _) => stale.contains(p) && p != period && p != todayPeriod);
  }

  Future<Month?> loadMonth((int, int) p) async {
    try {
      final m = await api.month(p.$1, p.$2);
      _months[p] = m;
      notifyListeners();
      return m;
    } on ApiError {
      return null;
    }
  }

  Future<void> showPeriod((int, int) p) async {
    period = p;
    notifyListeners();
    if (!_months.containsKey(p)) await loadMonth(p);
  }

  /// The disclaimer accepted (`lib/ui/disclaimer.dart`): kept in prefs and in the core's config,
  /// then what waited for it (the first sync, the reminders) goes ahead.
  Future<void> acceptDisclaimer() async {
    Prefs.instance.disclaimer = disclaimerRevision;
    try {
      status = await api.set('accept_disclaimer', {'revision': disclaimerRevision});
    } on ApiError {
      // Prefs keep it; the core's copy is only for a phone whose prefs are lost.
    }
    notifyListeners();
    scheduleReminders();
    _publishWidget();
    if (signedIn && !api.isDemo) unawaited(refresh());
  }

  /// Pull to refresh, opening the app, coming back to it: the core reads the system again. Not
  /// before the disclaimer is accepted.
  Future<void> refresh() async {
    if (syncing || !signedIn || !Prefs.instance.disclaimerOk) return;
    syncing = true;
    _lastRefresh = DateTime.now();
    notifyListeners();
    try {
      status = await api.sync();
      await _reload();
    } on ApiError catch (e) {
      error = e.message;
      // The failure may have been the network's: the status says so, for the dot.
      try {
        status = await api.status();
      } on ApiError {
        // Kept as it was.
      }
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  Future<DayDetail> note(JDate date, {int? arrival, int? departure}) async {
    final DayDetail d;
    try {
      d = await api.note(date, arrival: arrival, departure: departure);
    } on ApiError catch (e) {
      throw ApiError(noteRefusal(e.message), code: e.code);
    }
    await _reload();
    return d;
  }

  /// Today's arrival or departure noted now (the tray's checks). Answers why not, or null.
  /// «گزارش مشکل»: the core's zip in the app's folder, and where and how to send it
  /// (`path`, `to`, `subject`, `body`). `screenshotPath`: a PNG the core takes in and removes.
  Future<Map<String, dynamic>> report({required String note, String? screen, String? screenshotPath}) async {
    // On iOS, the app group the widgets read: none means the signing gave none, and they can't
    // show anything (a sideloaded install, report 1405/09/21).
    final group = Platform.isIOS
        ? await _platform.invokeMethod<String>('widget_group').catchError((_) => null) ?? ''
        : null;
    return (await api.call('report', {
      'note': note,
      'screen': screen,
      'screenshot_path': screenshotPath,
      // The phone app has its own version; the core's line in the report is the desktop's.
      'client':
          'Shenavar ${Platform.isIOS ? 'iOS' : 'Android'} $appVersion ($appBuild) · ${Platform.operatingSystemVersion}'
          '${group == null ? '' : ' · app group ${group.isEmpty ? 'none' : group}'}',
    }) as Map).cast<String, dynamic>();
  }

  /// The report's zip in the system's share sheet; false when it couldn't open.
  Future<bool> shareReport(Map<String, dynamic> report) async =>
      await _platform.invokeMethod<bool>('share_report', report).catchError((_) => false) ?? false;

  /// [announce]: the store's own toast; Today shows its own, with «برگرداندن».
  Future<String?> noteNow({required bool arrival, bool announce = true}) async {
    try {
      final r = await api.call('note_now', {'kind': arrival ? 'in' : 'out'}) as Json;
      final refused = r['refused'] as String?;
      if (refused != null) return refused;
      await _reload();
      final at = arrival ? today?.assumedIn : today?.assumedOut;
      if (announce) toast.value = '${arrival ? 'ورود' : 'خروج'} ${at == null ? '' : clock(at)} یادداشت شد';
      return null;
    } on ApiError catch (e) {
      return e.message;
    }
  }

  /// A setting: the core's setter by its name; everything is read again, since the figures may
  /// change (the period, the remote days, the rules).
  Future<String?> set(String method, Map<String, Object?> args, {bool reload = true}) async {
    try {
      status = await api.set(method, args);
      notifyListeners();
      if (reload) await _reload();
      return null;
    } on ApiError catch (e) {
      return e.message;
    }
  }

  void touch() => notifyListeners();

  DateTime? _lastRefresh;

  /// The app came back to the screen: read the system again, at most once a minute.
  void resumed() {
    // At most every 6 hours (the updater keeps its own time).
    unawaited(updater.check());
    _keepPinging();
    // The phone's Do Not Disturb may have changed while away (the broadcast isn't heard then).
    _platform
        .invokeMethod<bool>('device_quiet')
        .then((v) {
          if (v != null && v != deviceQuiet) {
            deviceQuiet = v;
            notifyListeners();
          }
        })
        .catchError((_) {});
    final last = _lastRefresh;
    if (last != null && DateTime.now().difference(last) < const Duration(minutes: 1)) return;
    refresh();
  }

  /// Asks the phone for permission to notify (Android 13+, iOS); true if granted.
  Future<bool> askNotifications() async =>
      await _platform.invokeMethod<bool>('notify_permission').catchError((_) => false) ?? false;

  /// The leave-time notifications, scheduled on the phone from Today's figures: at the leave
  /// time, and the heads-up before it. Replaced after every load; none while switched off or
  /// while «مزاحم نشو» is on. They only tell: nothing is noted or sent from them.
  void scheduleReminders() {
    if (!(Platform.isAndroid || Platform.isIOS)) return;
    final st = status, t = today;
    final items = <Map<String, Object?>>[];
    final sound = st == null ? 'punch' : soundOf(st);
    // Not from the demo: its day runs on the mock's clock, so its leave time isn't today's.
    if (signedIn &&
        !api.isDemo &&
        Prefs.instance.disclaimerOk &&
        st != null &&
        st.notifications &&
        !st.doNotDisturb &&
        t != null &&
        t.exit.state == 'leave_at') {
      final at = DateTime.now().add(Duration(minutes: t.exit.inMinutes ?? 0));
      final leave = clock(t.exit.at!);
      if (t.exit.inMinutes! > 0) {
        items.add({
          'id': 1,
          'at': at.millisecondsSinceEpoch,
          'title': 'می‌توانی بروی',
          'body': 'ساعت $leave، روزت بدون کسری تمام می‌شود.',
          'sound': sound,
        });
      }
      final before = st.notifyBeforeMinutes;
      if (before > 0 && t.exit.inMinutes! > before) {
        items.add({
          'id': 2,
          'at': at.subtract(Duration(minutes: before)).millisecondsSinceEpoch,
          'title': '${fa(before)} دقیقه تا رفتن',
          'body': 'ساعت $leave می‌توانی بروی.',
          'sound': sound,
        });
      }
    }
    _platform.invokeMethod('schedule', items).catchError((_) => null);
    if (items.isNotEmpty) _askToNotifyOnce();
  }

  /// Plays a notification sound once (picking one in «اعلان‌ها»), as the phone's media.
  Future<void> playSound(String id) => _platform.invokeMethod<void>('play_sound', {'id': id}).catchError((_) => null);

  /// The reminders are on by default, but Android 13+ and iOS drop them until the user allows
  /// notifications: asked once, the first time there is a reminder to schedule (the Settings switch
  /// asks again when turned on).
  Future<void> _askToNotifyOnce() async {
    if (_notifyAsked) return;
    _notifyAsked = true;
    final flag = File('${(await appDir()).path}/shenavar-notify-asked');
    if (await flag.exists()) return;
    await flag.writeAsString('1');
    await askNotifications();
  }

  bool _notifyAsked = false;

  /// What a widget's tap asked for: a tab, or noting the departure now.
  Future<void> _launch(String? action) async {
    if (action != null && action.startsWith('pair:')) {
      if (signedIn) {
        toast.value = 'برای ورود با کد، اول از حساب خارج شو.';
      } else {
        pairLink.value = action.substring(5);
      }
      return;
    }
    if (action == null || !signedIn) return;
    switch (action) {
      // Nothing is noted behind the disclaimer (1405/09/25): the app opens on it instead.
      case 'note_in' || 'note_out' when !Prefs.instance.disclaimerOk:
        toast.value = 'اول متن شناور را بخوان و بپذیر.';
      case 'note_in' || 'note_out':
        // A widget's «یادداشت خروج» or the icon's quick actions: the tray's checks, kept on the phone.
        tab.value = 0;
        final why = await noteNow(arrival: action == 'note_in');
        if (why != null) toast.value = why;
      case 'calendar':
        tab.value = 1;
      case 'balance':
        tab.value = 2;
      default:
        tab.value = 0;
    }
  }

  /// The home-screen widgets' lines, written after each load (Android `TodayWidget`, iOS the
  /// app group). Formatted here from the core's figures; the widgets never call the core.
  void _publishWidget() {
    if (!(Platform.isAndroid || Platform.isIOS)) return;
    final t = today;
    final m = todayPeriod == null ? null : _months[todayPeriod!];
    final Map<String, Object?> v;
    // Signed in but nothing read (a load that failed): the widgets keep their last lines rather than
    // saying "sign in" (seen 1405/09/17: "the widgets seem not working").
    if (signedIn && t == null) return;
    // The demo's day runs on the mock's clock (19 Mehr 1405): its figures show, marked «نمایشی»,
    // without the countdown (that clock isn't the phone's).
    final demo = api.isDemo;
    String mark(String s) => demo ? 'نمایشی · $s' : s;
    // Until the disclaimer is accepted the widgets show nothing of the day, as signed out: a tap
    // opens the app, on the disclaimer.
    if (!signedIn || t == null || !Prefs.instance.disclaimerOk) {
      v = {'signed_in': false};
    } else {
      final required = status?.policy.required ?? 540;
      final worked = t.ifOutNow?.worked ?? (t.exit.breakdown?.worked ?? 0);
      final exit = t.exit;
      final leaveAt = exit.state == 'leave_at' && exit.at != null ? clock(exit.at!) : null;
      final now = DateTime.now();
      final balance = m?.totals.balance ?? t.monthBalance;
      final pct = required == 0 ? 0 : (worked * 100 ~/ required).clamp(0, 100);
      final problems = issues.where((i) => i.kind != 'pending_request').map((i) => i.jalali).toSet().length;
      final headline = switch (exit.state) {
        'leave_at' => 'ساعت $leaveAt می‌توانی بروی',
        'no_punch_yet' => 'هنوز ورودی ثبت نشده',
        'done' => 'امروز تمام شد',
        'out_of_reach' => 'امروز به صفر نمی‌رسد',
        'day_off' => 'امروز تعطیل است',
        'daily_leave' => 'امروز مرخصی هستی',
        _ => 'امروز',
      };
      v = {
        'signed_in': true,
        'headline': headline,
        'leave_at': leaveAt ?? '—',
        // The moment the countdown reaches zero, for the system's chronometer.
        if (!demo && exit.state == 'leave_at' && exit.inMinutes != null)
          'leave_epoch': now.add(Duration(minutes: exit.inMinutes!)).millisecondsSinceEpoch
        else
          'leave_epoch': 0,
        'entry': t.firstIn == null ? '—' : clock(t.firstIn!),
        'entry_line': t.firstIn == null ? 'هنوز ورودی ثبت نشده' : 'ورود ${clock(t.firstIn!)}',
        'leave_line': mark(leaveAt == null ? headline : 'ساعت رفتن $leaveAt'),
        'demo': demo,
        'worked': span(worked),
        'required': span(required),
        'of': 'از ${span(required)}',
        'progress': pct,
        'progress_label': '${fa(pct)} درصد از روز',
        // Past the required day the ring turns green, as on Today.
        'overtime': worked > required,
        'balance': f.balance(balance),
        // In a left-to-right isolate, so the sign stays left of the figure in a Persian line (`−۹:۰۰`).
        'balance_line': mark('تراز دوره \u2066${f.balance(balance)}\u2069'),
        'balance_deficit': balance > 0,
        'balance_tone': balance > 0 ? 'deficit' : (balance < 0 ? 'overtime' : 'even'),
        'period': m == null ? '' : monthName(m.month.month),
        'period_label': mark(m == null ? 'تراز دوره' : 'تراز ${monthName(m.month.month)}'),
        'catch_up': m?.catchUp == null || balance <= 0 ? '' : 'روزی ${span(m!.catchUp!.perDay)} بیشتر',
        'problems': problems,
        'problems_text': problems == 0 ? 'مشکلی نیست' : '${fa(problems)} روز مشکل‌دار',
        // «یادداشت خروج» only where the core would take it (the tray's rule, `cannot_note`): a work
        // day the system has no punch for yet, with the arrival already noted.
        'can_note_out':
            (t.kind == DayKind.work || t.kind == DayKind.telework) &&
            t.punches.every((p) => p.status == Approval.rejected) &&
            t.assumedIn != null,
        // This week, Saturday first, as icons (no names): one code a day, and which one is today.
        ...() {
          final w = _week();
          return {
            'week': w?.codes.join(',') ?? '',
            'week_today': w?.today ?? -1,
            'week_label': w == null ? '' : _weekLabel(w.codes),
          };
        }(),
        'updated': now.millisecondsSinceEpoch,
      };
    }
    _platform.invokeMethod('widget', v).catchError((_) => null);
  }

  /// The skin the widgets should wear: the skin, unless it's the default or «ابزارک‌ها با سبک» is off.
  String get _sceneSkin {
    final p = Prefs.instance;
    return p.widgetSkin && hasScene(p.skin) ? p.skin : 'default';
  }

  Timer? _sceneTimer;
  Future<void> _sceneJob = Future.value();

  /// After a short pause, so going through the skins in «ظاهر» paints only the one kept.
  void _sceneSoon() {
    if (!(Platform.isAndroid || Platform.isIOS)) return;
    if (Prefs.instance.widgetScene == '$_sceneSkin|$sceneRevision') return;
    _sceneTimer?.cancel();
    _sceneTimer = Timer(
      const Duration(milliseconds: 700),
      () => _sceneJob = _sceneJob.then((_) => publishWidgetScene()),
    );
  }

  /// The home-screen widgets' scenes (`theme/widget_scenes.dart`): the skin's, square and wide, light
  /// and dark, as PNGs, and the colors to write in over each; or the default's plain look. The
  /// native side keeps them and only shows them. One at a time ([_sceneJob]); skipped when the
  /// widgets already have this skin's.
  Future<void> publishWidgetScene() async {
    final p = Prefs.instance;
    final skin = _sceneSkin;
    final key = '$skin|$sceneRevision';
    if (p.widgetScene == key) return;
    final Map<String, Object> v;
    if (skin == 'default') {
      v = {'skin': 'default'};
    } else {
      v = {
        'skin': skin,
        'small_light': await renderWidgetScene(skin, false, wide: false),
        'small_dark': await renderWidgetScene(skin, true, wide: false),
        'wide_light': await renderWidgetScene(skin, false, wide: true),
        'wide_dark': await renderWidgetScene(skin, true, wide: true),
        'light': widgetLook(skin, false).toMap(),
        'dark': widgetLook(skin, true).toMap(),
      };
    }
    final ok = await _platform.invokeMethod<bool>('widget_scene', v).catchError((_) => false);
    if (ok == true) p.widgetScene = key;
  }

  /// This week's days, Saturday first, from the periods loaded: each day's status as the calendar
  /// colors it (`dayTone`), as a code the widgets draw an icon for. Null when today isn't loaded.
  ({List<String> codes, int today})? _week() {
    final all = <String, DaySummary>{
      for (final m in _months.values)
        for (final d in m.days) d.date: d,
    };
    final t = all.values.where((d) => d.isToday).firstOrNull;
    if (t == null) return null;
    final start = DateTime.parse('${t.date}T00:00:00Z').subtract(Duration(days: weekColumn(t.weekday)));
    String iso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    String code(DaySummary? d) {
      if (d == null) return 'future';
      return switch (dayTone(d)) {
        Tone.ok => 'ok',
        Tone.deficit => 'deficit',
        Tone.coreDeficit => 'core',
        Tone.leave => 'leave',
        Tone.holiday => 'holiday',
        Tone.remote || Tone.remoteNoted => 'remote',
        Tone.none => 'missing',
        Tone.today => 'today',
        // A weekend (or any day off) ahead is faint, a work day ahead a dot.
        _ => d.state.off || !d.workday ? 'off' : 'future',
      };
    }

    return (
      codes: [for (var i = 0; i < 7; i++) code(all[iso(start.add(Duration(days: i)))])],
      today: weekColumn(t.weekday),
    );
  }

  /// What a screen reader says for the week's icons: how many days of each, in a few words.
  static String _weekLabel(List<String> codes) {
    const names = {
      'ok': 'کامل',
      'deficit': 'کسری',
      'core': 'کسری ساعت ثابت',
      'leave': 'مرخصی',
      'holiday': 'تعطیل',
      'remote': 'دورکاری',
      'missing': 'ناقص',
    };
    final parts = [
      for (final e in names.entries)
        if (codes.contains(e.key)) '${fa(codes.where((c) => c == e.key).length)} روز ${e.value}',
    ];
    return parts.isEmpty ? 'این هفته' : 'این هفته: ${parts.join('، ')}';
  }

  // Which sign-in to restore between launches: the demo's persona, or the user's own data
  // (null). The password is kept by the core, in its file encrypted with the device's key.
  // In the app's private folder that updates keep: Android's files/, iOS's Library/Application
  // Support, both beside Dart's temp folder. Elsewhere (widget tests) the temp folder itself.
  Future<File> get _session async => File('${(await appDir()).path}/shenavar-session.json');

  /// The app's private folder that updates keep.
  static Future<Directory> appDir() async {
    final tmp = Directory.systemTemp;
    var dir = tmp;
    if (Platform.isAndroid) dir = Directory('${tmp.parent.path}/files');
    if (Platform.isIOS) dir = Directory('${tmp.parent.path}/Library/Application Support');
    try {
      await dir.create(recursive: true);
    } catch (_) {
      dir = tmp;
    }
    return dir;
  }

  Future<Map<String, dynamic>?> _readSession() async {
    try {
      return jsonDecode(await (await _session).readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> _writeSession(Map<String, dynamic>? s) async {
    try {
      final f = await _session;
      if (s == null) {
        if (await f.exists()) await f.delete();
      } else {
        await f.writeAsString(jsonEncode(s));
      }
    } catch (_) {}
  }
}

class AppScope extends InheritedNotifier<Store> {
  const AppScope({super.key, required Store store, required super.child}) : super(notifier: store);

  static Store of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Without listening (for callbacks).
  static Store read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

/// The core's refusals of a note (`AppCore::note`, in English) in the app's words.
String noteRefusal(String message) => switch (message) {
  'a departure needs an arrival' => 'اول ورودت را یادداشت کن.',
  'the departure must be after the arrival' => 'خروج باید بعد از ورود باشد.',
  "today's departure can't be later than now" => 'خروج امروز نمی‌تواند بعد از الان باشد.',
  _ when message.endsWith('times can be noted only for a day up to today') =>
    'فقط برای امروز و روزهای پیش از آن می‌شود یادداشت کرد.',
  _ when message.startsWith('time ') && message.endsWith(' out of range') => 'این ساعت درست نیست.',
  _ => message,
};
