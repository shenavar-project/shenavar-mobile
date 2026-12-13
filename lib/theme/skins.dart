/// The desktop's skins («سبک», `ui/src/app.rs::SKINS`, colors from `ui/style.css`) on the phone
/// (asked 1405/09/17: "add themes and settings and all the configuration we had in the desktop
/// app, same here"). Colors and shapes only: the status colors never change with a skin (the hard
/// rule), only the page, the surfaces, the labels and the accent; no asset, logo or font of a game
/// or a brand. Five of them move (the desktop's `season::MOVING_SKINS`): falling snow, falling
/// leaves, Christmas lights, pink sparkles, chrome hearts; the motion switch stops them where they
/// are, as the desktop's does, and so does the phone's reduced motion.
library;

import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/scheduler.dart';

import 'tokens.dart';

/// What moves behind a skin's pages.
enum Fx { none, snow, leaves, xmas, sparkle, hearts }

/// A soft glow on the page, as the CSS `radial-gradient(rx% ry% at cx% cy%, color, transparent stop%)`
/// or, with [linear], `linear-gradient(180deg, color, transparent stop%)`.
class Glow {
  const Glow(this.cx, this.cy, this.rx, this.ry, this.color, this.stop) : linear = false;
  const Glow.top(this.color, this.stop) : cx = 0, cy = 0, rx = 0, ry = 0, linear = true;
  final double cx, cy, rx, ry, stop;
  final Color color;
  final bool linear;
}

/// One mode of a skin: the page, the cells on it, the text and the accent. What isn't given is
/// mixed from these, as the desktop's `color-mix` lines do.
class Palette {
  const Palette({
    required this.page,
    required this.cell,
    required this.label,
    required this.accent,
    this.label2,
    this.label3,
    this.glass,
    this.glassBorder,
    this.glows = const [],
  });
  final Color page, cell, label, accent;
  final Color? label2, label3, glass, glassBorder;
  final List<Glow> glows;
}

class Skin {
  const Skin(this.id, this.name, this.note, {this.light, this.dark, this.tint, this.fx = Fx.none, this.round = 1});

  /// The desktop's `data-skin` value, kept in the phone's preferences.
  final String id;
  final String name, note;

  /// Null: the default glass (with [tint], if given, as its accent).
  final Palette? light, dark;

  /// The simple color skins: the default look in this accent, light and dark, the page and the
  /// glass a little tinted with it.
  final (Color, Color)? tint;
  final Fx fx;

  /// How round the corners are (1 = the artboards; 0 = square, the old Windows).
  final double round;

  bool get moves => fx != Fx.none;
}

const _w = Color(0xFFFFFFFF);

/// In the desktop's order. Their names and notes are the desktop's own.
const skins = <Skin>[
  Skin('default', 'پیش‌فرض', 'شیشه‌ای، روشن یا تیره؛ همان که همیشه بود'),
  Skin(
    'lotus',
    'نیلوفری',
    'همان ظاهر پیش‌فرض، در نیلوفری؛ روزش صورتی و شبش روشن‌تر',
    tint: (Color(0xFFC93A78), Color(0xFFE0508F)),
  ),
  Skin(
    'violet',
    'بنفش',
    'همان ظاهر پیش‌فرض، در بنفش؛ روزش بنفش و شبش روشن‌تر',
    tint: (Color(0xFF6C4EF2), Color(0xFF8A6CFF)),
  ),
  Skin('green', 'سبز ساده', 'همان ظاهر پیش‌فرض، در سبز؛ آرام و ساده', tint: (Color(0xFF0B8457), Color(0xFF11A06B))),
  Skin(
    'spring',
    'بهار',
    'سبز تازه و شکوفه صورتی؛ شب‌هایش جنگلی',
    light: Palette(
      page: Color(0xFFE3F3D6),
      cell: Color(0xFFFBFFF6),
      label: Color(0xFF1F3A24),
      accent: Color(0xFF34A853),
      glows: [Glow(.92, 0, .55, .38, Color(0x61FFB2D2), .7), Glow(0, 1, .6, .46, Color(0x578CD678), .7)],
    ),
    dark: Palette(
      page: Color(0xFF0A120C),
      cell: Color(0xFF0F1A12),
      label: Color(0xFFE6F4E6),
      accent: Color(0xFF7DDC8A),
      glows: [Glow(.92, 0, .55, .38, Color(0x29FF96C3), .7), Glow(0, 1, .6, .46, Color(0x335ABE6E), .7)],
    ),
  ),
  Skin(
    'summer',
    'تابستان',
    'آسمان روشن، شن گرم و نارنجی خورشید؛ شب‌هایش دریایی',
    light: Palette(
      page: Color(0xFFFFECCB),
      cell: Color(0xFFFFFAF0),
      label: Color(0xFF3A2A0C),
      accent: Color(0xFFF08000),
      glows: [Glow.top(Color(0x6B78CDFF), .46), Glow(.5, 1.12, .7, .4, Color(0x80FFC45A), .72)],
    ),
    dark: Palette(
      page: Color(0xFF08141B),
      cell: Color(0xFF0E1D26),
      label: Color(0xFFFFF1D6),
      accent: Color(0xFFFFB347),
      glows: [Glow(.5, 1.18, .7, .36, Color(0x4DFF963C), .72), Glow.top(Color(0x290096AA), .5)],
    ),
  ),
  Skin(
    'fall',
    'پاییز',
    'کرم و مسی، با برگ‌هایی که می‌ریزند؛ شب‌هایش قهوه‌ای',
    fx: Fx.leaves,
    light: Palette(
      page: Color(0xFFF7DFC4),
      cell: Color(0xFFFFF8EF),
      label: Color(0xFF3B2412),
      accent: Color(0xFFC0531A),
      glows: [Glow(1, 0, .5, .36, Color(0x4DE67828), .7), Glow(0, 1, .56, .42, Color(0x33BE461E), .7)],
    ),
    dark: Palette(
      page: Color(0xFF120B08),
      cell: Color(0xFF1B120D),
      label: Color(0xFFF6E3D0),
      accent: Color(0xFFFF9A4D),
      glows: [Glow(1, 0, .5, .36, Color(0x33E66E28), .7), Glow(0, 1, .56, .42, Color(0x38AA3C1E), .7)],
    ),
  ),
  Skin(
    'winter',
    'زمستان',
    'یخی و روشن، با برفی که می‌بارد؛ شب‌هایش آبی سرد',
    fx: Fx.snow,
    light: Palette(
      page: Color(0xFFDBE9F8),
      cell: Color(0xFFF6FAFF),
      label: Color(0xFF14304F),
      accent: Color(0xFF2878D0),
      glows: [Glow.top(Color(0x80AAD0F5), .6)],
    ),
    dark: Palette(
      page: Color(0xFF080E1A),
      cell: Color(0xFF0D1525),
      label: Color(0xFFE3F0FF),
      accent: Color(0xFF7CC4FF),
      glows: [Glow.top(Color(0x383C6EBE), .6)],
    ),
  ),
  Skin(
    'xmas',
    'کریسمس',
    'قرمز و سبز کاج، با برف و چراغ‌های رنگی؛ شب‌هایش سبز تیره',
    fx: Fx.xmas,
    light: Palette(
      page: Color(0xFFF6E2DD),
      cell: Color(0xFFFFFAF5),
      label: Color(0xFF2B1B17),
      accent: Color(0xFFC0332B),
      glows: [Glow(0, 0, .5, .36, Color(0x3D1E824B), .7), Glow(1, 1, .56, .42, Color(0x2EC0332B), .7)],
    ),
    dark: Palette(
      page: Color(0xFF07110C),
      cell: Color(0xFF0C1A14),
      label: Color(0xFFF7EFE6),
      accent: Color(0xFFFF7A6B),
      glows: [Glow(0, 0, .5, .36, Color(0x3828A55F), .7), Glow(1, 1, .56, .42, Color(0x2EE13E34), .7)],
    ),
  ),
  Skin(
    'love',
    'عشق',
    'صورتی و سرخ گرم، با حال‌وهوای عاشقانه؛ شب‌هایش شرابی',
    light: Palette(
      page: Color(0xFFFFE9F0),
      cell: Color(0xFFFFF5F8),
      label: Color(0xFF3A1020),
      label2: Color(0xD65A1E37),
      label3: Color(0xAD5A1E37),
      accent: Color(0xFFE6457A),
      glass: Color(0xB8FFF6FA),
      glassBorder: Color(0x80FFB4D2),
      glows: [Glow(.9, 0, .6, .4, Color(0x47FF8CB4), .7)],
    ),
    dark: Palette(
      page: Color(0xFF1A0B12),
      cell: Color(0xFF241018),
      label: Color(0xFFFFF0F4),
      label2: Color(0xCCFFE1EB),
      label3: Color(0x94FFD2E1),
      accent: Color(0xFFFF6FA1),
      glass: Color(0xBD341824),
      glassBorder: Color(0x1AFFFFFF),
      glows: [Glow(.9, 0, .6, .4, Color(0x2EFF5A8C), .7)],
    ),
  ),
  Skin(
    'sparkle',
    'پینک اسپارکل',
    'صورتی درخشان با ستاره‌هایی که می‌درخشند؛ شب‌هایش بنفش تیره',
    fx: Fx.sparkle,
    light: Palette(
      page: Color(0xFFFFE1F0),
      cell: Color(0xFFFFF4FA),
      label: Color(0xFF4A1330),
      label2: Color(0xD65A1E3C),
      label3: Color(0xAD5A1E3C),
      accent: Color(0xFFE03C86),
      glass: Color(0xBDFFF6FB),
      glassBorder: Color(0x80FFAAD2),
      glows: [Glow(.15, 0, .6, .4, Color(0x47FF78B9), .7), Glow(.9, 1, .6, .4, Color(0x33C864FF), .7)],
    ),
    dark: Palette(
      page: Color(0xFF170A15),
      cell: Color(0xFF221020),
      label: Color(0xFFFFEAF4),
      label2: Color(0xCCFFE1F0),
      label3: Color(0x94FFCDE6),
      accent: Color(0xFFFF7AB8),
      glass: Color(0xBD301428),
      glassBorder: Color(0x1AFFFFFF),
      glows: [Glow(.15, 0, .6, .4, Color(0x33FF50AA), .7), Glow(.9, 1, .6, .4, Color(0x2E8C46FF), .7)],
    ),
  ),
  Skin(
    'chromehearts',
    'کروم هارتز',
    'سیاه و نقره‌ای کرومی، با کنتراست تند؛ روزش روشن و فلزی',
    fx: Fx.hearts,
    light: Palette(
      page: Color(0xFFE2E3E7),
      cell: Color(0xFFF4F4F6),
      label: Color(0xFF111114),
      label2: Color(0xDB1C1C20),
      label3: Color(0xAD1C1C20),
      accent: Color(0xFF23242A),
      glass: Color(0xC2F6F6F8),
      glassBorder: Color(0x24000000),
      glows: [Glow.top(Color(0x66FFFFFF), .35), Glow(.5, 1.1, .8, .4, Color(0x26000000), .7)],
    ),
    dark: Palette(
      page: Color(0xFF060607),
      cell: Color(0xFF0D0D0F),
      label: Color(0xFFF2F2F4),
      label2: Color(0xCCEEEEF2),
      label3: Color(0x94E0E0E6),
      accent: Color(0xFFB9BEC8),
      glass: Color(0xC716161A),
      glassBorder: Color(0x21FFFFFF),
      glows: [Glow.top(Color(0x1FFFFFFF), .35)],
    ),
  ),
  Skin(
    'gta6',
    'غروب شهر',
    'به سبک GTA VI: شب بنفش با درخشش گرم غروب؛ روزش پاستلی',
    light: Palette(
      page: Color(0xFFFFE6EE),
      cell: Color(0xFFFFF7F3),
      label: Color(0xFF2A1A3C),
      label2: Color(0xD63C2852),
      label3: Color(0xB83C2852),
      accent: Color(0xFFE63E8C),
      glass: Color(0xCCFFF4F8),
      glassBorder: Color(0x1F5A3282),
      glows: [Glow.top(Color(0x4DB48CFF), .4), Glow(.5, 1.1, .8, .45, Color(0x66FFA060), .72)],
    ),
    dark: Palette(
      page: Color(0xFF100A1F),
      cell: Color(0xFF17102A),
      label: Color(0xFFF6EEFA),
      label2: Color(0xC7ECDEF5),
      label3: Color(0x8CDCC8EB),
      accent: Color(0xFFFF5FA2),
      glass: Color(0xB822163E),
      glassBorder: Color(0x1AFFFFFF),
      glows: [Glow(.5, 1.1, .85, .5, Color(0x59FF7A3C), .72), Glow(.5, 1.0, .6, .3, Color(0x40FF4FA0), .7)],
    ),
  ),
  Skin(
    'win98',
    'ویندوز ۹۸',
    'خاکستری برجسته و میز کار فیروزه‌ای؛ تیره‌اش طرح «کنتراست بالا»',
    round: 0,
    light: Palette(
      page: Color(0xFFC0C0C0),
      cell: Color(0xFFFFFFFF),
      label: Color(0xFF000000),
      label2: Color(0xFF1C1C1C),
      label3: Color(0xFF5A5A5A),
      accent: Color(0xFF000080),
      glass: Color(0xFFC0C0C0),
      glassBorder: Color(0xFF404040),
      glows: [Glow.top(Color(0x59008080), .22)],
    ),
    dark: Palette(
      page: Color(0xFF000000),
      cell: Color(0xFF101010),
      label: Color(0xFFFFFFFF),
      label2: Color(0xFFE8E8E8),
      label3: Color(0xFFA9A9A9),
      accent: Color(0xFFFFD400),
      glass: Color(0xFF101010),
      glassBorder: Color(0xFFC0C0C0),
    ),
  ),
  Skin(
    'winxp',
    'ویندوز XP',
    'قالب Luna با نوار عنوان آبی و دکمه سبز «شروع»؛ تیره‌اش Royale Noir',
    round: .45,
    light: Palette(
      page: Color(0xFFECE9D8),
      cell: Color(0xFFFFFFFF),
      label: Color(0xFF000000),
      label2: Color(0xFF1C2A44),
      label3: Color(0xFF5B6B86),
      accent: Color(0xFF245EDB),
      glass: Color(0xFFECE9D8),
      glassBorder: Color(0xFFACA899),
      glows: [Glow.top(Color(0x593A7BD5), .26)],
    ),
    dark: Palette(
      page: Color(0xFF0C0C10),
      cell: Color(0xFF2B2B2E),
      label: Color(0xFFF2F2F2),
      label2: Color(0xFFD6D6DA),
      label3: Color(0xFF9B9BA3),
      accent: Color(0xFF5AA0FF),
      glass: Color(0xFF2B2B2E),
      glassBorder: Color(0xFF55555C),
    ),
  ),
  Skin(
    'win7',
    'ویندوز ۷',
    'شیشه Aero با دکمه‌های براق؛ تیره‌اش شیشه دودی',
    round: .6,
    light: Palette(
      page: Color(0xFFDCE9F7),
      cell: Color(0xFFFFFFFF),
      label: Color(0xFF1B1B1B),
      label2: Color(0xFF333333),
      label3: Color(0xFF6A6A6A),
      accent: Color(0xFF2A74C9),
      glass: Color(0x99B9D1EA),
      glassBorder: Color(0xB3FFFFFF),
      glows: [Glow.top(Color(0x661F6FC4), .4), Glow(.85, .1, .5, .3, Color(0x4DFFFFFF), .7)],
    ),
    dark: Palette(
      page: Color(0xFF0B1624),
      cell: Color(0xFF1D222A),
      label: Color(0xFFEEF2F7),
      label2: Color(0xFFCFD6E0),
      label3: Color(0xFF8F99A8),
      accent: Color(0xFF5AA8FF),
      glass: Color(0xB31E2838),
      glassBorder: Color(0x2EFFFFFF),
      glows: [Glow.top(Color(0x401F6FC4), .4)],
    ),
  ),
  Skin(
    'terminal',
    'ترمینال',
    'حروف سبز فسفری روی صفحه سیاه؛ روزش کاغذ چاپگر نقطه‌ای',
    round: .15,
    light: Palette(
      page: Color(0xFFE2DCC4),
      cell: Color(0xFFF1ECDA),
      label: Color(0xFF14502A),
      label2: Color(0xFF1D6B38),
      label3: Color(0xFF3C7650),
      accent: Color(0xFF1D7A3A),
      glass: Color(0xEBF1ECDA),
      glassBorder: Color(0xFFB9C9A8),
    ),
    dark: Palette(
      page: Color(0xFF000000),
      cell: Color(0xFF040A05),
      label: Color(0xFF3DFF7A),
      label2: Color(0xFF2ED166),
      label3: Color(0xFF1F9A4B),
      accent: Color(0xFF3DFF7A),
      glass: Color(0xE6040C06),
      glassBorder: Color(0xFF1C7A40),
      glows: [Glow.top(Color(0x143DFF7A), .5)],
    ),
  ),
];

Skin skinById(String? id) => skins.firstWhere((s) => s.id == id, orElse: () => skins.first);

final _cache = <(String, bool), Tokens>{};

/// The tokens of a skin in one mode, made once.
Tokens skinTokens(String id, bool dark) => _cache.putIfAbsent((id, dark), () => _make(skinById(id), dark));

Tokens _make(Skin s, bool dark) {
  final base = dark ? Tokens.darkTheme : Tokens.light;
  final tint = s.tint;
  if (tint != null) {
    final accent = dark ? tint.$2 : tint.$1;
    return base.copyWith(
      skin: s.id,
      bg: Color.lerp(base.bg, accent, dark ? .07 : .05),
      glass: Color.lerp(base.glass, accent.withValues(alpha: base.glass.a), dark ? .08 : .05),
      sheet: Color.lerp(base.sheet, accent.withValues(alpha: base.sheet.a), .04),
      accent: accent,
      tint: dark ? Color.lerp(accent, _w, .12) : Color.lerp(accent, const Color(0xFF000000), .08),
      button: accent,
      onButton: _onColor(accent),
    );
  }
  final p = dark ? s.dark : s.light;
  if (p == null) return base.copyWith(skin: s.id);
  final l = p.label;
  Color mix(double o) => l.withValues(alpha: o * l.a);
  final button = dark ? p.accent : Color.lerp(p.accent, const Color(0xFF000000), .04)!;
  return base.copyWith(
    skin: s.id,
    bg: p.page,
    cell: p.cell,
    label: l,
    label2: p.label2 ?? mix(.84),
    label3: p.label3 ?? mix(.70),
    sep: mix(.13),
    fill: mix(.11),
    fill2: mix(.07),
    glass: p.glass ?? p.cell.withValues(alpha: .76),
    glassBorder: p.glassBorder ?? (dark ? mix(.12) : Color.lerp(p.cell, _w, .5)!.withValues(alpha: .85)),
    hi: dark ? base.hi : Color.lerp(p.cell, _w, .7)!.withValues(alpha: .95),
    sheet: Color.lerp(p.page, p.cell, .6)!.withValues(alpha: .9),
    sheetCell: dark ? mix(.08) : Color.lerp(p.cell, _w, .4)!.withValues(alpha: .94),
    accent: p.accent,
    tint: dark ? Color.lerp(p.accent, _w, .06) : Color.lerp(p.accent, const Color(0xFF000000), .1),
    button: button,
    onButton: _onColor(button),
    glows: p.glows,
    fx: s.fx,
    round: s.round,
  );
}

/// White on a dark accent, near-black on a light one (Win98's high-contrast yellow, the
/// terminal's green, chrome).
Color _onColor(Color c) => c.computeLuminance() > .45 ? const Color(0xFF111114) : _w;

/// The skin and its motion, for [Tokens.of] and the page backdrops. Changes only when they do, so
/// other preferences don't redraw every widget.
class LookScope extends InheritedWidget {
  const LookScope({super.key, required this.skin, required this.motion, required super.child});
  final String skin;
  final bool motion;

  static LookScope? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<LookScope>();

  @override
  bool updateShouldNotify(LookScope old) => old.skin != skin || old.motion != motion;
}

/// A page's background in the skin: its color, its glows, and what moves on it. Behind the
/// content, never taking a touch.
class Backdrop extends StatelessWidget {
  const Backdrop({super.key, this.child, this.fx = true});
  final Widget? child;

  /// False where the page is busy with its own motion (the login's drift, the scanner).
  final bool fx;

  @override
  Widget build(BuildContext context) {
    final t = Tokens.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(duration: const Duration(milliseconds: 360), color: t.bg),
        if (t.glows.isNotEmpty) IgnorePointer(child: CustomPaint(painter: _Glows(t.glows))),
        if (fx && t.fx != Fx.none)
          IgnorePointer(
            child: SkinFx(kind: t.fx, dark: t.dark),
          ),
        ?child,
      ],
    );
  }
}

class _Glows extends CustomPainter {
  _Glows(this.glows);
  final List<Glow> glows;

  @override
  void paint(Canvas canvas, Size size) {
    for (final g in glows) {
      final clear = g.color.withValues(alpha: 0);
      if (g.linear) {
        canvas.drawRect(
          Offset.zero & size,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [g.color, clear],
              stops: [0, g.stop],
            ).createShader(Offset.zero & size),
        );
        continue;
      }
      // An ellipse rx × ry of the page's width and height, centered at (cx, cy) of it.
      canvas.save();
      canvas.translate(g.cx * size.width, g.cy * size.height);
      canvas.scale(g.rx * size.width, g.ry * size.height);
      canvas.drawCircle(
        Offset.zero,
        1,
        Paint()
          ..shader = RadialGradient(
            colors: [g.color, clear],
            stops: [0, g.stop],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: 1)),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_Glows o) => !identical(o.glows, glows);
}

/// The moving layer: one ticker, about 30 frames a second (a background needn't run at the
/// screen's rate, and the glass above it redraws with each). Off, or with reduced motion, the
/// pieces rest where a moment of their fall left them.
class SkinFx extends StatefulWidget {
  const SkinFx({super.key, required this.kind, required this.dark});
  final Fx kind;
  final bool dark;

  @override
  State<SkinFx> createState() => _SkinFxState();
}

class _SkinFxState extends State<SkinFx> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(4.2);
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;
  double _base = 4.2;

  void _tick(Duration d) {
    if (d - _last < const Duration(milliseconds: 32)) return;
    _last = d;
    _time.value = _base + d.inMicroseconds / 1e6;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context) || !(LookScope.maybeOf(context)?.motion ?? true);
    if (still && _ticker.isActive) {
      _ticker.stop();
      _base = _time.value;
    } else if (!still && !_ticker.isActive) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _FxPainter(widget.kind, widget.dark, _time), size: Size.infinite),
  );
}

/// The pieces, the same every time (seeded), placed by fractions of the page.
class _Piece {
  _Piece(math.Random r)
    : x = r.nextDouble(),
      y = r.nextDouble(),
      speed = .025 + r.nextDouble() * .045,
      size = r.nextDouble(),
      sway = 6 + r.nextDouble() * 16,
      phase = r.nextDouble() * math.pi * 2,
      spin = (r.nextBool() ? 1 : -1) * (.4 + r.nextDouble() * 1.2),
      hue = r.nextInt(5),
      shape = r.nextInt(3);
  final double x, y, speed, size, sway, phase, spin;
  final int hue, shape;
}

final _pieces = {for (final k in Fx.values) k: List.generate(28, (i) => _Piece(math.Random(k.index * 97 + i)))};

class _FxPainter extends CustomPainter {
  _FxPainter(this.kind, this.dark, this.time) : super(repaint: time);
  final Fx kind;
  final bool dark;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    switch (kind) {
      case Fx.none:
        return;
      case Fx.snow:
        _snow(canvas, size, t, 26);
      case Fx.leaves:
        _leaves(canvas, size, t);
      case Fx.xmas:
        _snow(canvas, size, t, 18);
        _lights(canvas, size, t);
      case Fx.sparkle:
        _sparkles(canvas, size, t);
      case Fx.hearts:
        _hearts(canvas, size, t);
    }
  }

  /// Where a falling piece is now: down the page and back to the top, swaying.
  Offset _fall(_Piece p, Size size, double t, {double rate = 1}) {
    final y = ((p.y + t * p.speed * rate) % 1.12) - .06;
    final x = p.x * size.width + math.sin(t * .7 + p.phase) * p.sway;
    return Offset(x, y * size.height);
  }

  void _snow(Canvas canvas, Size size, double t, int n) {
    final fill = Paint()..color = _w.withValues(alpha: dark ? .78 : .95);
    // On the light pages white needs an edge (the desktop's ring), at night a soft glow.
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = dark ? const Color(0x8CBEE1FF) : const Color(0x735F87B4);
    for (final p in _pieces[Fx.snow]!.take(n)) {
      final at = _fall(p, size, t);
      final r = 1.6 + p.size * 2.4;
      canvas.drawCircle(at, r, fill);
      canvas.drawCircle(at, r, edge);
    }
  }

  static const _leafLight = [
    Color(0xFFC0531A),
    Color(0xFFD9822B),
    Color(0xFFB8860B),
    Color(0xFFA0401A),
    Color(0xFF8B5A2B),
  ];
  static const _leafDark = [
    Color(0xFFFF9A4D),
    Color(0xFFF08A2E),
    Color(0xFFE8B84A),
    Color(0xFFD9622F),
    Color(0xFFB8844A),
  ];

  void _leaves(Canvas canvas, Size size, double t) {
    final colors = dark ? _leafDark : _leafLight;
    for (final p in _pieces[Fx.leaves]!.take(15)) {
      final at = _fall(p, size, t, rate: .7);
      final s = 7 + p.size * 7;
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(t * p.spin + p.phase);
      // A leaf: two arcs meeting at the tips, and its midrib.
      final leaf = Path()
        ..moveTo(0, -s)
        ..quadraticBezierTo(s * (p.shape == 0 ? .9 : .7), 0, 0, s)
        ..quadraticBezierTo(-s * (p.shape == 0 ? .9 : .7), 0, 0, -s)
        ..close();
      canvas.drawPath(leaf, Paint()..color = colors[p.hue].withValues(alpha: .82));
      canvas.drawLine(
        Offset(0, -s * .8),
        Offset(0, s * 1.25),
        Paint()
          ..color = const Color(0x40000000)
          ..strokeWidth = 1,
      );
      canvas.restore();
    }
  }

  static const _bulbs = [Color(0xFFFF3B30), Color(0xFFFFCC00), Color(0xFF34C759), Color(0xFF0A84FF), Color(0xFFFF2D92)];

  void _lights(Canvas canvas, Size size, double t) {
    // Swags across the top, under the status bar: a wire sagging between hooks, bulbs on it.
    const swags = 4, perSwag = 6;
    final top = 28.0, sag = 20.0;
    final w = size.width / swags;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = dark ? const Color(0x66FFFFFF) : const Color(0x662B1B17);
    var i = 0;
    for (var k = 0; k < swags; k++) {
      final a = Offset(k * w, top), b = Offset((k + 1) * w, top), c = Offset((k + .5) * w, top + sag * 2);
      canvas.drawPath(
        Path()
          ..moveTo(a.dx, a.dy)
          ..quadraticBezierTo(c.dx, c.dy, b.dx, b.dy),
        wire,
      );
      for (var j = 1; j <= perSwag; j++) {
        final u = j / (perSwag + 1);
        final pos = Offset(
          (1 - u) * (1 - u) * a.dx + 2 * (1 - u) * u * c.dx + u * u * b.dx,
          (1 - u) * (1 - u) * a.dy + 2 * (1 - u) * u * c.dy + u * u * b.dy,
        );
        final glow = .55 + .45 * math.sin(t * 2.2 + i * 1.7);
        final color = _bulbs[i % _bulbs.length];
        canvas.drawCircle(
          pos + const Offset(0, 5),
          7,
          Paint()
            ..color = color.withValues(alpha: .28 * glow)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
        canvas.drawOval(
          Rect.fromCenter(center: pos + const Offset(0, 5), width: 6, height: 8.5),
          Paint()..color = Color.lerp(color.withValues(alpha: .55), color, glow)!,
        );
        i++;
      }
    }
  }

  void _star(Canvas canvas, Offset c, double r, Color color) {
    // A four-point star, a white core and a soft halo.
    final p = Path();
    for (var k = 0; k < 8; k++) {
      final a = k * math.pi / 4 - math.pi / 2;
      final rr = k.isEven ? r : r * .3;
      final pt = c + Offset(math.cos(a) * rr, math.sin(a) * rr);
      k == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    p.close();
    canvas.drawCircle(
      c,
      r * 1.3,
      Paint()
        ..color = color.withValues(alpha: .25)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * .6),
    );
    canvas.drawPath(p, Paint()..color = color);
    canvas.drawCircle(c, r * .22, Paint()..color = _w);
  }

  void _sparkles(Canvas canvas, Size size, double t) {
    final color = dark ? const Color(0xFFFF7AC0) : const Color(0xFFFF2E93);
    for (final p in _pieces[Fx.sparkle]!.take(24)) {
      final twinkle = (math.sin(t * (1.2 + p.spin.abs()) + p.phase) + 1) / 2;
      final y = ((p.y - t * p.speed * .25) % 1.0) * size.height;
      final r = (4 + p.size * 7) * (.35 + .65 * twinkle);
      _star(canvas, Offset(p.x * size.width, y), r, color.withValues(alpha: .45 + .55 * twinkle));
    }
  }

  void _hearts(Canvas canvas, Size size, double t) {
    final hi = dark ? const Color(0xFFF4F5F8) : const Color(0xFF8A8F99);
    final lo = dark ? const Color(0xFF8E939C) : const Color(0xFF2A2C32);
    for (final p in _pieces[Fx.hearts]!.take(16)) {
      final at = _fall(p, size, t, rate: .45);
      final s = 6 + p.size * 7;
      final shine = (math.sin(t * 1.6 + p.phase) + 1) / 2;
      final paint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(hi, _w, shine * .6)!, lo, hi],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: at, radius: s));
      canvas.save();
      canvas.translate(at.dx, at.dy);
      canvas.rotate(math.sin(t * .6 + p.phase) * .25);
      if (p.shape == 0) {
        // A cross with flared ends.
        final arm = s * .32;
        canvas.translate(-at.dx, -at.dy);
        final cross = Path()
          ..addRect(Rect.fromCenter(center: at, width: arm, height: s * 2))
          ..addRect(Rect.fromCenter(center: at - Offset(0, s * .3), width: s * 1.4, height: arm));
        canvas.drawPath(cross, paint);
      } else {
        final heart = Path()
          ..moveTo(0, s * .9)
          ..cubicTo(-s * 1.3, 0, -s * .7, -s, 0, -s * .35)
          ..cubicTo(s * .7, -s, s * 1.3, 0, 0, s * .9)
          ..close();
        canvas.translate(-at.dx, -at.dy);
        canvas.drawPath(heart.shift(at), paint);
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FxPainter o) => o.kind != kind || o.dark != dark || o.time != time;
}

/// Swatches of a skin for its row in «ظاهر»: its page, a cell and its accent.
(Color, Color, Color) skinSwatch(String id, bool dark) {
  final t = skinTokens(id, dark);
  return (t.bg, t.cell, t.accent);
}
