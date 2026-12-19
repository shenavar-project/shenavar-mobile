# The disclaimer's own text, the calendar's table, widgets in the skin (1405/09/28)

Asked: "for disclaimer use this text instead: … apply this in both desktop and mobile version; Also, for the
mobile, apply themes to widgets too, for example, if it's winter theme, use snow and tree on the snow and
snowman, or for windows xp, use windows xp official wallpaper and etc. And also, we have table view for the
calendar in the desktop, do the same for mobile too."

## 1. The disclaimer (both apps, the core)

- The user's text, word for word: the title «پیش از استفاده از اطلاعات و محاسبات» over five points (titles and
  bodies as given; the numbers are the list's own). Its formal register («کنید») stays: the user wrote it, so it
  overrides the «تو» rule for this text only.
- The line under the old title («شناور ابزاری مستقل و غیررسمی است که داوطلبانه ساخته شده…») is gone: it isn't in
  the text. «درباره» shows the same title over the same points.
- The phone has no flag button: its last point says «با تکان دادن گوشی یا از طریق گزینه‌ی «گزارش مشکل» در
  تنظیمات» where the desktop's says «از طریق دکمه‌ی پرچم در بالای صفحه و گزینه‌ی «گزارش مشکل»». Nothing else differs.
- `dto::DISCLAIMER_REVISION` 2 → 3 (and the phone's `disclaimerRevision`): everyone who accepted the old text
  reads the new one. Revision 2 never shipped either.

## 2. The calendar's table (phone)

The desktop's sheet (`ui/src/pages/month.rs`, `sheet`) on the phone:

- A switch beside the calendar's headline (a sliding segmented control: cells / list), kept in prefs
  (`calendar_table`). The cells and the table trade places in a cross-fade.
- Above the table: a search field (the desktop's folding: Persian, Arabic and Latin digits alike, one ی and ک,
  no half-spaces; a time also matches zero-padded, «08:30»), the desktop's seven filters as chips (همه، کاری،
  کسری، ناقص، مرخصی، تعطیل، دورکاری) in a `Wrap`, and the count («۵ روز از ۳۰»).
- The table: a header row (روز، وضعیت، ورود، خروج، کارکرد، نتیجه), then a row a day: the day's number over its
  weekday (today in the accent's pill), the status dot and word, entry and exit (loose punches beside them, «ندارد»
  dashed where a punch is expected), the hours, and the result signed as the balance writes it. The desktop's note
  goes under the row, since a phone has no room for an eighth column. Rows striped by their place among those shown,
  days off shaded, today tinted.
- Nothing scrolls sideways: a sideways drag already moves the period (on the table too) and the tab.
- A tap opens the day's panel, a long press the day's requests, as on the cells. The search and filter stay while
  the calendar is open (switching layouts, periods or opening a day keeps them). An empty result says why and
  offers «پاک کردن فیلترها».
- Rows come in one after another (the first sixteen staggered), the count changes in place, the table's height
  animates when a filter changes.

## 3. Widgets in the skin (phone)

The home-screen widgets wear the app's skin: a scene behind them and the skin's colors on them. «ظاهر» has a
switch «ابزارک‌ها با سبک» (on). The default skin keeps today's plain widgets.

### The scenes

Painted in Dart (`lib/theme/widget_scenes.dart`), once per skin and mode, square (small widgets) and wide (medium),
and handed to the native side as PNGs; the native side only shows them. One painter for both platforms, checked
by the screens test (rendered, and the ink's contrast measured where the text sits).

- Winter: a snowy ground, pines with snow on them, a snowman, falling snow; at night a moon.
- Windows XP: a green hill under a blue sky with soft clouds, the wallpaper's look, drawn. **Not the photograph:**
  «Bliss» is Microsoft's (licensed through Getty); bundling it would put someone else's copyrighted image in a
  public release. The skins already draw it this way (`skins.dart`: no asset, logo or font of a game or a brand;
  the desktop's `--sk-desk` is the same hill).
- Windows 98: a classic window (gray face, raised edges, the navy title bar and its three buttons, no logo).
  Windows 7: Aero blue with light sweeping across. Terminal: phosphor green on black with scanlines and a prompt;
  by day, green-bar printer paper with its feed holes.
- Spring: meadow hills, a blossom branch, falling petals (fireflies at night). Summer: sun, sea and sand with a
  beach umbrella (moon and its path on the sea at night). Fall: a tree in fall colors and falling leaves.
  Christmas: a string of lights, a decorated tree with presents, snow. Love: hearts. Pink sparkle: sparkles and
  glitter. Chrome hearts: silver hearts on brushed metal. «غروب شهر»: a striped sunset sun, a skyline and palms.
  The tinted ones (lotus, violet, green): the page's tint with soft glows of the accent.
- Busy art keeps to the edges and the bottom band; the middle, where the ring and the lines sit, stays calm.

### The colors

`widgetLook(skin, dark)`: the label, its second level, the accent (the ring, today's mark), the ring's track, the
button and its ink, and the balance's deficit and overtime colors. Status colors never change with a skin: the
week's icons keep theirs (light ink on a dark scene takes their dark-mode variants, as the app does at night).

### Android

- `widget_scene` on the channel: the four PNGs and both looks → `files/widget_scene/`, the looks in their own
  prefs (the lines' prefs are cleared on every save).
- Each widget draws its scene at its own size (from the widget's options), cropped to fill and rounded, a long side
  of at most 640 px (a bitmap past that risks the binder's limit). On Android 12+ the light and dark scene, the
  text colors and the ring go as day/night pairs, so a theme change shows at once; below 12 the current mode at
  drawing time. Resizing redraws.
- Default skin or the switch off: the plain background and the resource colors, set back explicitly (a launcher
  reapplies changes on the views it has).

### iOS

- `widget_scene` → the app group's `scene/` folder and `widget_look` in its defaults; timelines reload.
- `shenavar()` puts the scene in `containerBackground` and the ink on the content (an environment value the ring,
  button and balance read). Only where the system shows the widget's background (`showsWidgetContainerBackground`,
  iOS 17): in StandBy or a tinted Home Screen the system's own look stays. Lock Screen families never get a scene.
  Light ink gets a faint shadow.

### When it's sent

At start and when the skin or the switch changes (after a short pause, so going through the skins in «ظاهر» paints
only the last), skipped when the same skin was already sent (prefs `widget_scene`, with the scenes' revision).
