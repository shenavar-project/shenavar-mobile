/// «گزارش مشکل» (asked 1405/09/17: "follow any standards all mobile phone apps do … shake phone for
/// report"): shake the phone, or Settings → «گزارش مشکل». The desktop's own report, made by the core
/// (`report`: a zip of the redacted logs, the attendance behind the numbers, the note and a picture of
/// the screen; no password, cookie or session), then the phone's share sheet: the user picks mail,
/// Telegram or anything else and sends it. Shenavar sends nothing itself.
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../data/core.dart' show ApiError;
import '../state/prefs.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import 'widgets.dart';

/// Around the whole app (`app.dart`), so a report can picture the screen as it was.
final reportShotKey = GlobalKey();

bool _open = false;

/// Opens the report: the screen's picture first (so the sheet isn't in it), then the sheet.
/// `shaken`: opened by a shake, so the sheet says how to turn that off.
Future<void> openReport(BuildContext context, {String? screen, bool picture = true, bool shaken = false}) async {
  if (_open) return;
  _open = true;
  try {
    final shot = picture ? await _picture() : null;
    if (!context.mounted) return;
    HapticFeedback.mediumImpact();
    await showSheet<void>(
      context,
      (context, controller) => _ReportSheet(shot: shot, screen: screen, shaken: shaken, controller: controller),
    );
  } finally {
    _open = false;
  }
}

Future<Uint8List?> _picture() async {
  final boundary = reportShotKey.currentContext?.findRenderObject();
  if (boundary is! RenderRepaintBoundary) return null;
  try {
    final image = await boundary.toImage(pixelRatio: 1.5);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.shot, required this.screen, required this.shaken, required this.controller});
  final Uint8List? shot;
  final String? screen;
  final bool shaken;
  final ScrollController controller;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _note = TextEditingController();
  late bool _withShot = widget.shot != null;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final s = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? path;
      if (_withShot && widget.shot != null) {
        final f = File('${Directory.systemTemp.path}/shenavar-report-shot.png');
        await f.writeAsBytes(widget.shot!, flush: true);
        path = f.path;
      }
      final r = await s.report(note: _note.text.trim(), screen: widget.screen, screenshotPath: path);
      final shared = await s.shareReport(r);
      if (!mounted) return;
      if (!shared) {
        setState(() => _error = 'برگه‌ی اشتراک باز نشد. دوباره امتحان کن.');
      } else {
        Navigator.of(context).pop();
      }
    } on ApiError catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final shot = widget.shot;
    return SheetFrame(
      title: 'گزارش مشکل',
      controller: widget.controller,
      footer: Btn(_busy ? 'در حال آماده کردن…' : 'آماده کردن و فرستادن…', primary: true, onTap: _busy ? null : _send),
      children: [
        const Entrance(
          index: 0,
          child: Foot(
            'بنویس چه شد. با لاگ‌ها و ترددهای دو ماه اخیر در یک فایل zip جمع می‌شود و رمز و نشست در آن نیست. '
            'بعد برگه‌ی اشتراک باز می‌شود و خودت با ایمیل یا هر برنامه‌ای می‌فرستی‌اش.',
          ),
        ),
        Entrance(
          index: 1,
          child: Group(
            sheet: true,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                child: CupertinoTextField(
                  controller: _note,
                  minLines: 4,
                  maxLines: 8,
                  maxLength: 2000,
                  placeholder: 'چه شد؟ مثلاً: بعد از یادداشت خروج، حلقه‌ی امروز عوض نشد.',
                  decoration: null,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
                  style: Type.body(t),
                  placeholderStyle: Type.body(t, c: t.label3),
                ),
              ),
            ],
          ),
        ),
        if (shot != null)
          Entrance(
            index: 2,
            child: Group(
              sheet: true,
              children: [
                GRow(
                  leading: Row(
                    children: [
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 260),
                        opacity: _withShot ? 1 : .35,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.memory(shot, height: 76, fit: BoxFit.contain, gaplessPlayback: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(child: Stacked('تصویر این صفحه هم برود', 'همان صفحه‌ای که تکان دادی')),
                    ],
                  ),
                  trailing: Toggle(
                    value: _withShot,
                    onChanged: (v) => setState(() => _withShot = v),
                    label: 'تصویر این صفحه هم برود',
                  ),
                ),
              ],
            ),
          ),
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(_error!, style: Type.body(t, size: 15, c: t.red)),
                ),
        ),
        if (widget.shaken)
          Foot(
            Prefs.instance.shakeReport
                ? 'این صفحه با تکان دادن گوشی باز شد. در تنظیمات ← «گزارش مشکل» خاموشش کن.'
                : 'باز شدن با تکان خاموش است.',
          ),
      ],
    );
  }
}
