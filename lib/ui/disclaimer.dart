/// The disclaimer (asked 1405/09/25: "add a disclaimer too, and call that this is the tool of help
/// people, so always check your تردد in the company's website, and from this version, users should
/// accept that, if they didn't, don't let them use shenavar"). After the intro of a fresh install
/// and before the login, or before the tabs for someone signed in: until it is accepted the app
/// shows only this, doesn't sync and schedules no reminder (`Store.refresh`, `scheduleReminders`).
/// Kept in this phone's prefs (`disclaimer`, which the demo's fresh core can't keep) and in the
/// core's config (`accept_disclaimer`), at [disclaimerRevision]. «نمی‌پذیرم» says why it can't go
/// on; on Android it offers to close Shenavar (iOS apps don't close themselves). «درباره» shows the
/// same text again ([DisclaimerPoints]). The desktop's `ui/src/disclaimer.rs` says the same.
/// «می‌پذیرم» opens after [disclaimerWait] seconds on screen, counted down on it (asked 1405/09/25:
/// "add a timer too when they accept disclaimer, for 10 seconds").
library;

import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../state/prefs.dart' show disclaimerRevision;
import '../state/store.dart';
import '../theme/skins.dart' show Backdrop;
import '../theme/tokens.dart';
import 'widgets.dart';

/// Seconds the page is on screen before «می‌پذیرم» can be pressed. Seconds in the background don't
/// count; going to «نمی‌پذیرم» and back doesn't start over.
const disclaimerWait = 10;

/// The text's title, over the points (the gate's, and «درباره»'s).
const disclaimerTitle = 'پیش از استفاده از اطلاعات و محاسبات';

/// The text, a point at a time: the user's own, word for word (1405/09/28: "for disclaimer use this
/// text instead"), in its formal register. The desktop's `POINTS` says the same, but for the last
/// point's way to report: the phone has no flag button, so it says to shake the phone or use
/// Settings' «گزارش مشکل».
const disclaimerPoints = [
  (
    'مستقل و غیررسمی',
    'شناور یک ابزار مستقل و غیررسمی است و جایگزین سامانه‌ی رسمی حضور و غیاب شرکت محسوب نمی‌شود. این برنامه به زیرساخت سامانه یا فرآیندهای تأیید منابع انسانی وابسته نیست و صرفاً با دریافت اطلاعات تردد و مرخصی از سامانه و اعمال قوانین تعریف‌شده در تنظیمات خود، محاسبات را انجام می‌دهد.',
  ),
  (
    'احتمال وجود خطا',
    'با توجه به احتمال تأخیر در دریافت اطلاعات، تغییر قوانین و محدودیت‌های محاسباتی، ممکن است نتایج ارائه‌شده توسط شناور با اطلاعات یا محاسبات سامانه‌ی رسمی مغایرت داشته باشد یا حاوی خطا باشد.',
  ),
  (
    'سامانه‌ی رسمی، مرجع نهایی است',
    'سامانه‌ی رسمی حضور و غیاب شرکت و تأیید منابع انسانی، تنها مراجع معتبر برای ثبت و تأیید سوابق و محاسبات اداری هستند. توصیه می‌شود اطلاعات تردد، مرخصی و کارکرد خود را همواره از طریق سامانه‌ی رسمی بررسی کنید. در صورت وجود هرگونه مغایرت، اطلاعات سامانه‌ی رسمی ملاک عمل خواهد بود.',
  ),
  (
    'مسئولیت بررسی و تصمیم‌گیری',
    'اطلاعات و نتایج محاسبات شناور صرفاً با هدف اطلاع‌رسانی و تسهیل بررسی ارائه می‌شوند و نباید بدون بررسی و اطمینان از صحت آن‌ها مبنای تصمیم‌گیری یا اقدام اداری قرار گیرند. مسئولیت بررسی نتایج و تصمیم‌گیری بر عهده‌ی کاربر است. همچنین، تمامی درخواست‌ها پیش از ارسال توسط کاربر قابل مشاهده و بررسی هستند و تأیید یا رد نهایی آن‌ها بر عهده‌ی سامانه‌ی رسمی و مراجع ذی‌صلاح شرکت خواهد بود.',
  ),
  (
    'گزارش خطا و مغایرت',
    'در صورت مشاهده‌ی هرگونه خطا، مغایرت یا عملکرد غیرمنتظره، لطفاً با تکان دادن گوشی یا از طریق گزینه‌ی «گزارش مشکل» در تنظیمات، موضوع را شرح دهید و فایل گزارش مربوطه را برای توسعه‌دهنده‌ی شناور ارسال کنید. گزارش‌های شما به شناسایی و رفع مشکلات و بهبود عملکرد برنامه کمک خواهند کرد.',
  ),
];

/// The points, numbered, one after another (the gate's body, and «درباره»).
class DisclaimerPoints extends StatelessWidget {
  const DisclaimerPoints({super.key, this.first = 0});

  /// The [Entrance] index of the first point.
  final int first;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Group(
      children: [
        for (final (n, (title, body)) in disclaimerPoints.indexed)
          Entrance(
            index: first + n,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: t.accent.withValues(alpha: .14), shape: BoxShape.circle),
                    child: Text(
                      fa(n + 1),
                      style: Type.body(t, size: 14, w: FontWeight.w700, c: t.accent),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: Type.body(t, w: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(body, style: Type.body(t, size: 15, c: t.label2).copyWith(height: 1.6)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// The whole app until the disclaimer is accepted.
class DisclaimerPage extends StatefulWidget {
  const DisclaimerPage({super.key});
  @override
  State<DisclaimerPage> createState() => _DisclaimerPageState();
}

class _DisclaimerPageState extends State<DisclaimerPage> {
  bool _read = false, _declined = false, _busy = false;
  int _left = disclaimerWait;
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (timer) {
      // Only while the app is in front (no state yet, as in tests, counts as in front).
      final state = WidgetsBinding.instance.lifecycleState;
      if (!mounted || (state != null && state != AppLifecycleState.resumed)) return;
      setState(() => _left--);
      if (_left <= 0) {
        timer.cancel();
        HapticFeedback.lightImpact();
      }
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Future<void> _accept() async {
    if (!_read || _busy || _left > 0) return;
    HapticFeedback.mediumImpact();
    setState(() => _busy = true);
    await AppScope.read(context).acceptDisclaimer();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final top = MediaQuery.paddingOf(context).top;
    final bottom = MediaQuery.paddingOf(context).bottom;

    Widget head(IconData icon, Color color, String title, String? sub) => Column(
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 620),
          curve: Curves.easeOutBack,
          builder: (context, v, child) => Transform.scale(
            scale: .6 + .4 * v,
            child: Transform.rotate(angle: (1 - v) * -math.pi / 10, child: child),
          ),
          child: Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: color.withValues(alpha: .14),
              boxShadow: [BoxShadow(color: color.withValues(alpha: .22), blurRadius: 24, spreadRadius: 2)],
            ),
            child: Icon(icon, size: 40, color: color),
          ),
        ),
        const SizedBox(height: 14),
        Text(
          title,
          textAlign: TextAlign.center,
          style: Type.body(t, size: 26, w: FontWeight.w800),
        ),
        if (sub != null) ...[
          const SizedBox(height: 6),
          Text(sub, textAlign: TextAlign.center, style: Type.sub(t).copyWith(height: 1.55)),
        ],
      ],
    );

    final asking = Column(
      key: const ValueKey('ask'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Entrance(index: 0, child: head(CupertinoIcons.checkmark_shield_fill, t.accent, disclaimerTitle, null)),
        const SizedBox(height: 22),
        const DisclaimerPoints(first: 1),
        const SizedBox(height: 14),
        Entrance(
          index: 5,
          child: Group(
            children: [
              GRow(
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _read = !_read);
                },
                leading: const Text('خواندم و می‌پذیرم'),
                trailing: Toggle(
                  value: _read,
                  label: 'خواندم و می‌پذیرم',
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    setState(() => _read = v);
                  },
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        Entrance(
          index: 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AnimatedOpacity(
                duration: const Duration(milliseconds: 220),
                opacity: _read && _left <= 0 ? 1 : .55,
                // Springs a little when it opens.
                child: AnimatedScale(
                  scale: _left <= 0 ? 1 : .97,
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.elasticOut,
                  child: Btn(
                    _busy
                        ? 'یک لحظه…'
                        : _left > 0
                        ? 'می‌پذیرم · ${fa(_left)}'
                        : 'می‌پذیرم',
                    primary: true,
                    onTap: _read && !_busy && _left <= 0 ? _accept : null,
                  ),
                ),
              ),
              // The wait, filling a step a second, then gone.
              AnimatedSize(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOut,
                child: _left > 0
                    ? Padding(
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                        child: Column(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(2),
                              child: TweenAnimationBuilder<double>(
                                tween: Tween(end: (disclaimerWait - _left) / disclaimerWait),
                                duration: const Duration(seconds: 1),
                                builder: (context, v, _) => _WaitBar(value: v, color: t.accent, track: t.fill),
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'با حوصله بخوانش؛ «می‌پذیرم» بعد از ${fa(disclaimerWait)} ثانیه باز می‌شود.',
                              textAlign: TextAlign.center,
                              style: Type.sub(t),
                            ),
                          ],
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
        const SizedBox(height: 4),
        Entrance(
          index: 7,
          child: CupertinoButton(
            onPressed: _busy ? null : () => setState(() => _declined = true),
            child: Text(
              'نمی‌پذیرم',
              style: Type.body(t, w: FontWeight.w600, c: t.label2),
            ),
          ),
        ),
      ],
    );

    final declined = Column(
      key: const ValueKey('declined'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: MediaQuery.sizeOf(context).height * .12),
        head(
          CupertinoIcons.xmark_shield_fill,
          t.red,
          'بدون پذیرفتن نمی‌شود',
          'تا این متن را نپذیری، شناور باز نمی‌شود: چیزی همگام نمی‌کند و یادآوری نمی‌فرستد.',
        ),
        const SizedBox(height: 28),
        Btn('خواندن دوباره', primary: true, onTap: () => setState(() => _declined = false)),
        // Android closes the app here; iOS apps don't close themselves, so the screen stays.
        if (Platform.isAndroid) ...[const SizedBox(height: 10), Btn('بستن شناور', onTap: () => SystemNavigator.pop())],
      ],
    );

    return Backdrop(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, top + 34, 16, bottom + 20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 380),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0, .04), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              child: _declined ? declined : asking,
            ),
          ),
        ),
      ),
    );
  }
}

/// A thin bar filled to [value] (0–1), from the reading side.
class _WaitBar extends StatelessWidget {
  const _WaitBar({required this.value, required this.color, required this.track});
  final double value;
  final Color color, track;
  @override
  Widget build(BuildContext context) => Container(
    height: 4,
    color: track,
    alignment: AlignmentDirectional.centerStart,
    child: FractionallySizedBox(
      widthFactor: value.clamp(0, 1),
      child: Container(color: color),
    ),
  );
}
