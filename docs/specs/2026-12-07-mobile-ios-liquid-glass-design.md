# Shenavar mobile: a new start, iOS look with Liquid Glass

Asked 1405/09/16: remove the old `mobile/` (a Flutter app on Material, its numbers typed in from the
artboards) and start a mobile app that follows the iOS design closely ("follow the UI just like iOS",
"surprise me with Liquid Glass and all other features").

## What it follows

`docs/ui/mobile/شناور برای iOS — طراحی اپ آیفون.html`: eleven artboards, 390×844, light and dark, RTL
Persian. Its tokens are copied as they are (`--bg #F2F2F7`, cells white / `#1C1C1E`, accent `#007AFF` /
`#0A84FF`, tint `#0062CC` / `#409CFF`, the status colors, glass `rgba(255,255,255,.6)` with a 20 px blur
and 180% saturation, radii 26 for groups, 22 for sheet groups, 54 for the device). Layout per screen:

- Today: large title and a sync line; a card with the date, the headline, the subline and a 176 px ring
  (blue up to the required day, green for overtime as a second lap); «ترددهای امروز» with the note
  buttons; «زمان»; «این هفته» as five columns.
- Calendar: a period header with the issue count and balance; a 7-column grid of 64 px cells (number,
  dot, hours); the legend; a glass capsule (previous / امروز / next) and the tinted «ثبت سریع».
- Day details: a sheet over the calendar's week strip, with a grabber, a glass close button, the result,
  the noted times, the timeline (zones, presence, lateness, invalid leave), the formula rows and the
  system's figure, and the request buttons.
- Problems: a segmented filter and tiles per issue (icon in its tint, kind, title, description, action).
- Confirm send: a sheet with the server tile, rows per request with a state dot, the description switch,
  the balance before → after, and one button; sent and offline variants.
- Balance: four metric tiles, a daily bar chart with the target line, the legend.
- Requests: the leave quota with a meter, lists by state; a «+» glass button opens the new-request sheet.
- Settings: the account row, grouped lists with switches and values, help, changes, about, sign out.
- Sign-in: the mark, three fields in a group, the connection test, the Face ID switch, «ادامه».

Liquid Glass: every floating control is glass (the tab bar, the top buttons, the capsule, sheets): a
backdrop blur with saturation, a translucent fill, an inner top highlight and a hairline ring. The tab
bar's selection is a lens that slides between tabs on a spring and stretches while it moves; the content
scrolls under a progressive blur at the foot; large titles collapse into a glass title on scroll; sheets
scale the page behind them like iOS. Light and dark follow the system; status colors never change.

## Data

The phone reads the desktop's own DTOs (`crates/dto`, the JSON the Tauri commands return), so every number
is worked out by `rules`, never by Dart. `ShenavarApi` is the seam:

- `DemoApi` reads `mobile/assets/demo/<persona>/` — the core's answers for a mock persona, written by
  `scripts/mobile-demo-data.sh` (mock-elmosanat in sim mode + dev-api). Sign in with `leaves`, `missing` or
  `telework` (password `demo`). Noting a time is kept on the phone; sending shows the confirm sheet and
  says plainly that the demo sends nothing.
- `DevApi` talks to `cargo run -p dev-api` over HTTP (dev only; the emulator reaches the host at
  `10.0.2.2:8788`), so the same screens run on the real core, mock or office.
- Next: the core on the phone itself (app-core as a library behind `dart:ffi`, the same JSON), which
  removes dev-api from the path. Not in this slice.

Rules from CLAUDE.md that hold here: requests leave only from the confirm sheet; noted times stay on the
phone and are never sent by themselves; pending counts like approved (yellow, never "provisional");
deficit shown negative only at the edge; Persian digits only when drawn.

## Not in this slice

Live Activity, Dynamic Island and home-screen widgets (artboards 10 and 11) need WidgetKit and an
Android AppWidget; Face ID/biometrics needs a plugin; push notifications need a background runner.
