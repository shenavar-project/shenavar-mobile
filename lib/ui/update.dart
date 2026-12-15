/// The update found by `Updater`: a line on Today, a row in «درباره», and a sheet with the version's
/// changes. On Android: «دانلود و نصب», the download's bar, then Android's own install prompt. On a
/// sideloaded iPhone: «صفحه‌ی دانلود», the release page with the `.ipa`, installed as this one was.
library;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../core/fa.dart';
import '../data/update.dart';
import '../state/store.dart';
import '../theme/tokens.dart';
import '../version.dart';
import 'widgets.dart';

/// Opens the sheet for the version found (nothing when none is).
Future<void> openUpdate(BuildContext context) async {
  final s = AppScope.read(context);
  if (s.updater.found == null) return;
  HapticFeedback.selectionClick();
  await showSheet<void>(context, (context, controller) => _UpdateSheet(updater: s.updater, controller: controller));
}

/// "۱۲٫۴": bytes as megabytes, one decimal.
String megabytes(int bytes) {
  final tenths = bytes * 10 ~/ (1024 * 1024);
  return fa('${tenths ~/ 10}٫${tenths % 10}');
}

/// The CHANGELOG section as groups: (title, items); lines outside a group are skipped.
List<(String, List<String>)> noteGroups(String notes) {
  final out = <(String, List<String>)>[];
  for (final raw in notes.split('\n')) {
    final line = raw.trimRight();
    if (line.startsWith('### ')) {
      out.add((line.substring(4).trim(), <String>[]));
    } else if (line.startsWith('- ') && out.isNotEmpty) {
      out.last.$2.add(line.substring(2).trim());
    } else if (line.startsWith('  ') && line.trim().isNotEmpty && out.isNotEmpty && out.last.$2.isNotEmpty) {
      final items = out.last.$2;
      items[items.length - 1] = '${items.last} ${line.trim()}';
    }
  }
  return out;
}

class _UpdateSheet extends StatelessWidget {
  const _UpdateSheet({required this.updater, required this.controller});
  final Updater updater;
  final ScrollController controller;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) {
        final u = updater.found;
        if (u == null) return const SizedBox.shrink();
        final stage = updater.stage;
        final busy = updater.busy;
        final page = updater.pageOnly;
        final label = switch (stage) {
          _ when page => 'صفحه‌ی دانلود',
          UpdateStage.downloading => 'در حال دانلود…',
          UpdateStage.installing => 'در حال باز کردن نصب‌کننده…',
          _ => 'دانلود و نصب',
        };
        return SheetFrame(
          title: 'نسخه‌ی تازه',
          controller: controller,
          footer: Btn(
            label,
            primary: true,
            onTap: busy
                ? null
                : () async {
                    HapticFeedback.mediumImpact();
                    if (page) {
                      await updater.openPage();
                    } else {
                      await updater.install((await Store.appDir()).path);
                    }
                  },
          ),
          children: [
            Entrance(
              index: 0,
              child: Column(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    decoration: BoxDecoration(
                      color: t.accent.withValues(alpha: t.dark ? .22 : .14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Icon(CupertinoIcons.arrow_down_circle, color: t.accent, size: 34),
                  ),
                  const SizedBox(height: 12),
                  Text('نسخه ${fa(u.version)} آمده', style: Type.body(t, size: 22, w: FontWeight.w800)),
                  const SizedBox(height: 4),
                  Text(
                    page
                        ? 'نسخه ${fa(appVersion)} را داری. فایل ipa این نسخه در صفحه‌ی انتشارش است؛ '
                              'مثل بار قبل با Sideloadly یا AltStore نصبش کن.'
                        : 'نسخه ${fa(appVersion)} را داری. اندروید قبل از نصب می‌پرسد و امضای نسخه را هم بررسی می‌کند.',
                    textAlign: TextAlign.center,
                    style: Type.note(t),
                  ),
                ],
              ),
            ),
            for (final (i, (title, items)) in noteGroups(u.notes).indexed)
              Entrance(
                index: i + 1,
                child: Group(
                  sheet: true,
                  children: [
                    GRow(
                      dense: true,
                      leading: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: Type.cap(t)),
                          const SizedBox(height: 6),
                          for (final item in items)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('•  ', style: Type.body(t, size: 15, c: t.label3)),
                                  Expanded(child: Text(fa(item), style: Type.body(t, size: 15))),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            AnimatedSize(
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOutCubic,
              child: busy ? _Progress(updater: updater) : const SizedBox(width: double.infinity),
            ),
            if (!busy && updater.error == null && !page)
              Text(
                'بار اول، اندروید می‌پرسد شناور اجازه‌ی نصب دارد یا نه: اجازه بده، برگرد و دوباره «دانلود و نصب» را بزن.',
                style: Type.note(t),
              ),
            if (updater.error != null)
              AnimatedOpacity(
                opacity: 1,
                duration: const Duration(milliseconds: 200),
                child: Text(updater.error!, style: Type.body(t, size: 15, c: t.red)),
              ),
          ],
        );
      },
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.updater});
  final Updater updater;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final total = updater.total;
    final share = total > 0 ? (updater.downloaded / total).clamp(0.0, 1.0) : null;
    final text = updater.stage == UpdateStage.installing
        ? 'نصب‌کننده‌ی اندروید باز می‌شود…'
        : total > 0
        ? '${megabytes(updater.downloaded)} از ${megabytes(total)} مگابایت'
        : '${megabytes(updater.downloaded)} مگابایت دانلود شد';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: SizedBox(
              height: 6,
              child: Stack(
                children: [
                  Positioned.fill(child: ColoredBox(color: t.fill2)),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: share ?? .3),
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: v,
                      child: ColoredBox(color: t.accent),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(text, style: Type.note(t)),
        ],
      ),
    );
  }
}

/// «درباره»'s row: the state, a tap checks now (or opens the version found). Builds that check only
/// (Android's release builds, a sideloaded iPhone's); elsewhere nothing.
class UpdateRow extends StatelessWidget {
  const UpdateRow({super.key});

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final updater = AppScope.of(context).updater;
    return ListenableBuilder(
      listenable: updater,
      builder: (context, _) {
        // An iPhone knows whether it was sideloaded only after the first check asked.
        if (!updater.enabled) return const SizedBox.shrink();
        final found = updater.found;
        final (String text, Color color) = switch (updater) {
          _ when found != null => ('نسخه ${fa(found.version)} آمده', t.accent),
          _ when updater.stage == UpdateStage.checking => ('در حال بررسی…', t.label2),
          _ when updater.error != null => ('بررسی نشد', t.red),
          _ when updater.upToDate => ('به‌روز است', t.green),
          _ => ('بررسی کن', t.label2),
        };
        return Group(
          children: [
            GRow(
              leading: Row(
                children: [
                  Icon(CupertinoIcons.arrow_down_circle, color: t.accent, size: 22),
                  const SizedBox(width: 12),
                  Text('به‌روزرسانی', style: Type.body(t)),
                ],
              ),
              trailing: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                child: Text(
                  text,
                  key: ValueKey(text),
                  style: Type.body(t, size: 15, c: color),
                ),
              ),
              chevron: true,
              onTap: () => found != null ? openUpdate(context) : updater.check(force: true),
            ),
          ],
        );
      },
    );
  }
}
