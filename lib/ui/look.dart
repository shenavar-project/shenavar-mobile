/// «ظاهر» (asked 1405/09/17: "add themes and settings and all the configuration we had in the
/// desktop app"): the desktop's Settings → ظاهر on the phone. «تم» (خودکار، روشن، تیره), «سبک»
/// (the desktop's skins, `theme/skins.dart`), «ابزارک‌ها با سبک» (the home-screen widgets in the
/// skin, `theme/widget_scenes.dart`) and «پس‌زمینه‌ی متحرک». Kept on this phone only and
/// applied at once, as the desktop keeps them in its window's storage; the page itself is the
/// preview, since it is drawn in the skin it picks.
library;

import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';

import '../state/prefs.dart';
import '../theme/app_icons.dart';
import '../theme/glass.dart' show Pressable;
import '../theme/skins.dart';
import '../theme/tokens.dart';
import 'brand.dart' show Mark;
import 'forms.dart';
import 'widgets.dart';

class AppearancePage extends StatefulWidget {
  const AppearancePage({super.key});
  @override
  State<AppearancePage> createState() => _AppearancePageState();
}

class _AppearancePageState extends State<AppearancePage> {
  @override
  void dispose() {
    // The skin may have changed the icon: set once, as the page closes (iOS confirms each change).
    AppIcons.apply();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = PrefsScope.of(context);
    final moving = skinById(prefs.skin).moves;
    return SubPage(
      title: 'ظاهر',
      children: [
        Section(
          cap: 'تم',
          foot: 'خودکار یعنی همان روشن یا تیره‌ای که گوشی دارد.',
          child: Group(
            children: [
              SegRow<String>(
                value: prefs.theme,
                choices: const {'auto': 'خودکار', 'light': 'روشن', 'dark': 'تیره'},
                onChanged: (v) => prefs.theme = v,
              ),
            ],
          ),
        ),
        Section(
          cap: 'سبک',
          foot: 'رنگ وضعیت‌ها (تأیید سبز، در انتظار زرد، کسری نارنجی…) با سبک عوض نمی‌شود.',
          child: _SkinGrid(selected: prefs.skin, onPick: (id) => prefs.skin = id),
        ),
        Section(
          cap: 'آیکون برنامه',
          child: const Group(children: [IconRow()]),
        ),
        Section(
          child: Group(
            children: [
              SwitchRow(
                label: 'ابزارک‌ها با سبک',
                note: 'ابزارک‌های صفحه‌ی اصلی هم منظره و رنگ‌های سبک را می‌گیرند؛ با سبک اصلی ساده می‌مانند.',
                value: prefs.widgetSkin,
                onChanged: (v) => prefs.widgetSkin = v,
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: moving
              ? Section(
                  child: Group(
                    children: [
                      SwitchRow(
                        label: 'پس‌زمینه‌ی متحرک',
                        note: 'خاموش که باشد، برف و برگ و ستاره‌ها همان‌جا که هستند می‌ایستند.',
                        value: prefs.motion,
                        onChanged: (v) => prefs.motion = v,
                      ),
                    ],
                  ),
                )
              : const SizedBox(width: double.infinity),
        ),
      ],
    );
  }
}

/// The name of an icon choice (`app_icons.dart`'s `iconChoices`).
String iconName(String id) => switch (id) {
  'skin' => 'هم‌رنگ سبک',
  'default' => 'اصلی',
  _ => skinById(id).name,
};

/// «آیکون برنامه»'s row (in Settings and in «ظاهر»): the icon set now, its name, and the picker behind it.
class IconRow extends StatelessWidget {
  const IconRow({super.key});

  @override
  Widget build(BuildContext context) {
    final prefs = PrefsScope.of(context);
    final t = Tokens.of(context);
    final want = wantedIcon(prefs);
    return GRow(
      leading: Row(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 420),
            switchInCurve: Curves.easeOutBack,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, a) => ScaleTransition(
              scale: Tween(begin: .6, end: 1.0).animate(a),
              child: FadeTransition(opacity: a, child: child),
            ),
            child: Mark.icon(want, key: ValueKey(want), size: 30, shadow: false),
          ),
          const SizedBox(width: 12),
          const Flexible(child: Text('آیکون برنامه')),
        ],
      ),
      trailing: Text(prefs.appIcon == 'skin' ? 'هم‌رنگ سبک' : iconName(want), style: Type.body(t, c: t.label2)),
      chevron: true,
      onTap: () => push(context, const AppIconPage()),
    );
  }
}

/// «آیکون برنامه» (asked 1405/09/21: "add icon selection in the settings too, also add icons for all
/// themes, for xmas, add Santa Claus hat too"): every icon, three a row, the one set ringed in the accent.
/// A pick is set at once (iOS confirms it with its own message; Android changes it as the app leaves the
/// screen). «هم‌رنگ سبک» follows the skin: then a new skin changes the icon when «ظاهر» closes.
class AppIconPage extends StatefulWidget {
  const AppIconPage({super.key});
  @override
  State<AppIconPage> createState() => _AppIconPageState();
}

class _AppIconPageState extends State<AppIconPage> {
  late final Future<bool> _supported = AppIcons.supported();

  void _pick(Prefs prefs, String id) {
    if (prefs.appIcon == id) return;
    HapticFeedback.selectionClick();
    prefs.appIcon = id;
    AppIcons.apply();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = PrefsScope.of(context);
    return FutureBuilder<bool>(
      future: _supported,
      builder: (context, snap) {
        final supported = snap.data ?? false;
        return SubPage(
          title: 'آیکون برنامه',
          children: [
            Section(
              foot: !snap.hasData
                  ? null
                  : !supported
                  ? 'این گوشی عوض کردن آیکون را پشتیبانی نمی‌کند (اندروید ۸ به بعد).'
                  : Platform.isIOS
                  ? 'آیکون همان لحظه عوض می‌شود و iOS یک پیام کوتاه نشان می‌دهد. «هم‌رنگ سبک» با سبک عوض می‌شود، وقتی «ظاهر» را ببندی.'
                  : 'آیکون وقتی از برنامه بیرون بروی عوض می‌شود. اگر از صفحه‌ی اصلی گوشی رفت، از فهرست برنامه‌ها دوباره بگذارش.',
              child: _IconGrid(
                selected: prefs.appIcon,
                skin: prefs.skin,
                enabled: supported,
                onPick: (id) => _pick(prefs, id),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _IconGrid extends StatelessWidget {
  const _IconGrid({required this.selected, required this.skin, required this.enabled, required this.onPick});
  final String selected, skin;
  final bool enabled;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 12.0;
      final w = (c.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (i, id) in iconChoices.indexed)
            SizedBox(
              width: w,
              child: Entrance(
                index: i ~/ 3,
                child: _IconTile(
                  id: id,
                  shows: id == 'skin' ? (skinIcons.containsKey(skin) ? skin : 'default') : id,
                  on: id == selected,
                  enabled: enabled,
                  onTap: () => onPick(id),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _IconTile extends StatelessWidget {
  const _IconTile({
    required this.id,
    required this.shows,
    required this.on,
    required this.enabled,
    required this.onTap,
  });
  final String id, shows;
  final bool on, enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Pressable(
      onTap: enabled ? onTap : null,
      semantics: '${iconName(id)}${on ? '، انتخاب‌شده' : ''}',
      scale: .92,
      haptic: false,
      builder: (context, p) => AnimatedOpacity(
        duration: const Duration(milliseconds: 260),
        opacity: enabled ? 1 : .45,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
          decoration: BoxDecoration(
            color: Color.lerp(t.cell, t.fill2, p),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: on ? t.accent : const Color(0x00000000), width: 2),
          ),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  // The one picked gives a small bounce.
                  TweenAnimationBuilder<double>(
                    key: ValueKey(on),
                    tween: Tween(begin: on ? .82 : 1, end: 1),
                    duration: const Duration(milliseconds: 520),
                    curve: Curves.elasticOut,
                    builder: (context, v, child) => Transform.scale(scale: v, child: child),
                    child: Mark.icon(shows, size: 60, shadow: on),
                  ),
                  // «هم‌رنگ سبک»: a brush on the skin's icon.
                  if (id == 'skin')
                    PositionedDirectional(
                      bottom: -4,
                      start: -4,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: t.cell, width: 2),
                        ),
                        child: const Icon(CupertinoIcons.paintbrush_fill, size: 12, color: Color(0xFFFFFFFF)),
                      ),
                    ),
                  PositionedDirectional(
                    top: -6,
                    end: -6,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 320),
                      curve: on ? Curves.easeOutBack : Curves.easeInCubic,
                      scale: on ? 1 : 0,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: t.accent,
                          shape: BoxShape.circle,
                          border: Border.all(color: t.cell, width: 2),
                        ),
                        child: const Icon(CupertinoIcons.checkmark, size: 12, color: Color(0xFFFFFFFF)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                iconName(id),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Type.body(t, size: 13, w: on ? FontWeight.w700 : FontWeight.w500, c: on ? t.tint : t.label),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The skins two by two, each a small picture of itself in the current light or dark.
class _SkinGrid extends StatelessWidget {
  const _SkinGrid({required this.selected, required this.onPick});
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const gap = 12.0;
      final w = (c.maxWidth - gap) / 2;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final (i, s) in skins.indexed)
            SizedBox(
              width: w,
              child: Entrance(
                index: i ~/ 2,
                child: _SkinTile(skin: s, on: s.id == selected, onTap: () => onPick(s.id)),
              ),
            ),
        ],
      );
    },
  );
}

class _SkinTile extends StatelessWidget {
  const _SkinTile({required this.skin, required this.on, required this.onTap});
  final Skin skin;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    final s = skinTokens(skin.id, t.dark);
    return Pressable(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      semantics: '${skin.name}${on ? '، انتخاب‌شده' : ''}',
      scale: .96,
      builder: (context, p) => AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: t.cell,
          borderRadius: BorderRadius.circular(t.r(20)),
          border: Border.all(color: on ? t.accent : t.sep, width: on ? 2 : .5),
          boxShadow: on ? [BoxShadow(color: t.accent.withValues(alpha: .25), blurRadius: 14)] : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The skin's page, a cell on it, its accent as a button.
            Container(
              height: 78,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(s.r(14)),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [s.glows.isEmpty ? s.bg : Color.alphaBlend(s.glows.first.color, s.bg), s.bg],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 10,
                    right: 10,
                    left: 10,
                    child: Container(
                      height: 24,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      decoration: BoxDecoration(color: s.cell, borderRadius: BorderRadius.circular(s.r(8))),
                      child: Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 5,
                              decoration: BoxDecoration(
                                color: s.label.withValues(alpha: .7),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                          const SizedBox(width: 18),
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: s.green, shape: BoxShape.circle),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    right: 10,
                    child: Container(
                      width: 52,
                      height: 20,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: s.button, borderRadius: BorderRadius.circular(s.r(10))),
                      child: Container(
                        width: 24,
                        height: 4,
                        decoration: BoxDecoration(color: s.onButton, borderRadius: BorderRadius.circular(2)),
                      ),
                    ),
                  ),
                  if (skin.moves)
                    Positioned(
                      bottom: 9,
                      left: 9,
                      child: Icon(_moveIcon(skin.fx), size: 18, color: s.label.withValues(alpha: .75)),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    skin.name,
                    style: Type.body(t, size: 15, w: FontWeight.w700),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                AnimatedScale(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutBack,
                  scale: on ? 1 : 0,
                  child: Icon(CupertinoIcons.checkmark_circle_fill, size: 20, color: t.accent),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              skin.note,
              style: Type.body(t, size: 12, c: t.label2).copyWith(height: 1.45),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  static IconData _moveIcon(Fx fx) => switch (fx) {
    Fx.snow => CupertinoIcons.snow,
    Fx.leaves => CupertinoIcons.leaf_arrow_circlepath,
    Fx.xmas => CupertinoIcons.lightbulb_fill,
    Fx.sparkle => CupertinoIcons.sparkles,
    Fx.hearts => CupertinoIcons.heart_fill,
    Fx.none => CupertinoIcons.circle,
  };
}
