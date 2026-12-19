/// The profile (asked 1405/09/17: "we don't need an info in all pages, you can use profile
/// instead"): the avatar at the head of every tab opens one sheet with the account, the one guide
/// («راهنما», every screen's note on one page: "for info in all pages, make it one"), settings and
/// the experiments. One place for everything that isn't the screen itself.
library;

import 'package:cupertino_ui/cupertino_ui.dart';

import '../core/fa.dart';
import '../state/prefs.dart';
import '../state/store.dart';
import '../theme/glass.dart';
import '../theme/skins.dart' show skinById;
import '../theme/tokens.dart';
import 'experiments.dart';
import 'forms.dart';
import 'info.dart';
import 'look.dart';
import 'settings.dart';
import 'widgets.dart';

/// The avatar: the user's initials on glass, with a dot while the guide was never opened, and
/// the presence dot at its foot (asked 1405/09/28): green online, an empty ring offline, red with
/// «مزاحم نشو».
class ProfileButton extends StatelessWidget {
  const ProfileButton({super.key});

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final unread = PrefsScope.of(context).notesRead.isEmpty;
    final presence = s.presence;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        GlassButton(
          label: 'پروفایل، راهنما و تنظیمات، ${presence.words}',
          onTap: () => openProfile(context),
          child: Text(s.status?.initials ?? '؟'),
        ),
        PositionedDirectional(bottom: 0, end: 0, child: IgnorePointer(child: PresenceDot(presence))),
        PositionedDirectional(
          top: 1,
          end: 1,
          child: IgnorePointer(
            child: AnimatedScale(
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              scale: unread ? 1 : 0,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: t.accent,
                  shape: BoxShape.circle,
                  border: Border.all(color: t.bg, width: 1.5),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The presence dot, ringed in the page's color so it reads on any skin: the status colors
/// (approved green, rejected red), never the skin's; offline, an empty ring. A change grows the new
/// one in place of the old.
class PresenceDot extends StatelessWidget {
  const PresenceDot(this.presence, {super.key, this.size = 12});
  final Presence presence;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final fill = switch (presence) {
      Presence.online => t.green,
      Presence.quiet => t.red,
      Presence.offline => null,
    };
    return AnimatedSwitcher(
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 280),
      switchInCurve: Curves.easeOutBack,
      switchOutCurve: Curves.easeIn,
      transitionBuilder: (child, a) => ScaleTransition(
        scale: a,
        child: FadeTransition(opacity: a, child: child),
      ),
      child: Container(
        key: ValueKey(presence),
        width: size,
        height: size,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(color: t.bg, shape: BoxShape.circle),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: fill,
            shape: BoxShape.circle,
            border: fill == null ? Border.all(color: t.label2, width: 1.4) : null,
          ),
        ),
      ),
    );
  }
}

/// A tab's screen opened as a page (an experiment moved it off the tab bar): back, in its place.
class BackLead extends StatelessWidget {
  const BackLead({super.key});
  @override
  Widget build(BuildContext context) => GlassButton(
    label: 'برگشت',
    onTap: () => Navigator.of(context).maybePop(),
    child: const Icon(CupertinoIcons.chevron_right, size: 20),
  );
}

Future<void> openProfile(BuildContext context) {
  // Pages open from the tab, once the sheet is down, not on top of the sheet.
  final outer = context;
  void go(BuildContext sheet, Widget page) {
    Navigator.of(sheet).pop();
    push(outer, page);
  }

  return showSheet<void>(
    context,
    (context, controller) => _ProfileSheet(controller: controller, go: (page) => go(context, page)),
  );
}

class _ProfileSheet extends StatelessWidget {
  const _ProfileSheet({required this.controller, required this.go});
  final ScrollController controller;
  final void Function(Widget page) go;

  @override
  Widget build(BuildContext context) {
    final s = AppScope.of(context);
    final t = Tokens.of(context);
    final prefs = PrefsScope.of(context);
    final read = prefs.notesRead;
    final on = [
      for (final e in Exp.values)
        if (prefs.on(e)) e,
    ].length;
    var i = 0;
    Widget step(Widget w) => Entrance(index: i++, child: w);
    return SheetFrame(
      title: 'پروفایل',
      controller: controller,
      children: [
        step(
          Pressable(
            onTap: () => go(const AccountPage()),
            semantics: 'حساب',
            scale: .98,
            builder: (context, p) => AccountCard(store: s, pressed: p),
          ),
        ),
        step(
          Group(
            sheet: true,
            children: [
              GRow(
                dense: true,
                leading: Row(
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(color: t.fill, borderRadius: BorderRadius.circular(7)),
                      alignment: Alignment.center,
                      child: PresenceDot(s.presence, size: 16),
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: Stacked('مزاحم نشو', _presenceNote(s))),
                  ],
                ),
                trailing: Toggle(
                  value: s.status?.doNotDisturb ?? false,
                  label: 'مزاحم نشو',
                  onChanged: s.status == null ? null : (v) => s.setDoNotDisturb(v),
                ),
              ),
            ],
          ),
        ),
        step(
          Group(
            sheet: true,
            children: [
              GRow(
                dense: true,
                leading: _Label(CupertinoIcons.question, t.purple, 'راهنما'),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('هر صفحه و رنگ‌ها', style: Type.body(t, size: 15, c: t.label2)),
                    const SizedBox(width: 6),
                    AnimatedScale(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutBack,
                      scale: read.isEmpty ? 1 : 0,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: t.accent, shape: BoxShape.circle),
                      ),
                    ),
                  ],
                ),
                chevron: true,
                onTap: () => go(const GuidePage()),
              ),
            ],
          ),
        ),
        step(
          Group(
            sheet: true,
            children: [
              GRow(
                dense: true,
                leading: _Label(CupertinoIcons.paintbrush_fill, t.accent, 'ظاهر'),
                trailing: Text(skinById(prefs.skin).name, style: Type.body(t, size: 15, c: t.label2)),
                chevron: true,
                onTap: () => go(const AppearancePage()),
              ),
              GRow(
                dense: true,
                leading: _Label(CupertinoIcons.gear, t.gray, 'تنظیمات'),
                chevron: true,
                onTap: () => go(const SettingsPage()),
              ),
              GRow(
                dense: true,
                leading: _Label(CupertinoIcons.lab_flask, t.purple, 'آزمایشی'),
                trailing: Text(on == 0 ? 'همه خاموش' : '${fa(on)} روشن', style: Type.body(t, size: 15, c: t.label2)),
                chevron: true,
                onTap: () => go(const ExperimentsPage()),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Under «مزاحم نشو»: what the dot says now, and why.
String _presenceNote(Store s) {
  if (s.status?.doNotDisturb == true) return 'یادآوری‌های شناور نمی‌آیند.';
  if (s.deviceQuiet) return 'مزاحم نشوی گوشی روشن است.';
  return switch (s.presence) {
    Presence.online => 'به سامانه وصلی.',
    _ => 'به سامانه وصل نیستی؛ فقط از شبکه‌ی اداره جواب می‌دهد.',
  };
}

class _Label extends StatelessWidget {
  const _Label(this.icon, this.color, this.text);
  final IconData icon;
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
        child: Icon(icon, size: 17, color: const Color(0xFFFFFFFF)),
      ),
      const SizedBox(width: 12),
      Text(text),
    ],
  );
}
