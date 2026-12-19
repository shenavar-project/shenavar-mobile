// Renders every screen in light and dark, at the artboards' size (390×844), with the real fonts,
// on the real core (the host build of the desktop repo's crates/mobile-ffi, `make host-core`) running the
// demo's mock in the same process; checks nothing overflows or throws. With SHOTS=1 it also writes
// PNGs to build/shots/ for comparing against docs/design/ by eye.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shenavar/app.dart';
import 'package:shenavar/core/fa.dart' show fa;
import 'package:shenavar/data/core.dart' show ApiError;
import 'package:shenavar/data/models.dart';
import 'package:shenavar/data/update.dart';
import 'package:shenavar/ui/art.dart';
import 'package:shenavar/state/prefs.dart';
import 'package:shenavar/state/store.dart';
import 'package:shenavar/ui/brand.dart';
import 'package:shenavar/ui/day_panel.dart';
import 'package:shenavar/ui/disclaimer.dart';
import 'package:shenavar/ui/forms.dart';
import 'package:shenavar/ui/lock.dart';
import 'package:shenavar/ui/look.dart';
import 'package:shenavar/ui/party.dart' show partyOpensByItself;
import 'package:shenavar/ui/profile.dart' show ProfileButton;
import 'package:shenavar/ui/rules.dart';
import 'package:shenavar/ui/settings.dart';
import 'package:shenavar/ui/simulator.dart';
import 'package:shenavar/ui/send.dart';
import 'package:shenavar/ui/shell.dart';
import 'package:shenavar/theme/glass.dart' show CountBadge;
import 'package:shenavar/ui/widgets.dart' show Header, Toggle;

Future<void> _fonts() async {
  final v = FontLoader('Vazirmatn');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold', 'ExtraBold']) {
    v.addFont(rootBundle.load('assets/fonts/Vazirmatn-$w.ttf'));
  }
  await v.load();
  final icons = _cupertinoIcons();
  if (icons != null && icons.existsSync()) {
    await (FontLoader(
      'packages/cupertino_icons/CupertinoIcons',
    )..addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())))).load();
  }
}

/// The icon font from wherever pub put `cupertino_icons` (a mirror's folder here, pub.dev's on CI).
File? _cupertinoIcons() {
  final config = File('.dart_tool/package_config.json').absolute;
  if (!config.existsSync()) return null;
  final packages = (jsonDecode(config.readAsStringSync()) as Map)['packages'] as List;
  for (final p in packages.cast<Map>()) {
    if (p['name'] != 'cupertino_icons') continue;
    final root = p['rootUri'] as String;
    final dir = config.uri.resolve(root.endsWith('/') ? root : '$root/');
    return File.fromUri(dir.resolve('assets/CupertinoIcons.ttf'));
  }
  return null;
}

final _shots = Platform.environment['SHOTS'] == '1';

/// Lets the asset reads finish (real async), then the animations.
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _shot(WidgetTester tester, String name) async {
  await _settle(tester);
  await tester.pump(const Duration(seconds: 3));
  if (!_shots) return;
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(const ValueKey('shot')));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final f = File('build/shots/$name.png')..createSync(recursive: true);
    f.writeAsBytesSync(bytes!.buffer.asUint8List());
  });
}

Future<Store> _boot(
  WidgetTester tester,
  Brightness b, {
  String persona = 'leaves',
  List<Exp> experiments = const [],
  Updater? updater,
}) async {
  tester.view.physicalSize = const Size(390 * 3, 844 * 3);
  tester.view.devicePixelRatio = 3;
  tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
  tester.platformDispatcher.platformBrightnessTestValue = b;
  Prefs.instance.testing();
  for (final e in experiments) {
    Prefs.instance.set(e, true);
  }
  final store = Store(updater: updater)..booting = false;
  await tester.runAsync(() => store.signInDemo(persona));
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('shot'),
      child: ShenavarApp(store: store),
    ),
  );
  // Frame by frame, so the boot animation turns, opens onto the app and goes.
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
  return store;
}

/// A widget test with real shadows (flutter_test draws them unblurred by default), restored
/// before the binding checks its debug variables.
void _test(String name, Future<void> Function(WidgetTester) body) => testWidgets(name, (tester) async {
  debugDisableShadows = false;
  try {
    await body(tester);
  } finally {
    debugDisableShadows = true;
  }
});

/// The avatar's label says [words] (its Semantics widget: the sheet over it blocks the page's
/// semantics tree, which `bySemanticsLabel` reads).
Finder _avatarSays(String words) => find.byWidgetPredicate(
  (w) => w is Semantics && (w.properties.label ?? '').startsWith('پروفایل') && w.properties.label!.endsWith(words),
  skipOffstage: false,
);

void main() {
  setUpAll(_fonts);
  setUpAll(() => partyOpensByItself = false);

  for (final b in Brightness.values) {
    final mode = b == Brightness.dark ? 'dark' : 'light';

    _test('login · $mode', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
      tester.platformDispatcher.platformBrightnessTestValue = b;
      Prefs.instance.testing();
      final store = Store()..booting = false;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: ShenavarApp(store: store),
        ),
      );
      await _shot(tester, '00-login-$mode');
      expect(find.text('ادامه'), findsOneWidget);
      expect(find.text('ورود با کد QR رایانه'), findsOneWidget);
    });

    _test('intro · $mode', (tester) async {
      tester.view.physicalSize = const Size(390 * 3, 844 * 3);
      tester.view.devicePixelRatio = 3;
      tester.view.padding = const FakeViewPadding(top: 47 * 3, bottom: 34 * 3);
      tester.platformDispatcher.platformBrightnessTestValue = b;
      Prefs.instance.testing(introSeen: false);
      final store = Store()..booting = false;
      await tester.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: ShenavarApp(store: store),
        ),
      );
      await _shot(tester, '00-intro-1-$mode');
      for (var i = 2; i <= 5; i++) {
        await tester.tap(find.text('بعدی'));
        await _settle(tester);
        await _shot(tester, '00-intro-$i-$mode');
      }
      expect(find.text('ورود با کد QR'), findsOneWidget);
      await tester.tap(find.text('ورود با رمز'));
      await _settle(tester);
      expect(Prefs.instance.introSeen, isTrue);
      expect(find.text('ادامه'), findsOneWidget);
    });

    _test('profile · $mode', (tester) async {
      await _boot(tester, b);
      await tester.tap(find.bySemanticsLabel(RegExp('پروفایل')).first);
      await _settle(tester);
      await _shot(tester, '08-profile-$mode');
      // The presence dot (on the avatar, under the sheet): the demo's system answered the sign-in.
      expect(_avatarSays('به سامانه وصلی'), findsOneWidget);
      // «مزاحم نشو»: the core keeps it, the dot turns red, and it comes off again.
      final store = AppScope.of(tester.element(find.byType(ProfileButton)));
      await tester.tap(find.byType(Toggle).first);
      await _settle(tester);
      expect(store.status?.doNotDisturb, isTrue);
      expect(store.presence, Presence.quiet);
      expect(_avatarSays('مزاحم نشو روشن است'), findsOneWidget);
      expect(find.text('یادآوری‌های شناور نمی‌آیند.'), findsOneWidget);
      await _shot(tester, '08-profile-quiet-$mode');
      await tester.tap(find.byType(Toggle).first);
      await _settle(tester);
      expect(store.status?.doNotDisturb, isFalse);
      expect(store.presence, Presence.online);
      // One guide, not one per tab.
      expect(find.text('راهنما'), findsOneWidget);
      expect(find.text('راهنمای صفحه‌ها'), findsNothing);
      await tester.tap(find.text('آزمایشی'));
      await _settle(tester);
      await _shot(tester, '08-experiments-$mode');
      expect(find.text(Exp.liteGlass.title), findsOneWidget);
    });

    _test('queue count · $mode', (tester) async {
      await _boot(tester, b);
      addTearDown(() => SendQueue.items.value = const []);
      expect(find.bySemanticsLabel(RegExp('درخواست در صف')), findsNothing);
      // «افزودن به صف»: a day's entry and exit are two requests waiting.
      SendQueue.add(
        const SendDay(
          title: 'یکشنبه',
          requests: [Request.punch('1405/07/19', 480, true), Request.punch('1405/07/19', 1020, false)],
        ),
        '',
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.bySemanticsLabel(RegExp('درخواست‌ها، 2 درخواست در صف')), findsOneWidget);
      expect(find.text('۲'), findsWidgets);
      await _shot(tester, '07-queue-badge-$mode');
      SendQueue.removeAt(0);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.bySemanticsLabel(RegExp('درخواست در صف')), findsNothing);
    });

    // Red while a problem leaves a figure wrong, yellow for warnings only; with the problems under
    // Today, the count rides on Today's tab (asked 1405/09/25).
    _test('problems badge · $mode', (tester) async {
      final store = await _boot(tester, b, persona: 'missing');
      final open = store.issues.where((i) => i.kind != 'pending_request').toList();
      expect(open, isNotEmpty);
      final critical = open.any((i) => i.critical);
      // A missing punch is one of the critical kinds.
      expect(open.where((i) => i.kind == 'unpaired_punch' || i.kind == 'no_punches').every((i) => i.critical), isTrue);
      final note = critical ? 'مشکل، دست‌کم یکی مهم' : 'هشدار';
      expect(find.bySemanticsLabel(RegExp('مشکلات، ${open.length} $note')), findsOneWidget);
      final badges = tester.widgetList<CountBadge>(find.byType(CountBadge)).where((c) => c.n == open.length);
      expect(badges, isNotEmpty);
      // Dark figures only on the yellow.
      expect(badges.first.textColor == null, critical);
      await _shot(tester, '04-problems-badge-$mode');
    });

    _test('problems badge on Today · $mode', (tester) async {
      final store = await _boot(tester, b, persona: 'missing', experiments: [Exp.problemsInToday]);
      final open = store.issues.where((i) => i.kind != 'pending_request').toList();
      final note = open.any((i) => i.critical) ? 'مشکل، دست‌کم یکی مهم' : 'هشدار';
      expect(find.bySemanticsLabel(RegExp('امروز، ${open.length} $note')), findsOneWidget);
    });

    _test('one guide · $mode', (tester) async {
      await _boot(tester, b);
      expect(Prefs.instance.notesRead, isEmpty);
      await tester.tap(find.bySemanticsLabel(RegExp('پروفایل')).first);
      await _settle(tester);
      await tester.tap(find.text('راهنما'));
      await _settle(tester);
      await _shot(tester, '08-guide-$mode');
      // Every tab's note on the one page, then the colors, the day's rules and the gestures.
      for (final title in ['ساعت رفتن', 'جزئیات روز', 'علامت', 'روز بدون تردد', 'صف ارسال']) {
        await tester.scrollUntilVisible(find.text(title), 300, scrollable: find.byType(Scrollable).last);
        expect(find.text(title), findsOneWidget);
      }
      await tester.scrollUntilVisible(find.text('تکان دادن گوشی'), 400, scrollable: find.byType(Scrollable).last);
      expect(Prefs.instance.notesRead, contains('guide'));
    });

    _test('experiments · $mode', (tester) async {
      final store = await _boot(tester, b, persona: 'missing', experiments: Exp.values);
      await _shot(tester, '11-today-experiments-$mode');
      // Two tabs fewer: the problems are on Today, the requests open from the calendar.
      expect(find.text('مشکلات دوره'), findsOneWidget);
      expect(find.text('درخواست‌ها'), findsNothing);
      store.tab.value = 1;
      await tester.pump();
      await _shot(tester, '11-calendar-experiments-$mode');
      await tester.tap(find.bySemanticsLabel('درخواست‌ها'));
      await _settle(tester);
      await _shot(tester, '11-requests-pushed-$mode');
      // Pushed over the calendar, with «برگشت» in place of the avatar.
      expect(find.bySemanticsLabel('درخواست تازه'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('برگشت'));
      await _settle(tester);
      expect(find.bySemanticsLabel('درخواست تازه'), findsNothing);
      expect(store.tab.value, 1);
    });

    _test('tabs · $mode', (tester) async {
      final store = await _boot(tester, b);
      expect(find.byType(BootSplash), findsNothing);
      await _shot(tester, '01-today-$mode');
      expect(find.text('امروز'), findsWidgets);

      for (final (i, name) in [(1, '02-calendar'), (2, '06-balance'), (3, '04-problems'), (4, '07-requests')]) {
        store.tab.value = i;
        await tester.pump();
        await _shot(tester, '$name-$mode');
      }
    });

    // The calendar's table (asked 1405/09/28: the desktop's sheet on the phone): the switch beside
    // the headline, searched and filtered, a row opening the day's panel; kept in prefs.
    _test('calendar table · $mode', (tester) async {
      final store = await _boot(tester, b);
      store.tab.value = 1;
      await _settle(tester);
      expect(Prefs.instance.calendarTable, isFalse);
      await tester.tap(find.bySemanticsLabel('نمایش جدولی'));
      await _settle(tester);
      expect(Prefs.instance.calendarTable, isTrue);
      final days = store.current!.days.length;
      expect(find.text('${fa(days)} روز'), findsOneWidget);
      await _shot(tester, '02-calendar-table-$mode');
      // Only the days off: the count says how many of the period's.
      await tester.tap(find.text('تعطیل').first);
      await _settle(tester);
      final off = store.current!.days.where((d) => d.state.off).length;
      expect(find.text('${fa(off)} روز از ${fa(days)}'), findsOneWidget);
      // A search no day has: why, and the way back.
      await tester.tap(find.text('همه'));
      await tester.enterText(find.byType(CupertinoSearchTextField), 'zzz');
      await _settle(tester);
      expect(find.text('روزی با «zzz» پیدا نشد.'), findsOneWidget);
      await tester.tap(find.text('پاک کردن فیلترها'));
      await _settle(tester);
      expect(find.text('${fa(days)} روز'), findsOneWidget);
      // Today's date, written as in the system, finds its row alone, which opens the day's panel.
      await tester.enterText(find.byType(CupertinoSearchTextField), '۱۴۰۵/۰۷/۱۹');
      await _settle(tester);
      expect(find.text('${fa(1)} روز از ${fa(days)}'), findsOneWidget);
      await _shot(tester, '02-calendar-table-search-$mode');
      await tester.tap(find.bySemanticsLabel(RegExp('^یکشنبه ۱۹ مهر')));
      await _settle(tester);
      expect(find.byType(DayPanel), findsOneWidget);
      // And back to the month, then to the cells.
      await tester.tap(find.text('ماه'));
      await _settle(tester);
      expect(find.byType(DayPanel), findsNothing);
      await tester.tap(find.bySemanticsLabel('نمایش خانه‌خانه'));
      await _settle(tester);
      expect(Prefs.instance.calendarTable, isFalse);
      expect(find.byType(CupertinoSearchTextField), findsNothing);
    });

    _test('today\'s period is the core\'s, and the calendar goes past it · $mode', (tester) async {
      final store = await _boot(tester, b);
      // Periods from the 16th: on 19 Mehr, today is already in the one ending in Aban (report
      // 1405/09/21: with pay periods from the 21st, the calendar stayed on Azar, a period behind).
      await tester.runAsync(() async {
        await store.api.call('set_period_start_day', {'day': 16});
        await store.load();
      });
      expect(store.todayPeriod, (1405, 8));
      expect(store.period, (1405, 8));
      store.tab.value = 1;
      await _settle(tester);
      // «دوره بعد» goes on past today's period, as the desktop's arrows do.
      for (final want in [(1405, 9), (1405, 10)]) {
        await tester.tap(find.bySemanticsLabel('دوره بعد'));
        await _settle(tester);
        expect(store.period, want);
        expect(store.current, isNotNull);
      }
      // تراز lists the periods after today's too, and steps to them.
      store.tab.value = 2;
      await _settle(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('^انتخاب دوره')));
      await _settle(tester);
      expect(find.text('دوره بهمن ۱۴۰۵'), findsOneWidget);
      expect(find.text('دوره آبان ۱۴۰۵ · اکنون'), findsOneWidget);
      await tester.tap(find.text('دوره آبان ۱۴۰۵ · اکنون'));
      await _settle(tester);
      expect(store.period, (1405, 8));
      await tester.tap(find.bySemanticsLabel('دوره بعد'));
      await _settle(tester);
      expect(store.period, (1405, 9));
    });

    _test('swipes: the month on the calendar, the tabs around it · $mode', (tester) async {
      final store = await _boot(tester, b);
      store.tab.value = 1;
      await _settle(tester);
      final start = store.period!;
      // On the month, a finger moving to the right (RTL: what lies to the left): the next period.
      await tester.fling(find.text('۱۰').first, const Offset(260, 0), 1200);
      await _settle(tester);
      expect(store.period, shiftPeriod(start, 1));
      expect(store.tab.value, 1);
      // To the left: back.
      await tester.fling(find.text('۱۰').first, const Offset(-260, 0), 1200);
      await _settle(tester);
      expect(store.period, start);
      // Off the month, the same swipe: the next tab, تراز, which follows the finger in.
      await tester.fling(find.byType(Header).first, const Offset(260, 0), 1200, warnIfMissed: false);
      await _settle(tester);
      expect(store.tab.value, 2);
      expect(store.period, start);
      // And back; at the first tab a swipe toward nothing stays.
      await tester.fling(find.byType(Header).first, const Offset(-260, 0), 1200, warnIfMissed: false);
      await _settle(tester);
      expect(store.tab.value, 1);
      await tester.fling(find.byType(Header).first, const Offset(-260, 0), 1200, warnIfMissed: false);
      await _settle(tester);
      expect(store.tab.value, 0);
      await tester.fling(find.byType(Header).first, const Offset(-260, 0), 1200, warnIfMissed: false);
      await _settle(tester);
      expect(store.tab.value, 0);
    });

    _test('shake to report · $mode', (tester) async {
      final store = await _boot(tester, b);
      Map<Object?, Object?>? shared;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('shenavar/platform'), (
        call,
      ) async {
        if (call.method == 'share_report') {
          shared = call.arguments as Map<Object?, Object?>;
          return true;
        }
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('shenavar/platform'),
          null,
        ),
      );
      // The shake reaches the app (native → `shake`); the picture is taken, then the sheet opens.
      await tester.runAsync(() async {
        store.shakes.value++;
        await Future<void>.delayed(const Duration(milliseconds: 400));
      });
      await _settle(tester);
      expect(find.text('گزارش مشکل'), findsOneWidget);
      expect(find.text('تصویر این صفحه هم برود'), findsOneWidget);
      await tester.enterText(find.byType(CupertinoTextField), 'حلقه‌ی امروز عوض نشد');
      await _shot(tester, '15-report-$mode');
      await tester.tap(find.text('آماده کردن و فرستادن…'));
      for (var i = 0; i < 30 && shared == null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      final path = shared?['path'] as String?;
      expect(path, isNotNull);
      expect(File(path!).existsSync(), isTrue);
      expect((shared!['subject'] as String).isNotEmpty, isTrue);
      await _settle(tester);
      expect(find.text('آماده کردن و فرستادن…'), findsNothing, reason: 'the sheet closes once shared');

      // Turned off, a shake does nothing.
      Prefs.instance.shakeReport = false;
      await tester.runAsync(() async {
        store.shakes.value++;
        await Future<void>.delayed(const Duration(milliseconds: 300));
      });
      await _settle(tester);
      expect(find.text('آماده کردن و فرستادن…'), findsNothing);
    });

    _test('tab again and back · $mode', (tester) async {
      final store = await _boot(tester, b);
      // Tapping the tab shown takes its page to the top.
      final scroll = find.byType(Scrollable).first;
      await tester.drag(scroll, const Offset(0, -500));
      await _settle(tester);
      final position = tester.state<ScrollableState>(scroll).position;
      expect(position.pixels, greaterThan(100));
      await tester.tap(find.text('امروز').last);
      await _settle(tester);
      expect(position.pixels, 0);
      // Android's back: another tab goes to Today first.
      store.tab.value = 2;
      await _settle(tester);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      expect(store.tab.value, 0);
    });

    // Pull to refresh (asked 1405/09/24: "add a reload and sync option when I move my finger from top
    // to bottom"): the control sat under the top inset's spacer, which kept the pull from reaching it.
    _test('pull down syncs · $mode', (tester) async {
      final store = await _boot(tester, b);
      var synced = false;
      void watch() => synced |= store.syncing;
      store.addListener(watch);
      final scroll = find.byType(Scrollable).first;
      final at = tester.getCenter(scroll);
      final g = await tester.startGesture(at);
      for (var i = 0; i < 20; i++) {
        await g.moveBy(const Offset(0, 20));
        await tester.pump(const Duration(milliseconds: 16));
      }
      // The mark shows while the finger still holds the page down (its ring drawn, its hands turning).
      expect(find.byType(PullMark), findsOneWidget);
      await g.up();
      await tester.pump();
      for (var i = 0; i < 40 && (store.syncing || !synced); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _settle(tester);
      store.removeListener(watch);
      expect(synced, isTrue);
      expect(store.syncing, isFalse);
    });

    // A newer version (asked 1405/09/24: "if there's update available, notify user"): offered once by
    // itself, «ببین» opens its sheet; then it waits at the top of Settings.
    _test('a new version is offered once · $mode', (tester) async {
      final updater = _Offered();
      await _boot(tester, b, updater: updater);
      updater.offer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('ببین'), findsOneWidget);
      expect(find.textContaining('۹.۹.۹'), findsWidgets);
      await tester.tap(find.text('ببین'));
      await _settle(tester);
      expect(find.text('نسخه‌ی تازه'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      await tester.pump(const Duration(seconds: 6));
      // Found again (the next check): not offered again.
      updater.offer();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('ببین'), findsNothing);
    });

    // A sideloaded iPhone hears of it too (asked 1405/09/24), and its sheet leads to the release page,
    // not Android's download and installer.
    _test('an iPhone is told where the new version is · $mode', (tester) async {
      final updater = _Offered(iphone: true);
      await _boot(tester, b, updater: updater);
      updater.offer();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('ببین'), findsOneWidget);
      await tester.tap(find.text('ببین'));
      await _settle(tester);
      expect(find.text('صفحه‌ی دانلود'), findsOneWidget);
      expect(find.textContaining('Sideloadly'), findsOneWidget);
      expect(find.text('دانلود و نصب'), findsNothing);
      expect(find.textContaining('اندروید'), findsNothing);
      await tester.binding.handlePopRoute();
      await _settle(tester);
      await tester.pump(const Duration(seconds: 10));
    });

    _test('a line waits for the opening · $mode', (tester) async {
      final store = await _boot(tester, b);
      // As on a cold start from the icon's «یادداشت ورود»: the refusal comes before the opening ends.
      store.onScreen.value = false;
      store.toast.value = 'ورودت در سامانه هست.';
      await _settle(tester);
      expect(find.text('ورودت در سامانه هست.'), findsNothing);
      store.onScreen.value = true;
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('ورودت در سامانه هست.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
      // The same line again shows again.
      store.toast.value = 'ورودت در سامانه هست.';
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('ورودت در سامانه هست.'), findsOneWidget);
      await tester.pump(const Duration(seconds: 4));
      await _settle(tester);
    });

    _test('day panel · $mode', (tester) async {
      final store = await _boot(tester, b, persona: 'telework');
      store.tab.value = 1;
      await tester.pump(const Duration(seconds: 1));
      // A remote Tuesday. Its file is read first, outside the fake clock.
      await tester.runAsync(() => store.api.day(const JDate(1405, 7, 14)));
      final cell = find.text('۱۴').first;
      await tester.tap(cell);
      await _settle(tester);
      await _shot(tester, '03-day-$mode');
      expect(Shell.chrome.value, isFalse);
    });

    _test('leave day · $mode', (tester) async {
      final store = await _boot(tester, b);
      store.tab.value = 1;
      await tester.pump(const Duration(seconds: 1));
      // An approved whole-day leave: its own line, never «روز کاری بی‌تردد».
      await tester.runAsync(() => store.api.day(const JDate(1405, 7, 12)));
      await tester.tap(find.text('۱۲').first);
      await _settle(tester);
      expect(find.text('مرخصی روزانه · کل روز'), findsOneWidget);
      expect(find.textContaining('بی‌تردد'), findsNothing);
    });

    _test('settings · $mode', (tester) async {
      await _boot(tester, b);
      await tester.tap(find.bySemanticsLabel(RegExp('پروفایل')).first);
      await _settle(tester);
      await tester.tap(find.text('تنظیمات'));
      await _settle(tester);
      await _shot(tester, '08-settings-$mode');
      expect(find.text('تنظیمات'), findsOneWidget);
    });

    _test('appearance · $mode', (tester) async {
      await _boot(tester, b);
      await tester.tap(find.bySemanticsLabel(RegExp('پروفایل')).first);
      await _settle(tester);
      await tester.tap(find.text('تنظیمات'));
      await _settle(tester);
      await tester.tap(find.text('ظاهر'));
      await _settle(tester);
      await _shot(tester, '12-appearance-$mode');
      expect(find.text('سبک'), findsOneWidget);
      // No motion switch until a moving skin is picked.
      expect(find.text('پس‌زمینه‌ی متحرک'), findsNothing);
      final winter = find.bySemanticsLabel(RegExp('^زمستان'));
      await tester.ensureVisible(winter);
      await _settle(tester);
      await tester.tap(winter);
      await _settle(tester);
      expect(Prefs.instance.skin, 'winter');
      await tester.scrollUntilVisible(find.text('پس‌زمینه‌ی متحرک'), 300, scrollable: find.byType(Scrollable).last);
      expect(find.text('پس‌زمینه‌ی متحرک'), findsOneWidget);
      await _shot(tester, '12-appearance-winter-$mode');
    });

    _test('skin icon · $mode', (tester) async {
      final store = await _boot(tester, b);
      final calls = <String, Object?>{};
      var icon = 'default';
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('shenavar/platform'), (
        call,
      ) async {
        calls[call.method] = call.arguments;
        return switch (call.method) {
          'icons_supported' => true,
          'icon' => icon,
          'set_icon' => () {
            icon = (call.arguments as Map)['id'] as String;
            return true;
          }(),
          _ => null,
        };
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('shenavar/platform'),
          null,
        ),
      );
      Prefs.instance.skin = 'winter';
      Prefs.instance.appIcon = 'default';
      // Settings → «آیکون برنامه» (asked 1405/09/21: icon selection in Settings).
      push(tester.element(find.byType(Shell)), const SettingsPage());
      await _settle(tester);
      expect(find.text('آیکون برنامه'), findsOneWidget);
      await tester.tap(find.text('آیکون برنامه'));
      await _settle(tester);
      // Every icon is there: the skin's, the main one, each skin's.
      expect(find.bySemanticsLabel(RegExp('^اصلی، انتخاب‌شده')), findsOneWidget);
      // Christmas, with its hat: set at once.
      final xmas = find.bySemanticsLabel(RegExp('^کریسمس'));
      await tester.scrollUntilVisible(xmas, 300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      await tester.tap(xmas);
      await _settle(tester);
      expect(Prefs.instance.appIcon, 'xmas');
      expect(icon, 'xmas');
      await _shot(tester, '12-app-icon-$mode');
      // «هم‌رنگ سبک»: the skin's icon (winter), at once.
      final follow = find.bySemanticsLabel(RegExp('^هم‌رنگ سبک'));
      await tester.scrollUntilVisible(follow, -300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      await tester.tap(follow);
      await _settle(tester);
      expect(Prefs.instance.appIcon, 'skin');
      expect(icon, 'winter');
      await tester.tap(find.bySemanticsLabel('برگشت').last);
      await _settle(tester);
      await tester.tap(find.bySemanticsLabel('برگشت').last);
      await _settle(tester);
      // Another skin in «ظاهر»: the icon follows when the page closes, not on every tap.
      push(tester.element(find.byType(Shell)), const AppearancePage());
      await _settle(tester);
      final terminal = find.bySemanticsLabel(RegExp('^ترمینال'));
      await tester.scrollUntilVisible(terminal, 300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      await tester.tap(terminal);
      await _settle(tester);
      expect(icon, 'winter');
      await tester.tap(find.bySemanticsLabel('برگشت'));
      await _settle(tester);
      expect(icon, 'terminal');
      store.touch();
    });

    _test('app lock · $mode', (tester) async {
      await _boot(tester, b);
      var opens = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('shenavar/platform'),
        (call) async => switch (call.method) {
          'can_lock' => true,
          'unlock' => opens,
          _ => null,
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('shenavar/platform'),
          null,
        ),
      );
      final ctx = tester.element(find.byType(Shell));
      push(ctx, const SettingsPage());
      await _settle(tester);
      await tester.tap(find.text('همگام‌سازی و امنیت'));
      await _settle(tester);
      await tester.scrollUntilVisible(find.text('قفل با قفل گوشی'), 300, scrollable: find.byType(Scrollable).last);
      await _settle(tester);
      // Turned on only once the phone's lock has opened.
      await tester.tap(_toggle('قفل با قفل گوشی'));
      await _settle(tester);
      expect(Prefs.instance.appLock, isFalse);
      opens = true;
      await tester.tap(_toggle('قفل با قفل گوشی'));
      await _settle(tester);
      expect(Prefs.instance.appLock, isTrue);
      // The cover: it asks by itself; refused, it stays with «باز کردن»; opened, it goes.
      opens = false;
      var opened = false;
      Navigator.of(ctx).push(PageRouteBuilder<void>(pageBuilder: (_, _, _) => LockCover(onOpen: () => opened = true)));
      await _settle(tester);
      await _shot(tester, '13-lock-$mode');
      expect(find.text('شناور قفل است'), findsOneWidget);
      expect(opened, isFalse);
      opens = true;
      await tester.tap(find.text('باز کردن'));
      await _settle(tester);
      expect(opened, isTrue);
      Prefs.instance.appLock = false;
    });

    _test('notification sound · $mode', (tester) async {
      final store = await _boot(tester, b);
      final ctx = tester.element(find.byType(Shell));
      push(ctx, const SettingsPage());
      await _settle(tester);
      await tester.tap(find.text('اعلان‌ها'));
      await _settle(tester);
      expect(find.text('صدای اعلان'), findsOneWidget);
      final coin = find.text('سکه');
      await tester.ensureVisible(coin);
      await _settle(tester);
      await tester.tap(coin);
      for (var i = 0; i < 20 && store.status?.sound != 'coin'; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(store.status?.sound, 'coin');
      await _shot(tester, '14-sound-$mode');
      final silent = find.text('بی‌صدا');
      await tester.ensureVisible(silent);
      await _settle(tester);
      await tester.tap(silent);
      for (var i = 0; i < 20 && store.status?.notifySound != false; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(store.status?.notifySound, isFalse);
    });

    _test('skins · $mode', (tester) async {
      await _boot(tester, b);
      for (final id in ['spring', 'fall', 'xmas', 'sparkle', 'chromehearts', 'gta6', 'win98', 'terminal']) {
        Prefs.instance.skin = id;
        await tester.pump(const Duration(milliseconds: 500));
        await _shot(tester, '13-skin-$id-$mode');
        expect(find.text('امروز'), findsWidgets);
      }
    });

    // The disclaimer before the tabs (1405/09/25): nothing else until it is accepted, then the
    // tabs; the core's config keeps it too.
    _test('disclaimer · $mode', (tester) async {
      final store = await _boot(tester, b);
      Prefs.instance.disclaimer = 0;
      await _settle(tester);
      expect(find.byType(DisclaimerPage), findsOneWidget);
      expect(find.byType(Shell), findsNothing);
      // «می‌پذیرم» counts down from ten seconds (1405/09/25) and waits for the switch. The points come
      // first: the buttons are below them.
      final counting = find.textContaining('می‌پذیرم · ');
      expect(counting, findsOneWidget);
      await tester.ensureVisible(_toggle('خواندم و می‌پذیرم'));
      await tester.pump();
      await tester.tap(_toggle('خواندم و می‌پذیرم'));
      await tester.pump();
      await tester.ensureVisible(counting);
      await tester.pump();
      await tester.tap(counting);
      await tester.pump();
      expect(find.byType(DisclaimerPage), findsOneWidget);
      expect(Prefs.instance.disclaimerOk, isFalse, reason: 'not before the ten seconds');
      // A shot takes 4.6 s of the test's clock: one while it counts, the top once it's done.
      await _shot(tester, '00-disclaimer-wait-$mode');
      expect(counting, findsOneWidget);
      for (var i = 0; i < disclaimerWait; i++) {
        await tester.pump(const Duration(seconds: 1));
      }
      await _settle(tester);
      expect(counting, findsNothing);
      await tester.ensureVisible(find.text(disclaimerTitle));
      await _shot(tester, '00-disclaimer-$mode');
      // Declining and reading again doesn't start the wait over.
      await tester.ensureVisible(find.text('نمی‌پذیرم'));
      await tester.pump();
      await tester.tap(find.text('نمی‌پذیرم'));
      await _settle(tester);
      expect(find.text('بدون پذیرفتن نمی‌شود'), findsOneWidget);
      await tester.tap(find.text('خواندن دوباره'));
      await _settle(tester);
      expect(counting, findsNothing);
      await tester.ensureVisible(find.text('می‌پذیرم'));
      await tester.pump();
      await tester.tap(find.text('می‌پذیرم'));
      for (var i = 0; i < 20 && !Prefs.instance.disclaimerOk; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (var i = 0; i < 20 && store.status?.disclaimerAccepted != true; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _settle(tester);
      expect(Prefs.instance.disclaimerOk, isTrue);
      expect(store.status?.disclaimerAccepted, isTrue, reason: 'the core takes disclaimerRevision');
      expect(find.byType(Shell), findsOneWidget);
    });

    // «امتحان کن» on the real core: a day with an hour out at noon raises the break warning.
    _test('simulator · $mode', (tester) async {
      await _boot(tester, b);
      final ctx = tester.element(find.byType(Shell));
      push(ctx, const SimulatorPage());
      for (var i = 0; i < 10 && find.text('در «مشکلات»').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _settle(tester);
      await _shot(tester, '14-simulator-$mode');
      expect(find.text('روز کاری'), findsOneWidget);
      // The presets scroll sideways: bring this one into view first.
      await tester.ensureVisible(find.text('یک ساعت بیرون'));
      await tester.pump();
      await tester.tap(find.text('یک ساعت بیرون'));
      for (var i = 0; i < 10 && find.textContaining('مرخصی ساعتی می‌خواهد').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await _settle(tester);
      expect(find.textContaining('مرخصی ساعتی می‌خواهد'), findsOneWidget);
      await _shot(tester, '14-simulator-break-$mode');
      await tester.ensureVisible(find.text('مرخصی روزانه'));
      await tester.pump();
      await tester.tap(find.text('مرخصی روزانه'));
      for (var i = 0; i < 10 && find.text('این روز مرخصی است: نه کسری، نه اضافه‌کار').evaluate().isEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('این روز مرخصی است: نه کسری، نه اضافه‌کار'), findsOneWidget);
    });

    _test('rules · $mode', (tester) async {
      await _boot(tester, b);
      final ctx = tester.element(find.byType(Shell));
      push(ctx, const RulesPage());
      await _settle(tester);
      await _shot(tester, '09-rules-$mode');
      expect(find.text('کار لازم هر روز'), findsOneWidget);
    });

    _test('settings pages · $mode', (tester) async {
      await _boot(tester, b, persona: 'telework');
      await tester.tap(find.bySemanticsLabel(RegExp('پروفایل')).first);
      await _settle(tester);
      await tester.tap(find.text('تنظیمات'));
      await _settle(tester);
      await tester.tap(find.text('محاسبه و دورکاری'));
      await _settle(tester);
      await _shot(tester, '10-calc-$mode');
      expect(find.text('روزهای دورکاری هر هفته'), findsOneWidget);
      // A setting goes to the core and comes back recomputed: the period starts on the 21st.
      await tester.tap(find.text('دوره سامانه'));
      await _settle(tester);
      final store = AppScope.read(tester.element(find.byType(Shell, skipOffstage: false)));
      for (var i = 0; i < 20 && store.status?.periodStartDay != 21; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(store.status?.periodStartDay, 21);
    });

    _test('quick fill · $mode', (tester) async {
      final store = await _boot(tester, b, persona: 'missing');
      store.tab.value = 3;
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text('ثبت سریع'));
      await _settle(tester);
      await _shot(tester, '05-send-$mode');
      expect(find.textContaining('درخواست'), findsWidgets);
    });

    _test('request form · $mode', (tester) async {
      final store = await _boot(tester, b);
      store.tab.value = 4;
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.bySemanticsLabel('درخواست تازه'));
      await tester.pump();
      await _shot(tester, '07-form-$mode');
      expect(find.text('بازبینی و ارسال…'), findsOneWidget);
    });
  }

  // The core refuses a bad note in English; the phone says it in its own words (`noteRefusal`). Against
  // the real core, so a change in its wording shows up here.
  testWidgets('note refusals are Persian', (tester) async {
    final store = Store()..booting = false;
    await tester.runAsync(() => store.signInDemo('leaves'));
    const day = JDate(1405, 7, 15);
    Future<String?> refusal(int? arrival, int? departure) async {
      String? message;
      await tester.runAsync(() async {
        try {
          await store.note(day, arrival: arrival, departure: departure);
        } on ApiError catch (e) {
          message = e.message;
        }
      });
      return message;
    }

    expect(await refusal(null, 600), 'اول ورودت را یادداشت کن.');
    expect(await refusal(600, 540), 'خروج باید بعد از ورود باشد.');
    expect(await refusal(600, 1500), 'این ساعت درست نیست.');
    expect(await refusal(480, 1020), isNull);
    await tester.runAsync(() => store.note(day));
  });
}

/// A switch by its label (a row merges its semantics, so the switch has none of its own).
Finder _toggle(String label) => find.byWidgetPredicate((w) => w is Toggle && w.label == label);

/// An updater that never asks the network and finds 9.9.9 when told.
class _Offered extends Updater {
  _Offered({bool iphone = false}) : super(release: true, android: !iphone, ios: iphone, sideloaded: iphone);

  @override
  Future<void> check({bool force = false}) async {}

  void offer() {
    found = const AppUpdate(
      version: '9.9.9',
      notes: '### تازه‌ها\n- یک',
      url: 'https://example.invalid/a.apk',
      sha256: '',
      size: 0,
    );
    notifyListeners();
  }
}
