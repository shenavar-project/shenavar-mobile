/// «ورود با کد QR» (asked 1405/09/17: "a login with QR code … when I scan it with my phone, it logs
/// in automatically"). The desktop shows a one-time code (Settings → حساب → «ورود در گوشی با کد
/// QR»); this screen reads it and signs in at once: the core reaches the desktop on the same
/// network, takes the account and the settings that decide the figures, and checks the password
/// with the system (`Store.signInWithCode`). Nothing here sees the password or keeps the code.
///
/// When the desktop doesn't answer (another network, a firewall, the office Wi-Fi keeping devices
/// apart), the screen goes back to the form with the code's address and personnel number filled
/// in, so only the password is left to type ([ScanResult.fallback]).
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../data/api.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// How the scanner ended, for the login form.
sealed class ScanResult {
  const ScanResult();
}

class ScanSignedIn extends ScanResult {
  const ScanSignedIn();
}

/// The desktop didn't answer: fill the form from the code.
class ScanFallback extends ScanResult {
  const ScanFallback({this.baseUrl, this.username, this.hostName, required this.message});
  final String? baseUrl, username, hostName;
  final String message;
}

/// Opens the scanner; with `code` (a `shenavar://pair` link opened from outside, already
/// confirmed) it skips the camera and signs in with it.
Future<ScanResult?> openScanner(BuildContext context, {String? code}) {
  final store = AppScope.read(context);
  return Navigator.of(context, rootNavigator: true).push<ScanResult>(
    CupertinoPageRoute(
      fullscreenDialog: true,
      builder: (_) => AppScope(
        store: store,
        child: ScanPage(code: code),
      ),
    ),
  );
}

enum _Phase { scanning, joining, done, failed }

class ScanPage extends StatefulWidget {
  const ScanPage({super.key, this.code});
  final String? code;
  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with TickerProviderStateMixin {
  MobileScannerController? _camera;
  late final _breath = AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  late final _lock = AnimationController(vsync: this, duration: const Duration(milliseconds: 520));
  _Phase _phase = _Phase.scanning;
  String? _message;

  /// A code that isn't Shenavar's, said for a moment.
  String? _hint;
  bool _torch = false;

  @override
  void initState() {
    super.initState();
    if (widget.code != null) {
      _phase = _Phase.joining;
      _lock.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _join(widget.code!));
    } else {
      _camera = MobileScannerController(
        formats: const [BarcodeFormat.qrCode],
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    }
  }

  @override
  void dispose() {
    _camera?.dispose();
    _breath.dispose();
    _lock.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_phase != _Phase.scanning) return;
    final values = [for (final b in capture.barcodes) ?b.rawValue];
    final code = values.where((v) => v.startsWith('shenavar://pair')).firstOrNull;
    if (code == null) {
      if (values.isNotEmpty && _hint == null) {
        setState(() => _hint = 'این کد شناور نیست. کد صفحه‌ی «ورود در گوشی» رایانه را بگیر.');
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _hint = null);
        });
      }
      return;
    }
    HapticFeedback.mediumImpact();
    _join(code);
  }

  /// Closes this page, even when another opened over it meanwhile (signing in brings up the
  /// tabs, which may show the birthday card on top): a plain pop would close that one instead.
  void _close(ScanResult? result) {
    final route = ModalRoute.of(context);
    final nav = Navigator.of(context);
    if (route == null || route.isCurrent) {
      nav.pop(result);
    } else {
      nav.removeRoute(route, result);
    }
  }

  Future<void> _join(String code) async {
    setState(() {
      _phase = _Phase.joining;
      _message = null;
      _hint = null;
    });
    _lock.forward();
    _camera?.stop();
    final store = AppScope.read(context);
    try {
      await store.signInWithCode(code);
      if (!mounted) return;
      HapticFeedback.heavyImpact();
      setState(() => _phase = _Phase.done);
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) _close(const ScanSignedIn());
    } on ApiError catch (e) {
      if (!mounted) return;
      if (e.code == 'pair_unreachable') {
        ScanFallback? back;
        try {
          final p = await store.api.pairPeek(code);
          back = ScanFallback(baseUrl: p.baseUrl, username: p.username, hostName: p.hostName, message: e.message);
        } on ApiError {
          back = ScanFallback(message: e.message);
        }
        if (mounted) _close(back);
        return;
      }
      HapticFeedback.heavyImpact();
      setState(() {
        _phase = _Phase.failed;
        _message = e.message;
      });
    }
  }

  Future<void> _again() async {
    setState(() {
      _phase = _Phase.scanning;
      _message = null;
    });
    _lock.reverse();
    if (_camera == null) {
      setState(
        () => _camera = MobileScannerController(
          formats: const [BarcodeFormat.qrCode],
          detectionSpeed: DetectionSpeed.noDuplicates,
        ),
      );
    } else {
      await _camera!.start();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final pad = MediaQuery.paddingOf(context);
    final camera = _camera;
    return CupertinoPageScaffold(
      backgroundColor: const Color(0xFF000000),
      child: Stack(
        children: [
          if (camera != null)
            Positioned.fill(
              child: MobileScanner(
                controller: camera,
                onDetect: _onDetect,
                errorBuilder: (context, e) => _CameraProblem(error: e),
                placeholderBuilder: (context) => const ColoredBox(color: Color(0xFF000000)),
              ),
            ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: Listenable.merge([_breath, _lock]),
                builder: (context, _) => CustomPaint(
                  painter: _Finder(
                    breath: _breath.value,
                    lock: Curves.easeOutBack.transform(_lock.value).clamp(0, 1.1).toDouble(),
                    scanning: _phase == _Phase.scanning,
                    accent: t.tint,
                    top: pad.top,
                  ),
                ),
              ),
            ),
          ),
          // The middle of the frame: a spinner while signing in, then a check.
          Positioned.fill(
            child: IgnorePointer(
              child: Align(
                alignment: const Alignment(0, -.18),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  transitionBuilder: (c, a) => ScaleTransition(
                    scale: Tween(begin: .6, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
                    child: FadeTransition(opacity: a, child: c),
                  ),
                  child: switch (_phase) {
                    _Phase.joining => const CupertinoActivityIndicator(
                      key: ValueKey('wait'),
                      radius: 18,
                      color: Color(0xFFFFFFFF),
                    ),
                    _Phase.done => _Check(key: const ValueKey('done'), color: t.tint),
                    _ => const SizedBox(key: ValueKey('none')),
                  },
                ),
              ),
            ),
          ),
          PositionedDirectional(
            top: pad.top + 10,
            start: 16,
            child: GlassButton(
              label: 'بستن',
              onTap: _phase == _Phase.joining ? null : () => Navigator.of(context).pop(),
              child: const Icon(CupertinoIcons.xmark, size: 19),
            ),
          ),
          if (camera != null)
            PositionedDirectional(
              top: pad.top + 10,
              end: 16,
              child: GlassButton(
                label: _torch ? 'خاموش کردن چراغ' : 'روشن کردن چراغ',
                onTap: () async {
                  await camera.toggleTorch();
                  setState(() => _torch = !_torch);
                },
                child: Icon(_torch ? CupertinoIcons.bolt_fill : CupertinoIcons.bolt_slash, size: 19),
              ),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: pad.bottom + 18,
            child: Glass(
              radius: 28,
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: AnimatedSize(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 240),
                  child: KeyedSubtree(key: ValueKey('${_phase.name}$_hint'), child: _card(t)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _card(Tokens t) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: switch (_phase) {
      _Phase.scanning => [
        Text('کد رایانه را اسکن کن', style: Type.body(t, size: 19, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          _hint ?? 'در شناور رایانه: تنظیمات ← حساب ← «ورود در گوشی با کد QR». گوشی و رایانه در یک شبکه باشند.',
          style: Type.body(t, size: 15, c: _hint != null ? t.orange : t.label2),
        ),
      ],
      _Phase.joining => [
        Text('در حال ورود…', style: Type.body(t, size: 19, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('حسابت را از رایانه می‌گیرم و با سامانه چک می‌کنم.', style: Type.body(t, size: 15, c: t.label2)),
      ],
      _Phase.done => [
        Text('وارد شدی', style: Type.body(t, size: 19, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text('تنظیماتت هم از رایانه آمد.', style: Type.body(t, size: 15, c: t.label2)),
      ],
      _Phase.failed => [
        Text('ورود با این کد نشد', style: Type.body(t, size: 19, w: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(_message ?? '', style: Type.body(t, size: 15, c: t.label2)),
        const SizedBox(height: 14),
        Btn('یک کد تازه بساز و دوباره اسکن کن', primary: true, icon: CupertinoIcons.qrcode_viewfinder, onTap: _again),
      ],
    },
  );
}

/// No camera: no permission, or none on this phone.
class _CameraProblem extends StatelessWidget {
  const _CameraProblem({required this.error});
  final MobileScannerException error;
  @override
  Widget build(BuildContext context) {
    final denied = error.errorCode == MobileScannerErrorCode.permissionDenied;
    return ColoredBox(
      color: const Color(0xFF000000),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 36),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(CupertinoIcons.camera, size: 44, color: Color(0xB3FFFFFF)),
              const SizedBox(height: 14),
              Text(
                denied
                    ? 'شناور اجازه‌ی دوربین ندارد. از تنظیمات گوشی بده، یا با رمز وارد شو.'
                    : 'دوربین باز نشد. با رمز وارد شو.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xE6FFFFFF), fontSize: 16, height: 1.5),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The viewfinder: the camera dimmed outside a rounded window, corners that breathe while it looks
/// and close in on the code once read, and a line of light sweeping the window.
class _Finder extends CustomPainter {
  _Finder({required this.breath, required this.lock, required this.scanning, required this.accent, required this.top});
  final double breath, lock;
  final bool scanning;
  final Color accent;
  final double top;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width * .7, 300.0);
    final center = Offset(size.width / 2, size.height * .41);
    final pulse = scanning ? math.sin(breath * 2 * math.pi) * 5 : 0.0;
    final grow = side * .06 * (1 - lock.clamp(0, 1)) + pulse;
    final window = Rect.fromCenter(center: center, width: side + grow, height: side + grow);
    final r = Radius.circular(side * .14);

    // Dim around the window.
    final dim = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(RRect.fromRectAndRadius(window, r));
    canvas.drawPath(dim, Paint()..color = const Color(0x8C000000));

    // The corners: white while looking, the accent once locked.
    final c = Color.lerp(const Color(0xFFFFFFFF), accent, lock.clamp(0, 1))!;
    final len = side * (.16 + .1 * lock.clamp(0, 1));
    final paint = Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final rr = r.x;
    for (final (cx, cy, sx, sy) in [
      (window.left, window.top, 1.0, 1.0),
      (window.right, window.top, -1.0, 1.0),
      (window.left, window.bottom, 1.0, -1.0),
      (window.right, window.bottom, -1.0, -1.0),
    ]) {
      final p = Path()
        ..moveTo(cx, cy + sy * len)
        ..lineTo(cx, cy + sy * rr)
        ..arcToPoint(Offset(cx + sx * rr, cy), radius: r, clockwise: sx * sy > 0)
        ..lineTo(cx + sx * len, cy);
      canvas.drawPath(p, paint);
    }

    // The sweep: a soft line moving down and back while looking.
    if (scanning) {
      final y = window.top + window.height * (.12 + .76 * (.5 - .5 * math.cos(breath * 2 * math.pi)));
      final line = Rect.fromLTWH(window.left + 16, y - 1.5, window.width - 32, 3);
      canvas.drawRRect(
        RRect.fromRectAndRadius(line.inflate(6), const Radius.circular(8)),
        Paint()
          ..color = accent.withValues(alpha: .35)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(line, const Radius.circular(2)),
        Paint()
          ..shader = LinearGradient(
            colors: [accent.withValues(alpha: 0), const Color(0xFFFFFFFF), accent.withValues(alpha: 0)],
          ).createShader(line),
      );
    }
  }

  @override
  bool shouldRepaint(_Finder o) => o.breath != breath || o.lock != lock || o.scanning != scanning || o.accent != accent;
}

/// A check drawn in, in a white circle.
class _Check extends StatelessWidget {
  const _Check({super.key, required this.color});
  final Color color;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 520),
    curve: Curves.easeOutCubic,
    builder: (context, v, _) => CustomPaint(size: const Size.square(76), painter: _CheckPainter(v, color)),
  );
}

class _CheckPainter extends CustomPainter {
  _CheckPainter(this.v, this.color);
  final double v;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    canvas.drawCircle(
      c,
      size.width / 2 * Curves.easeOutBack.transform(math.min(1, v * 1.6)),
      Paint()..color = const Color(0xF2FFFFFF),
    );
    final p = Path()
      ..moveTo(size.width * .3, size.height * .52)
      ..lineTo(size.width * .44, size.height * .66)
      ..lineTo(size.width * .71, size.height * .37);
    final m = p.computeMetrics().first;
    final drawn = m.extractPath(0, m.length * ((v - .3) / .7).clamp(0, 1));
    canvas.drawPath(
      drawn,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter o) => o.v != v;
}
