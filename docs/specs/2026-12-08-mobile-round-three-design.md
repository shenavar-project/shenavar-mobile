# Phone, third pass: Shenavar, opening, intro, QR, looks, sounds, icon, speed, fewer steps

Asked 1405/09/17 (verbatim): "In the mobile app, I don't think we need a info in all pages, you can use profile instead.
Also, I realise some performance issue, like fps drops or when I chnge the screen, the screen doesn't change, fix those
too and also add animiations where ever you can. and when app boots up, add animation in there too, for example when I
open telegram for the first time, it shows an animation, And I think current design on mobile app have too many steps,
Please add experimental features too, just like you did for the desktop app. also the navigation bar is not liquid
design, please fix that too. And change the name to Shenvar, instead off farsi name, and also add introduction when
fresh install happens. Also I need a login with QR code, add a QR code feature login with desktop app too, when I scan
it with my phone, it login automaticly, and make QR code look like the shenavar logo. do your best."

Then, the same day: "Also add themes and settings and all the configuration we had in the desktop app, same here." and
"Also add themes to icon too, and match the icon follow the apple design too, When it's dark mode, go to dark mode, or
it's glass, change it to glass."

## Name

«Shenavar» (the brand's spelling; "Shenvar" read as a typo) on the launcher (`android:label`, `CFBundleDisplayName`),
the intro, the login and About. Identifiers unchanged: `ir.shenavar.shenavar`, the bundle id, the app group, the
Keychain service, the `shenavar` scheme, the prefs keys.

## «i» → profile

The toolbars lose «i». The profile sheet (the avatar, top right of each tab) lists «راهنمای صفحه‌ها» (each tab's note,
a dot until read), then «ظاهر», «تنظیمات», «آزمایشی».

## Speed and the tab that didn't change

- "The screen doesn't change": the incoming tab faded in, and glass inside a fading layer can't see behind it, so
  the new page stayed blank or showed the old one through it. Now the incoming tab is drawn at once (settling from a
  hair smaller) under the outgoing one, which dissolves away over it. A tab not shown is `Offstage` with its tickers
  stopped (not laid out, not painted).
- FPS: the glass of a page blurs once per page (`BackdropGroup`, `BackdropFilter.grouped`), custom painters tick at
  ~30 fps and stop when hidden, and «شیشه‌ی سبک» (experiment) drops the blur for older phones.
- Measured on the emulator (release, swiftshader, so CPU-drawn): frames 43 → 242 over the same script, raster p90
  982 → 165 ms, worst frame 5.3 → 2.6 s. A real phone's GPU does far better; the ratio is what counts.

## Opening and intro

- `BootSplash`: on the native launch screen's color (light #F2F2F7 / dark #000, values-v31 for Android 12+, dark
  launch images on iOS), the mark's hands turn once with a small bounce, the wave idles while the core opens, then a
  hole grows from the middle onto the app. Never holds the app back. Reduced motion: a short fade.
- `IntroPage` on a fresh install (prefs `intro_seen`): five slides, each a live sample: welcome, the leave time ring,
  the calendar's colors, "nothing leaves by itself" (the send sheet), the QR sign-in. «رد شدن», dots, «بعدی»; the last
  slide's buttons are «ورود با کد QR» and «ورود با رمز».

## Liquid tab bar

The tab bar is one glass capsule; the selected tab sits under a lens that slides with a spring and stretches while
moving (`_LiquidBar`, `_Liquid` in `glass.dart`). Under a skin the capsule takes the skin's glass.

## Experiments («آزمایشی»)

`Exp` in `prefs.dart`, all off, this phone only, applied at once: requests inside the calendar (the Requests tab goes;
the calendar's toolbar opens the list and the day panel has the forms), problems inside Today, a tab bar that shrinks
on scroll, lite glass, the frame meter.

## Fewer steps

- Noting now: one tap on Today («یادداشت ورود · ۱۶:۲۰»), and the toast carries «برگرداندن» for five seconds (the note
  is put back as it was: `note` with the other side kept).
- The login's address starts filled: the one used last (not the demo's loopback), else the build's default server, as real text.
  (Problem rows already carried their fix; nothing changed there.)
- «ظاهر» and «آزمایشی» on the profile sheet: one tap from any tab.
- The QR sign-in replaces typing the address, the number and the password.

## Appearance (the desktop's «ظاهر»)

- «تم»: خودکار / روشن / تیره (`Prefs.theme`; `CupertinoThemeData.brightness`).
- «سبک»: the desktop's 17 skins, its order, names and notes (`skins.dart`, from `ui/style.css`): the default glass;
  نیلوفری, بنفش, سبز ساده (a tint of page and glass with that accent); بهار, تابستان, پاییز, زمستان, کریسمس, عشق, پینک اسپارکل,
  کروم هارتز, غروب شهر, ویندوز ۹۸, ویندوز XP, ویندوز ۷, ترمینال (their page, cells, labels, glass, accent, glows, corner
  roundness). A grid of tiles, each a small picture of the skin in the current light or dark.
- «پس‌زمینه‌ی متحرک» for the moving skins: snow, leaves, Xmas lights and snow, pink sparkles, chrome hearts, drawn by one
  painter behind the content (`SkinFx`, ~30 fps, no pointer events). Off or reduced motion: they rest where they are.
- Status colors never change with a skin; the accent does (buttons, links, today).

## Notification sound

The desktop's six (`crates/sound`: کارت‌زنی, سکه, هشدار!, کشف راز, پاورآپ, نیلوفر) or بی‌صدا, in «اعلان‌ها» → «صدای اعلان»,
each with the desktop's line; picking one plays it once. Kept in the core's config (`set_sound`, `set_notify_sound`).
Android: a channel per sound, `leave_<id>` and `leave_silent` (a channel's sound is fixed once made; the old `leave`
channel is deleted). iOS: copied once to Library/Sounds for `UNNotificationSound(named:)`; the sample through
`AVAudioPlayer` in the ambient category (quiet in silent mode). A user's own file stays a desktop feature.

## Icon

- iOS: the AppIcon set in Xcode's single-size form (one 1024 px image per appearance): any = the tile; dark = the glyph
  in the brand's gradient, a little lighter, on transparency (iOS lays its dark backing under it); tinted = the white
  glyph on black (iOS tints it by gray; iOS 26 makes its clear, glass look from these). Launch image: light and dark.
- Android: the adaptive icon (gradient background, white glyph), its night variant (near-black backing, the glyph in the
  gradient) and the monochrome layer for themed icons (Android 13+). Launch mark: light and dark.
- The in-app mark (`Mark`, `MarkPainter.dark`) follows the app's dark mode the same way.
- All made by `make icons` from `assets/brand/source.png`. Not made: a layered Icon Composer (`.icon`) file, which needs
  Icon Composer on a Mac; nor skin-matched alternate icons (offered, not built).

## Checks

- `flutter analyze`; `flutter test` (every screen light and dark on the host core, with tests for the appearance page,
  every skin, the notification sound, the intro, the profile, the experiments).
- On the emulator: the tab switch, the intro on a fresh install, the QR sign-in end to end with the desktop's dev build,
  the skins and the snow, the sound picker playing, the `leave_coin` and `leave_silent` channels, the night icon and
  launch screen, the undo.
- iOS is unbuilt here (no Mac): the Swift for the sounds and the asset catalog follow Apple's documented forms.
