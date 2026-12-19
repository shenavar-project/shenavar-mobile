/// What the app keeps about itself on this phone, apart from the core's data: whether the intro was
/// seen, the experiments that are on and which guide notes were read. One small JSON file beside the
/// session file; never anything about the account (that is the core's).
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'store.dart';

/// The disclaimer's text revision (`lib/ui/disclaimer.dart`), in step with the core's
/// `dto::DISCLAIMER_REVISION`: a new one asks again. The screens test accepts it on the real core,
/// which refuses a revision below its own.
const disclaimerRevision = 3;

/// The experiments (Settings → «آزمایشی», asked 1405/09/17: "add experimental features too, just
/// like you did for the desktop app"). All off by default, kept on this phone, applied at once.
enum Exp {
  /// «درخواست‌ها داخل تقویم»: the Requests tab goes; the calendar's toolbar opens the list, and a
  /// day's panel has the forms already. The desktop's `exp::REQUESTS`.
  requestsInCalendar(
    'requests_in_calendar',
    'درخواست‌ها داخل تقویم',
    'تب «درخواست‌ها» برداشته می‌شود. فهرستشان از دکمه‌ی بالای تقویم باز می‌شود و فرم‌ها در پنل هر روز هستند.',
  ),

  /// «مشکلات داخل امروز»: the Problems tab goes; Today lists them under its ring.
  problemsInToday(
    'problems_in_today',
    'مشکلات داخل امروز',
    'تب «مشکلات» برداشته می‌شود و مشکل‌های دوره زیر حلقه‌ی «امروز» می‌آیند.',
  ),

  /// «نوار پایین جمع‌شونده»: the tab bar shrinks to the current tab while scrolling down (iOS 26).
  minimizeTabBar(
    'minimize_tab_bar',
    'نوار پایین جمع‌شونده',
    'وقتی صفحه را پایین می‌کشی، نوار تب‌ها کوچک می‌شود و فقط تب همین صفحه می‌ماند. بالا که بروی برمی‌گردد.',
  ),

  /// «شیشه‌ی سبک»: no blur behind the glass; for older phones.
  liteGlass(
    'lite_glass',
    'شیشه‌ی سبک',
    'شیشه‌ها بدون مات‌شدگی پشت‌شان کشیده می‌شوند. روی گوشی‌های قدیمی‌تر روان‌تر است.',
  ),

  /// «نمایش سرعت فریم»: a small meter of frames per second, to see what is slow.
  frameMeter(
    'frame_meter',
    'نمایش سرعت فریم',
    'گوشه‌ی صفحه نشان می‌دهد چند فریم در ثانیه کشیده می‌شود و چندتا دیر رسیدند.',
  );

  const Exp(this.key, this.title, this.note);
  final String key, title, note;
}

class Prefs extends ChangeNotifier {
  Prefs._();
  static final instance = Prefs._();

  Map<String, Object?> _data = {};
  bool _loaded = false;

  Future<File> get _file async => File('${(await Store.appDir()).path}/shenavar-prefs.json');

  Future<void> load() async {
    if (_loaded || _memory) return;
    try {
      _data = (jsonDecode(await (await _file).readAsString()) as Map<String, dynamic>).cast<String, Object?>();
    } catch (_) {
      _data = {};
    }
    _loaded = true;
    notifyListeners();
  }

  /// Tests: an empty set, loaded, kept in memory only.
  @visibleForTesting
  void testing({bool introSeen = true, bool disclaimer = true}) {
    _data = {'intro_seen': introSeen, if (disclaimer) 'disclaimer': disclaimerRevision};
    _loaded = true;
    _memory = true;
    notifyListeners();
  }

  bool _memory = false;

  Future<void> _save() async {
    if (_memory) return;
    try {
      await (await _file).writeAsString(jsonEncode(_data));
    } catch (_) {}
  }

  bool get loaded => _loaded;

  /// The intro of a fresh install was seen (or skipped).
  bool get introSeen => _data['intro_seen'] == true;
  set introSeen(bool v) {
    _data['intro_seen'] = v;
    notifyListeners();
    _save();
  }

  /// The disclaimer's revision accepted on this phone (`lib/ui/disclaimer.dart`), 0 for none.
  int get disclaimer => (_data['disclaimer'] as num?)?.toInt() ?? 0;
  set disclaimer(int v) => _put('disclaimer', v);

  /// The disclaimer in force is accepted: the app may be used.
  bool get disclaimerOk => disclaimer >= disclaimerRevision;

  /// «تم»: `auto` follows the phone, or `light` / `dark` (the desktop's «خودکار/روشن/تیره»).
  String get theme => switch (_data['theme']) {
    'light' => 'light',
    'dark' => 'dark',
    _ => 'auto',
  };
  set theme(String v) => _put('theme', v);

  /// «سبک»: one of `skins.dart`'s ids, `default` when none was picked.
  String get skin => (_data['skin'] as String?) ?? 'default';
  set skin(String v) => _put('skin', v);

  /// «پس‌زمینه‌ی متحرک»: the moving skins move (on unless turned off).
  bool get motion => _data['motion'] != false;
  set motion(bool v) => _put('motion', v);

  /// The phone app's version last opened (`version.dart`): «تازه‌های این نسخه» shows once after an update.
  String? get seenVersion => _data['seen_version'] as String?;
  set seenVersion(String? v) => _put('seen_version', v);

  /// The newer version already announced (`Updater.found`): it is offered once by itself, then waits
  /// on Today, in Settings and in «درباره».
  String? get updateTold => _data['update_told'] as String?;
  set updateTold(String? v) => _put('update_told', v);

  /// «آیکون برنامه» (`theme/app_icons.dart`'s `iconChoices`): `default`, a skin's id, or `skin` («هم‌رنگ
  /// سبک», the skin's icon, following it). Before 1405/09/21 a switch, `icon_follows_skin`: on is `skin`.
  String get appIcon => (_data['app_icon'] as String?) ?? (_data['icon_follows_skin'] == true ? 'skin' : 'default');
  set appIcon(String v) => _put('app_icon', v);

  /// The calendar's layout: the month's cells (false) or its days as a table, one under another
  /// (asked 1405/09/28: "we have table view for the calendar in the desktop, do the same for
  /// mobile too"). Kept on this phone, as the desktop keeps it in its window.
  bool get calendarTable => _data['calendar_table'] == true;
  set calendarTable(bool v) => _put('calendar_table', v);

  /// The home-screen widgets wear the skin («ابزارک‌ها با سبک»): its scene behind them and its colors
  /// (asked 1405/09/28: "apply themes to widgets too"). On unless turned off.
  bool get widgetSkin => _data['widget_skin'] != false;
  set widgetSkin(bool v) => _put('widget_skin', v);

  /// What the widgets last got of the skin (`Store.publishWidgetScene`): the skin and the scenes'
  /// revision, so the same scenes aren't painted and sent again at every start.
  String? get widgetScene => _data['widget_scene'] as String?;
  set widgetScene(String? v) => _put('widget_scene', v);

  /// «قفل برنامه»: the phone's own lock when the app opens and after a minute away (off).
  bool get appLock => _data['app_lock'] == true;
  set appLock(bool v) => _put('app_lock', v);

  /// «تکان بده و گزارش بده»: a shake opens «گزارش مشکل» (on unless turned off).
  bool get shakeReport => _data['shake_report'] != false;
  set shakeReport(bool v) => _put('shake_report', v);

  void _put(String key, Object? v) {
    _data[key] = v;
    notifyListeners();
    _save();
  }

  bool on(Exp e) => (_data['exp'] as Map?)?[e.key] == true;

  void set(Exp e, bool v) {
    final m = Map<String, Object?>.from((_data['exp'] as Map?) ?? {});
    m[e.key] = v;
    _data['exp'] = m;
    notifyListeners();
    _save();
  }

  /// Screens whose guide note was read («راهنما» in the profile).
  Set<String> get notesRead => ((_data['notes_read'] as List?) ?? const []).cast<String>().toSet();
  void readNote(String key) {
    final s = notesRead;
    if (!s.add(key)) return;
    _data['notes_read'] = s.toList();
    notifyListeners();
    _save();
  }
}

/// The preferences, for widgets that change with them (the tab bar, the glass, Today).
class PrefsScope extends InheritedNotifier<Prefs> {
  PrefsScope({super.key, required super.child}) : super(notifier: Prefs.instance);

  static Prefs of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PrefsScope>()?.notifier ?? Prefs.instance;
}
