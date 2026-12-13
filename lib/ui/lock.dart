/// «قفل برنامه» (Settings → همگام‌سازی و امنیت): the phone's own lock (fingerprint, face or the screen
/// lock) when the app opens and when it comes back after a minute away. Native, no plugin (Android's
/// BiometricPrompt or keyguard, iOS LocalAuthentication). While locked the app is covered and blurred;
/// nothing is read or sent because of it, and the core keeps running behind (a sync started before goes on).
library;

import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../theme/tokens.dart';
import 'brand.dart' show Mark;
import 'widgets.dart';

class AppLock {
  AppLock._();
  static const _ch = MethodChannel('shenavar/platform');

  /// Whether the phone has a lock to ask for (a screen lock, a fingerprint or a face).
  static Future<bool> available() async => await _ch.invokeMethod<bool>('can_lock').catchError((_) => false) ?? false;

  /// The phone's own prompt; true once it opened.
  static Future<bool> unlock() async => await _ch.invokeMethod<bool>('unlock').catchError((_) => false) ?? false;

  /// How long away before it locks again.
  static const grace = Duration(minutes: 1);
}

/// The cover while locked: the page behind blurred, the mark, and «باز کردن» (the prompt also opens by
/// itself as the cover appears).
class LockCover extends StatefulWidget {
  const LockCover({super.key, required this.onOpen});
  final VoidCallback onOpen;
  @override
  State<LockCover> createState() => _LockCoverState();
}

class _LockCoverState extends State<LockCover> {
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (_asking) return;
    setState(() => _asking = true);
    final ok = await AppLock.unlock();
    if (!mounted) return;
    setState(() => _asking = false);
    if (ok) {
      HapticFeedback.lightImpact();
      widget.onOpen();
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Semantics(
      label: 'شناور قفل است',
      container: true,
      explicitChildNodes: true,
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 28, sigmaY: 28),
        child: ColoredBox(
          color: t.bg.withValues(alpha: .72),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: .8, end: 1),
                  duration: const Duration(milliseconds: 520),
                  curve: Curves.easeOutBack,
                  builder: (context, s, child) => Transform.scale(scale: s, child: child),
                  child: const Mark(size: 76),
                ),
                const SizedBox(height: 18),
                Text('شناور قفل است', style: Type.body(t, size: 20, w: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('با قفل گوشی‌ات بازش کن.', style: Type.body(t, size: 15, c: t.label2)),
                const SizedBox(height: 22),
                SizedBox(
                  width: 220,
                  child: Btn(_asking ? 'منتظر قفل گوشی…' : 'باز کردن', primary: true, onTap: _asking ? null : _ask),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
