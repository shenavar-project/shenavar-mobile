/// ورود (artboard 0): the system, the personnel number and the password, over a slow drift of
/// colored light that the glass groups pick up. The core keeps the password in its file
/// encrypted with the phone's key (Keystore / Keychain), never in Dart. Below the form, «ورود با
/// کد QR» signs in from the desktop with one scan (`scan.dart`); the demo is the last button, its
/// personas in an action sheet.
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/api.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/skins.dart' show Backdrop;
import '../theme/tokens.dart';
import 'brand.dart';
import 'forms.dart' show confirmAction;
import 'intro.dart' show LoginHandoff;
import 'scan.dart';
import 'widgets.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final _system = TextEditingController();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  late final _drift = AnimationController(vsync: this, duration: const Duration(seconds: 18))..repeat();
  bool _busy = false;
  String? _error;
  (Tone, String)? _probe;
  int _shake = 0;
  final _passFocus = FocusNode();
  Store? _store;

  /// The address the form starts with, as the desktop's setup does: the one used last (not the demo's
  /// loopback), else the build's `SHENAVAR_DEFAULT_SERVER` (`--dart-define`; the release workflow
  /// takes it from the repository variable), so «ادامه» works without typing it. A build without
  /// one starts empty: the source names no server.
  static const _defaultSystem = String.fromEnvironment('SHENAVAR_DEFAULT_SERVER');

  /// The address's shape, for the placeholder and an error: the default, else an example.
  static const _example = _defaultSystem == '' ? 'es.example.com' : _defaultSystem;

  @override
  void initState() {
    super.initState();
    final last = AppScope.read(context).status?.baseUrl ?? '';
    final host = Uri.tryParse(last)?.host ?? '';
    _system.text = host.isEmpty || host == '127.0.0.1' || host == 'localhost'
        ? _defaultSystem
        : last.replaceFirst(RegExp(r'^https://'), '');
    // Back from the intro's scanner without reaching the desktop: the form takes over.
    final handoff = LoginHandoff.pending;
    LoginHandoff.pending = null;
    if (handoff != null) WidgetsBinding.instance.addPostFrameCallback((_) => _fallback(handoff));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final s = AppScope.read(context);
    if (s != _store) {
      _store?.pairLink.removeListener(_linked);
      _store = s..pairLink.addListener(_linked);
      if (s.pairLink.value != null) WidgetsBinding.instance.addPostFrameCallback((_) => _linked());
    }
  }

  /// Signs in from the desktop's code: the scanner, or a link already read by the camera app.
  Future<void> _scan({String? code}) async {
    if (_busy) return;
    final r = await openScanner(context, code: code);
    if (r is ScanFallback && mounted) _fallback(r);
  }

  /// The desktop didn't answer: the code's address and personnel number go in the form, and the
  /// password is what's left to type.
  void _fallback(ScanFallback r) {
    setState(() {
      if (r.baseUrl != null) _system.text = r.baseUrl!.replaceFirst('https://', '');
      if (r.username != null) _user.text = fa(r.username!);
      _error = null;
      _probe = (Tone.bad, '${r.message} نشانی و شماره پرسنلی از کد آمد؛ رمزت را بزن.');
    });
    _passFocus.requestFocus();
  }

  /// A `shenavar://pair` link from outside: asks before using it.
  Future<void> _linked() async {
    final link = _store?.pairLink.value;
    if (link == null || !mounted) return;
    _store!.pairLink.value = null;
    String? host;
    try {
      host = (await AppScope.read(context).api.pairPeek(link)).hostName;
    } on ApiError {
      if (mounted) _fail('این کد شناور نیست.');
      return;
    }
    if (!mounted) return;
    final ok = await confirmAction(
      context,
      title: 'ورود با کد رایانه؟',
      message: host == null
          ? 'حساب و تنظیماتت از رایانه‌ای که این کد را ساخته می‌آید.'
          : 'حساب و تنظیماتت از «$host» می‌آید. فقط اگر این کد را خودت ساخته‌ای ادامه بده.',
      action: 'ورود',
      destructive: false,
    );
    if (ok && mounted) await _scan(code: link);
  }

  @override
  void dispose() {
    _store?.pairLink.removeListener(_linked);
    _passFocus.dispose();
    _system.dispose();
    _user.dispose();
    _pass.dispose();
    _drift.dispose();
    super.dispose();
  }

  /// The address as typed, with https:// added when it has no scheme.
  String get _url {
    var v = latin(_system.text.trim()).replaceAll(RegExp(r'/+$'), '');
    if (v.isNotEmpty && !v.contains('://')) v = 'https://$v';
    return v;
  }

  /// The core's connection test, in the desktop's words (`setup::TestResult`).
  Future<void> _test() async {
    if (_system.text.trim().isEmpty) {
      setState(() => _probe = (Tone.bad, 'نشانی سامانه را بنویس.'));
      return;
    }
    setState(() => _probe = (Tone.wait, 'در حال آزمودن…'));
    try {
      final r = await AppScope.read(context).api.connectionTest(_url, latin(_user.text.trim()));
      if (!mounted) return;
      final user = fa(_user.text.trim());
      final (Tone, String) line;
      if (r['reachable'] == true) {
        line = switch (r['user_known']) {
          true => (Tone.ok, 'سامانه در دسترس است و شماره پرسنلی $user در آن هست.'),
          false => (Tone.bad, 'شماره پرسنلی $user در سامانه پیدا نشد.'),
          _ => (
            Tone.ok,
            r['tls_unchecked'] == true
                ? 'سامانه در دسترس است (گواهی بررسی نشد).'
                : 'سامانه در دسترس است؛ اتصالش هم امن است.',
          ),
        };
      } else {
        line = (
          Tone.bad,
          switch (r['problem']) {
            'bad_url' => 'نشانی درست نیست؛ مثلاً $_example',
            'certificate' => 'گواهی امنیتی سامانه پذیرفته نشد؛ شاید منقضی شده یا عوض شده.',
            'server' => 'سامانه خطا داد؛ کمی بعد دوباره امتحان کن.',
            'not_elmo' => 'این نشانی پاسخ داد، ولی صفحه ورود سامانه حضور و غیاب نیست.',
            _ => 'به سامانه وصل نشد. سامانه فقط از شبکه اداره در دسترس است.',
          },
        );
      }
      setState(() => _probe = line);
    } on ApiError catch (e) {
      if (mounted) setState(() => _probe = (Tone.bad, e.message));
    }
  }

  void _fail(String text) {
    HapticFeedback.heavyImpact();
    setState(() {
      _error = text;
      _shake++;
    });
  }

  Future<void> _go({bool force = false}) async {
    if (_busy) return;
    final user = latin(_user.text.trim());
    if (_system.text.trim().isEmpty) return _fail('نشانی سامانه را بنویس.');
    if (user.isEmpty || _pass.text.isEmpty) return _fail('شماره پرسنلی و رمز را بنویس.');
    setState(() {
      _busy = true;
      _error = null;
    });
    final store = AppScope.read(context);
    try {
      await store.signIn(baseUrl: _url, username: user, password: _pass.text, force: force);
      HapticFeedback.mediumImpact();
      _pass.clear();
    } on ApiError catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      if (e.code == 'session_taken' && !force) {
        // «بستن نشست دیگر» is off: ask, as the desktop does.
        final ok = await confirmAction(
          context,
          title: 'جای دیگری وارد سامانه شده‌ای',
          message: 'سامانه‌ی جدید یک نشست می‌پذیرد. آن را می‌بندی تا شناور وارد شود؟',
          action: 'بستن نشست دیگر و ورود',
          destructive: false,
        );
        if (ok) return _go(force: true);
        _pass.clear();
        return;
      }
      _pass.clear();
      _fail(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// The demo: a persona of the mock that runs inside the app, picked from an action sheet.
  Future<void> _demo() async {
    const names = {
      'leaves': 'با مرخصی ساعتی صبح و عصر',
      'missing': 'با تردد جاافتاده',
      'telework': 'با دورکاری سه‌شنبه‌ها',
      'punctual': 'همیشه سر وقت',
      'late': 'دیر می‌آید',
      'multi': 'چند بار بیرون می‌رود',
    };
    final persona = await showCupertinoModalPopup<String>(
      context: context,
      builder: (context) => CupertinoActionSheet(
        title: const Text('نسخه نمایشی'),
        message: const Text('سامانه‌ای آزمایشی روی همین گوشی، با داده‌های ساختگی. چیزی به سامانه‌ی واقعی نمی‌رود.'),
        actions: [
          for (final e in names.entries)
            CupertinoActionSheetAction(onPressed: () => Navigator.of(context).pop(e.key), child: Text(e.value)),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('انصراف'),
        ),
      ),
    );
    if (persona == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await AppScope.read(context).signInDemo(persona);
    } on ApiError catch (e) {
      if (mounted) _fail(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;
    final field = Type.body(t);
    Widget row(String label, Widget input) => Container(
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
      child: Row(
        children: [
          SizedBox(width: 108, child: Text(label)),
          Expanded(child: input),
        ],
      ),
    );
    Widget sep() => Padding(
      padding: const EdgeInsetsDirectional.only(start: 18),
      child: Container(height: .5, color: t.sep),
    );

    final form = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entrance(
          index: 0,
          child: Column(
            children: [
              AnimatedBuilder(
                animation: _drift,
                builder: (context, child) =>
                    Transform.translate(offset: Offset(0, math.sin(_drift.value * 2 * math.pi * 3) * 3), child: child),
                child: const Mark(),
              ),
              const SizedBox(height: 16),
              Text('Shenavar', style: Type.largeTitle(t)),
              Text('به سامانه حضور وصل شو', style: Type.body(t, size: 20, w: FontWeight.w700)),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'با کد QR رایانه، یا یک بار با نشانی سامانه و حسابت وارد شو. شناور از روی ترددها می‌گوید کی می‌توانی بروی.',
                  textAlign: TextAlign.center,
                  style: Type.note(t).copyWith(fontSize: 15),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Entrance(
          index: 1,
          child: TweenAnimationBuilder<double>(
            key: ValueKey(_shake),
            tween: Tween(begin: _shake == 0 ? 0 : 1, end: 0),
            duration: const Duration(milliseconds: 500),
            builder: (context, v, child) =>
                Transform.translate(offset: Offset(math.sin(v * math.pi * 6) * 10 * v, 0), child: child),
            child: Glass(
              radius: 26,
              tint: t.dark ? null : const Color(0xB3FFFFFF),
              child: Column(
                children: [
                  row(
                    'سامانه',
                    CupertinoTextField.borderless(
                      controller: _system,
                      style: field,
                      padding: EdgeInsets.zero,
                      placeholder: _example,
                      placeholderStyle: Type.body(t, c: t.label3),
                      textDirection: TextDirection.ltr,
                      keyboardType: TextInputType.url,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      onChanged: (_) => setState(() => _probe = null),
                    ),
                  ),
                  sep(),
                  row(
                    'شماره پرسنلی',
                    CupertinoTextField.borderless(
                      controller: _user,
                      style: field,
                      padding: EdgeInsets.zero,
                      placeholder: 'مثلاً ۱۲۳۴۵',
                      placeholderStyle: Type.body(t, c: t.label3),
                      autocorrect: false,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                    ),
                  ),
                  sep(),
                  row(
                    'رمز',
                    CupertinoTextField.borderless(
                      controller: _pass,
                      focusNode: _passFocus,
                      style: field,
                      padding: EdgeInsets.zero,
                      obscureText: true,
                      autofillHints: const [AutofillHints.password],
                      onSubmitted: (_) => _go(),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 8, 18, 0),
          child: Row(
            children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _error != null
                      ? St(Tone.bad, _error!, key: ValueKey(_error))
                      : _probe != null
                      ? St(_probe!.$1, _probe!.$2, key: ValueKey(_probe!.$2))
                      : const SizedBox(height: 20),
                ),
              ),
              CupertinoButton(
                padding: const EdgeInsets.symmetric(vertical: 8),
                minimumSize: Size.zero,
                onPressed: _test,
                child: Text(
                  'تست اتصال',
                  style: Type.body(t, size: 15, w: FontWeight.w600, c: t.tint),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 7, 18, 0),
          child: Text(
            'رمزت فقط روی همین گوشی می‌ماند، قفل‌شده با کلید گوشی. سامانه فقط از شبکه اداره جواب می‌دهد.',
            style: Type.note(t),
          ),
        ),
      ],
    );

    // The skin's page under the login's own drifting light (its falling pieces would compete).
    return Backdrop(
      fx: false,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(child: _Backdrop(drift: _drift)),
          ),
          Positioned.fill(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(16, top + 38, 16, bottom + 20),
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight - top - bottom - 58),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        form,
                        const Spacer(),
                        const SizedBox(height: 22),
                        Entrance(
                          index: 3,
                          child: Btn(
                            _busy ? 'در حال ورود…' : 'ادامه',
                            primary: true,
                            onTap: _busy ? null : () => _go(),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Entrance(
                          index: 4,
                          child: Btn(
                            'ورود با کد QR رایانه',
                            icon: CupertinoIcons.qrcode_viewfinder,
                            onTap: _busy ? null : () => _scan(),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Entrance(
                          index: 5,
                          child: CupertinoButton(
                            onPressed: _busy ? null : _demo,
                            child: Text(
                              'امتحان با نسخه نمایشی',
                              style: Type.body(t, w: FontWeight.w600, c: t.tint),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Three soft lights drifting behind the glass, in the accent, teal and purple.
class _Backdrop extends StatelessWidget {
  const _Backdrop({required this.drift});
  final Animation<double> drift;
  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: drift,
        builder: (context, _) => CustomPaint(painter: _Lights(drift.value, [t.accent, t.teal, t.purple], t.dark)),
      ),
    );
  }
}

class _Lights extends CustomPainter {
  _Lights(this.v, this.colors, this.dark);
  final double v;
  final List<Color> colors;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final a = v * 2 * math.pi;
    final spots = [
      Offset(size.width * (.25 + .12 * math.sin(a)), size.height * (.42 + .06 * math.cos(a))),
      Offset(size.width * (.8 + .1 * math.cos(a * 2)), size.height * (.3 + .08 * math.sin(a * 2))),
      Offset(size.width * (.55 + .14 * math.sin(a + 2)), size.height * (.68 + .06 * math.cos(a * 3))),
    ];
    for (var i = 0; i < spots.length; i++) {
      final r = size.width * (.42 + .05 * math.sin(a * (i + 1)));
      canvas.drawCircle(
        spots[i],
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              colors[i].withValues(alpha: dark ? .32 : .22),
              colors[i].withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: spots[i], radius: r)),
      );
    }
  }

  @override
  bool shouldRepaint(_Lights o) => o.v != v || o.dark != dark;
}
