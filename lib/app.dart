/// The app: Persian, right to left, light and dark, with the iOS look on every phone.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' hide GlobalCupertinoLocalizations;

import 'state/prefs.dart';
import 'state/store.dart';
import 'theme/skins.dart';
import 'theme/tokens.dart';
import 'ui/brand.dart';
import 'ui/disclaimer.dart';
import 'ui/intro.dart';
import 'theme/app_icons.dart';
import 'ui/lock.dart';
import 'ui/login.dart';
import 'ui/report.dart';
import 'ui/shell.dart';

class ShenavarApp extends StatefulWidget {
  const ShenavarApp({super.key, required this.store});
  final Store store;

  @override
  State<ShenavarApp> createState() => _ShenavarAppState();
}

class _ShenavarAppState extends State<ShenavarApp> {
  /// Coming back to the app reads the system again (the phone doesn't sync in the background).
  late final AppLifecycleListener _life;

  /// The boot animation is on top until it has opened onto the app.
  bool _splash = true;

  /// «قفل برنامه»: covered until the phone's lock opens it; `_away` is when the app left the screen.
  bool _locked = false;
  bool _lockRead = false;
  DateTime? _away;
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onResume: () {
        // «قفل برنامه»: back after a minute away, the phone's lock again.
        final away = _away;
        if (Prefs.instance.appLock && away != null && DateTime.now().difference(away) >= AppLock.grace) {
          setState(() => _locked = true);
        }
        _away = null;
        widget.store.resumed();
      },
      onHide: () {
        _away ??= DateTime.now();
        widget.store.away();
      },
    );
    widget.store.shakes.addListener(_shaken);
  }

  @override
  void dispose() {
    widget.store.shakes.removeListener(_shaken);
    _life.dispose();
    super.dispose();
  }

  /// A shake opens «گزارش مشکل» over whatever is on screen (the login page too), unless turned off,
  /// during the opening or the intro, or while a report is already open.
  void _shaken() {
    final store = widget.store;
    if (!Prefs.instance.shakeReport || _splash || _locked || store.booting || !Prefs.instance.introSeen) return;
    final context = _navigator.currentState?.overlay?.context;
    if (context == null) return;
    const names = ['today', 'calendar', 'balance', 'problems', 'requests'];
    final screen = store.signedIn ? names[store.tab.value.clamp(0, names.length - 1)] : 'login';
    openReport(context, screen: screen, shaken: true);
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    return AppScope(
      store: store,
      child: PrefsScope(
        child: Builder(
          builder: (context) {
            // Light or dark as the phone is set, unless «ظاهر» picked one (asked 1405/09/17, like
            // the desktop's «تم»); the skin and its motion for every widget's tokens.
            final prefs = PrefsScope.of(context);
            // The lock applies from the first frame the preferences are known (they load async).
            if (!_lockRead && prefs.loaded) {
              _lockRead = true;
              _locked = prefs.appLock;
            }
            return LookScope(
              skin: prefs.skin,
              motion: prefs.motion,
              child: CupertinoApp(
                title: 'Shenavar',
                navigatorKey: _navigator,
                debugShowCheckedModeBanner: false,
                locale: const Locale('fa', 'IR'),
                supportedLocales: const [Locale('fa', 'IR')],
                localizationsDelegates: const [
                  GlobalCupertinoLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  DefaultCupertinoLocalizations.delegate,
                ],
                theme: CupertinoThemeData(
                  brightness: switch (prefs.theme) {
                    'light' => Brightness.light,
                    'dark' => Brightness.dark,
                    _ => null,
                  },
                  // The skin's accent for the Cupertino controls (switches, selection, the cursor).
                  primaryColor: CupertinoDynamicColor.withBrightness(
                    color: skinTokens(prefs.skin, false).tint,
                    darkColor: skinTokens(prefs.skin, true).tint,
                  ),
                  textTheme: const CupertinoTextThemeData(
                    textStyle: TextStyle(fontFamily: Type.family, fontSize: 17, height: 1.45),
                    navLargeTitleTextStyle: TextStyle(
                      fontFamily: Type.family,
                      fontSize: 34,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                builder: (context, child) {
                  final t = Tokens.of(context);
                  SystemChrome.setSystemUIOverlayStyle(
                    (t.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
                      statusBarColor: const Color(0x00000000),
                      systemNavigationBarColor: const Color(0x00000000),
                      systemNavigationBarContrastEnforced: false,
                    ),
                  );
                  // Black behind the page, as iOS shows when a sheet pushes the page back.
                  return ColoredBox(
                    color: const Color(0xFF000000),
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: DefaultTextStyle(
                        style: Type.body(t),
                        child: Stack(
                          children: [
                            RepaintBoundary(key: reportShotKey, child: child!),
                            if (_locked && !_splash)
                              Positioned.fill(child: LockCover(onOpen: () => setState(() => _locked = false))),
                            if (_splash)
                              Positioned.fill(
                                child: BootSplash(
                                  onDone: () {
                                    setState(() => _splash = false);
                                    store.onScreen.value = true;
                                    // A reinstall resets the launcher's icon; the setting puts it back.
                                    AppIcons.apply();
                                  },
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
                home: const _Root(),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Signed in or not (the intro first on a fresh install), with a cross-fade and a small zoom
/// between them.
class _Root extends StatelessWidget {
  const _Root();
  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final prefs = PrefsScope.of(context);
    final t = Tokens.of(context);
    final Widget page = s.booting || !prefs.loaded
        ? ColoredBox(key: const ValueKey('boot'), color: t.bg, child: const SizedBox.expand())
        : !prefs.introSeen && !s.signedIn
        ? const IntroPage(key: ValueKey('intro'))
        // The disclaimer before anything else (1405/09/25): the login, or the tabs.
        : !prefs.disclaimerOk
        ? const DisclaimerPage(key: ValueKey('disclaimer'))
        : s.signedIn
        ? const Shell(key: ValueKey('shell'))
        : const LoginPage(key: ValueKey('login'));
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 520),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: 1.04, end: 1.0).animate(a), child: child),
      ),
      child: page,
    );
  }
}
