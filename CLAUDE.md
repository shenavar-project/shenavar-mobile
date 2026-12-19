# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

# شناور برای موبایل — the phone app of Shenavar

The iPhone and Android client of Shenavar (شناور), the attendance companion for Elm-o-Sanat. Persian, RTL,
Jalali calendar, the iOS look with Liquid Glass on both platforms. Split off the desktop repo 1405/09/17
(asked: "separate both projects as two different repos, one for desktop and one for mobile").

- The core is the `core/` submodule (`shenavar-project/shenavar-core`, the desktop's `core/` too; split off the desktop
  repo 1405/09/22). **`core/CLAUDE.md` is the source of truth for every attendance rule and every product
  decision**; read it before changing what a screen says or counts. This file only adds what is particular to the
  phone. After a plain clone: `git submodule update --init`. The desktop repo (`../shenavar`) has the Tauri
  commands the core's methods mirror and the UI the phone follows.
- Design: `docs/design/شناور برای iOS — طراحی اپ آیفون.html`, eleven artboards (0 login … 8 settings, 9 Live
  Activity and notifications, 10 widgets), 390×844, light and dark (also https://claude.ai/artifact/EWK9RTkrcSgeyPNuuzd5dT).
  The artboards' numbers are illustrative; the core is the source of truth.
- Specs: `docs/specs/` (first pass on the artboards; second pass: the core on the phone, settings, widgets).

## Native only

No WebView, no Chromium, no HTML, so not Tauri mobile and not the desktop's Leptos UI in a web view (the user,
1405/09/16: "only native app"). Flutter (AOT Dart, Flutter's own engine) with the Cupertino widgets
(`package:cupertino_ui`; Flutter 3.47+ ships them as a package), the iOS look on Android too.

## No rules in Dart

The phone runs the desktop's own core: `core/crates/mobile-ffi`, `AppCore` behind one C function,
`shenavar_call(method, json)` → `{"ok": <dto>}` or `{"err": <ErrorDto>}`. Its methods are the Tauri commands'
names and arguments (the desktop repo's `app/src/commands.rs`), so every figure, check and decision is the desktop's.
Dart formats; it never computes a day, a balance or a leave time (`lib/data/core.dart`, called on a background
isolate; `ShenavarApi` in `lib/data/api.dart` is the one seam; `lib/data/models.dart` reads the DTOs).

- A method the phone needs that the desktop lacks goes into `mobile-ffi` (and, if it is logic, into `app-core`)
  in the core repo (commit it in `core/`, run its `make ci`, then `git add core` here and in the desktop). DTOs
  are versioned there: add fields, never rename.
- **Real use**: the phone signs in to the system itself (the new `es.…` or the old site), which answers
  only on the office network, like the desktop. Data in the app's private folder (`core/`). On Android the core
  checks certificates against Mozilla's roots built in (the providers' `client_with`), not Android's verifier:
  rustls-platform-verifier needs a JNI setup the app doesn't do and panicked at the first TLS handshake (report
  1405/09/21). A panic in the core is written to its log (`mobile-ffi`'s `log_panics`), so a report shows it.
- **Demo** («نسخه نمایشی»): `mock-elmosanat` in the same process on loopback, sim mode, fixed "now" 1405/07/19
  14:12, in `demo/`, cleared each time. Personas `leaves missing telework punctual late multi`, password `demo`.
  Its periods are Jalali months (`period_start_day = 1`): the mock has Mehr's days only, and the default pay period
  from the 21st showed ten empty Shahrivar days as a 90-hour deficit.
- **Password**: kept by the core in its encrypted file; the file's passphrase is a random device key wrapped by
  Android Keystore (`DeviceKey` in `MainActivity.kt`) or kept in the iOS Keychain (`AppDelegate.swift`). Never in
  Dart's storage, a log or the session file (which only names the demo persona, if any).

## Rules the phone keeps (from the desktop's CLAUDE.md)

- Requests leave only from the confirm sheet (`lib/ui/send.dart`), after its button: never from Today, a widget,
  a notification or a background task. It names the server, lists every request, re-checks each change with
  `preview_requests`, sends one at a time, files an edit's new request before withdrawing the old one, refuses a
  batch that withdraws while `can_withdraw` is false, and «ارسال دوباره» resends only what never arrived.
- Noted times stay on the phone (the core's `noted_punches`) and are never sent by themselves.
- Pending punches and leaves count like approved ones (yellow, never "provisional"); rejected ones don't.
- Sign: the core's positive is a deficit; the UI shows a deficit negative (`fa.dart`'s `balance`), only at the edge.
  Persian digits only when drawn.
- Status colors are shared and semantic (`lib/theme/tokens.dart`): approved green, pending yellow, rejected red,
  missing dashed gray, leave yellow, holiday purple, telework teal, deficit orange, core-hour deficit red, presence
  blue, today in the accent. Font: Vazirmatn (bundled, OFL).
- Every number traceable to its inputs: the day's details show the formula terms and the system's own figure.
- Never store passwords, cookies or tokens outside the core's encrypted file. Never auto-register a punch.
- Copy: informal, conversational «تو», the desktop's own words for the same things (`lib/ui/words.dart`).
- Animate every UI change (entrance, state change, loading); respect reduced motion.

## Phone-only decisions

- The phone has no tray, title bar, Excel or period report. Settings lists only what works on the phone, and
  every control works.
- **The conventions phone apps share** (asked 1405/09/17: "follow any standards all mobile phone apps do … for
  example shake phone for report"; spec `docs/specs/2026-12-08-mobile-platform-conventions-design.md`):
  - shake to report: native shake detection (Android `SensorManager`; iOS its own shake gesture, `UIWindow.motionEnded`,
    with `CMMotionManager` behind it, one 2 s quiet time for both: report 1405/09/21, 2.5 g never fired on an iPhone) →
    `shake` on the channel → «گزارش مشکل» (`lib/ui/report.dart`) with a picture of the screen (`reportShotKey`
    around the app). The zip is the desktop's (`mobile-ffi`'s `report` → `app_core::diagnostics::prepare`, in
    `<core dir>/reports/`, the last three kept), handed to the share sheet (`share_report`: a `FileProvider` on Android,
    `UIActivityViewController` on iOS). Shenavar sends nothing itself. Settings → «گزارش مشکل» has the row and
    «تکان بده و گزارش بده» (prefs `shake_report`, on);
  - the icon's quick actions: «یادداشت ورود», «یادداشت خروج», «تقویم», «تراز» (Android dynamic shortcuts with the
    launch token, iOS `shortcutItems`), through the store's launch actions; a note stays local, as from the widget;
  - tapping the tab shown again scrolls it to the top (`TabPage.retap`); Android's back goes to Today first;
  - swipes (asked 1405/09/21: "movable all pages … on the calendar, when I move my finger left to right, the
    calendar goes to the next month, … under the calendar, go to تراز"): a horizontal swipe on a page moves to the
    tab beside it, the page following the finger (`Shell`); on the calendar's month (and its week strip) and
    on تراز's chart it steps the period (or week) instead (`SwipeStep`, deeper, so it wins there). In RTL a finger
    moving right is *next* (`swipeStep`), as «دوره بعد»'s chevron points. Off while the day panel is open; out of
    the semantics (a drag's scroll actions would merge a page into one node; screen readers use the bar and arrows).
    Every tab has one wrapper whatever its part (shown, leaving, swiped in, hidden), so none is rebuilt.
    The tab bar takes the tab a swipe goes to as the finger lifts (`Shell._going`), and the slide counts as
    settled at half a pixel: the store's tab waited for the spring's thousandth, about a second (report 1405/09/25).
- **Name**: «Shenavar» is the app's title only, where the name stands alone: the launcher label
  (`android:label`, `CFBundleDisplayName`), the `CupertinoApp` title (Android's recent apps), the login's and
  About's big title, the intro's first slide, the mark's accessibility label and the Lock Screen widgets' bare
  fallback. Inside a Persian sentence it stays «شناور» (asked 1405/09/17 "change the name to Shenvar, instead of
  farsi name", then later that day "I mean in the title of the app, not every word"). The report's client line
  (`Shenavar Android 0.1.0 …`) is English. Only labels: `applicationId` `ir.shenavar.shenavar`, the bundle id, the
  app group, the Keychain service, the `shenavar` URL scheme and every prefs key stay as they were.
- **Appearance** (asked 1405/09/17: "add themes and settings and all the configuration we had in the desktop
  app"): Settings → «ظاهر» (also on the profile sheet) has «تم» (خودکار/روشن/تیره, `Prefs.theme`; خودکار follows
  the phone), the desktop's 17 skins in its order with its names (`lib/theme/skins.dart`, from `ui/style.css`:
  page, cell, labels, glass, accent, glows, corner roundness) and «پس‌زمینه‌ی متحرک» for the moving ones (snow,
  leaves, Xmas, sparkles, chrome hearts; `SkinFx`, ~30 fps, still under reduced motion). Kept in this phone's
  prefs only, as the desktop keeps them in its window. Status colors never change with a skin.
- **Notification sound**: the desktop's six built-in sounds (the desktop repo's `crates/sound/*.wav`, copied to
  `android/app/src/main/res/raw/` and `assets/sounds/`) or silent, set in the core's config (`set_sound`,
  `set_notify_sound`; the QR sign-in doesn't carry it: `SHARED` takes only what changes the figures). Android: one channel per sound (`leave_<id>`, `leave_silent`),
  since a channel's sound is fixed once made. iOS: copied into Library/Sounds once for `UNNotificationSound`.
  A user's own sound file stays a desktop feature.
- **Experiments** («آزمایشی», on the profile sheet; `Exp` in `lib/state/prefs.dart`, all off, this phone only):
  requests inside the calendar, problems inside Today, a tab bar that shrinks on scroll, lite glass (no blur,
  for older phones) and a frame meter (`SHENAVAR_FRAMES` in release builds logs the same figures to logcat).
- **No «i» in the toolbars, one guide** (asked 1405/09/17: "I don't think we need a info in all pages, you can use
  profile instead", then "for info in all pages, make it one"): one «راهنما» page (`lib/ui/info.dart`, `GuidePage`):
  every tab's note in the tabs' order, the colors once, the day's rules from the core's policy, the gestures. The
  profile sheet has one row for it (a dot until opened, `notesRead` key `guide`); Settings' «راهنما» opens the same
  page. Write each note from the rules, change it with them.
- **Its own version** (asked 1405/09/17: "the versioning is diffrent of desktop version"): the phone app is versioned
  apart from the desktop (pubspec `version`, mirrored in `lib/version.dart`; a test fails when they drift). About
  shows the phone's version first and the core's (the desktop's `app_core` version it was built from) under it;
  «تغییرات» is this repo's CHANGELOG.md (bundled as an asset), and after an update «تازه‌های نسخه‌ی …» opens once
  (prefs `seen_version`; a fresh install only records it). A report names the phone app (`report`'s `client`, the
  desktop's `diagnostics::Extra::client`). Release: bump pubspec's `version` and `lib/version.dart` together, rename
  «نسخه بعد» to the version and date.
- **The queue's count** (asked 1405/09/17): «افزودن به صف» puts the number of requests waiting (`SendQueue.count`) on
  the icon that leads to the queue, in the accent (`CountBadge`): the «درخواست‌ها» tab, or with requests inside the
  calendar, the calendar tab and its «درخواست‌ها» button. The desktop does the same on its own icons.
- **App icons** (asked 1405/09/17: "the skin-matched alternate icons"; 1405/09/21: "add icon selection in the
  settings too … for xmas, add Santa Claus hat"): «آیکون برنامه» (a row in Settings and in «ظاهر», `IconRow`, opens
  `AppIconPage`) picks the main icon, any skin's, or «هم‌رنگ سبک» (follows the skin) — prefs `app_icon`
  (`default`, a skin id or `skin`; the old `icon_follows_skin` on reads as `skin`). A skin's icon is the same glyph
  on the skin's colors; Christmas's wears a Santa Claus hat (`hat` in `scripts/skin-icons.json`, a path in the
  icon's 512 grid, drawn by `make-icons.py` and by `MarkPainter`). The JSON is mirrored in
  `lib/theme/app_icons.dart`; a test keeps colors and hats equal and checks every skin has its iOS set and
  Android alias. A pick is set at once; «هم‌رنگ سبک» follows a new skin when «ظاهر» closes. `make icons` writes iOS's alternate `AppIcon-<skin>` sets (listed in
  `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`) and Android's adaptive `ic_launcher_<skin>` with an
  `activity-alias` per skin in the manifest (between the `skin icons` markers; the launcher entry is the
  `.IconDefault` alias, not `MainActivity`). iOS: `setAlternateIconName`, which shows the system's own message, so
  the app changes it once, when an icon is picked or (following the skin) when «ظاهر» closes. Android 8+: the alias is switched in
  `onStop` (a launcher may close an app whose entry changes under it) and the quick actions are republished for
  the new entry; below 8 the row says it isn't available. The app sets it again at startup (an uninstall resets it).
- **App lock** («قفل برنامه», Settings → همگام‌سازی و امنیت; prefs `app_lock`, off; `lib/ui/lock.dart`): the
  phone's own lock when the app opens and when it comes back after a minute away, a blurred cover until then.
  Native, no plugin: Android 10+ `BiometricPrompt` with the screen lock allowed (`USE_BIOMETRIC`), the keyguard's
  confirm screen below; iOS `LocalAuthentication` (`deviceOwnerAuthentication`, `NSFaceIDUsageDescription`). It
  turns on only after the lock opened once, and is offered only where the phone has a lock.
- **Licenses** («مجوزها», About): Flutter's license registry, the Rust crates the core is built from
  (`assets/licenses/rust.json`, `make licenses` from `cargo metadata` of `mobile-ffi`'s phone targets) and the
  Vazirmatn font's OFL (registered in `main.dart`).
- **Opening and intro**: `BootSplash` (the mark's hands turn, then the page opens from the middle) after the
  native launch screen (the same page color, light or dark, so no flash); a fresh install shows `IntroPage`
  first (five slides, each a small live sample; prefs `intro_seen`).
- **QR sign-in** (asked 1405/09/17): the desktop's Settings → «ورود در گوشی با کد QR» shows a one-time code (120 s,
  styled as the mark); `ScanPage` (mobile_scanner, ML Kit on Android) or a `shenavar://pair?…` link opens it, and
  the core's `pair_join` fetches the account and settings over the LAN from the desktop (the core's `crates/pair`: TCP, ChaCha20-Poly1305 with the code's key). Never log the link, the key or the password. On
  the new system one session per user means the phone's sign-in ends the desktop's session (and the reverse)
  while «بستن نشست دیگر» is on. Flutter's own deep linking is off (`flutter_deeplinking_enabled`,
  `FlutterDeepLinkingEnabled`): it would push the link as a route; `MainActivity` hands it over on
  `shenavar/platform` instead.
- **Fewer steps**: noting now is one tap on Today, with «برگرداندن» in the toast for five seconds; «ظاهر» and
  «آزمایشی» are on the profile sheet, one tap from any tab; the login's address starts filled (the last one, else
  the build's `SHENAVAR_DEFAULT_SERVER`; the source names no server), as the desktop's setup does. The core's English refusals of a note are put in Persian in one place
  (`noteRefusal` in `store.dart`, tested against the real core).
- **Icon** (asked 1405/09/17: "when it's dark mode, go to dark mode, or it's glass, change it to glass"):
  `make icons` writes the iOS AppIcon in Xcode's single-size form with Apple's three appearances (any; dark = the
  glyph in the brand gradient on transparency; tinted = white glyph on black, from which iOS 26 also makes its
  clear look) and dark launch images; Android's adaptive icon has a night variant (`mipmap-night-anydpi-v26`)
  and the monochrome layer for themed icons. The in-app mark (`Mark`) follows the app's dark mode the same way.
  A layered Icon Composer file (`.icon`) needs a Mac and isn't made.
- **The calendar's table** (asked 1405/09/28: "we have table view for the calendar in the desktop, do the same for
  mobile too"): `LayoutSwitch` beside the headline swaps the month's cells for `CalendarTable`
  (`lib/ui/calendar_table.dart`), the desktop's sheet: a search (`fold` in `fa.dart`, the desktop's: «۰۸:۳۰»,
  «08:30» and «۸:۳۰» alike), the desktop's seven filters (`DayFilter`), the count, then a row a day in the desktop's
  words (`DayRow` in `words.dart`). On the phone's width the date, status, entry, exit, hours and the signed result
  keep a column each and the note goes under its row; nothing scrolls sideways (that drag is the shell's and the
  period's). A row opens the day's panel, a long press its requests. Kept in prefs (`calendar_table`); the search
  and filter stay while the calendar is open.
- **The profile's dot** (asked 1405/09/28: "if I'm online … a little green circle …, if I'm not, show empty circle, and
  if my do not disturb is enabled too, show red circle"; spec `docs/specs/2026-12-19-presence-dot-design.md`, the
  desktop too): `PresenceDot` at the avatar's foot (`ProfileButton`), from `Store.presence`: red with «مزاحم نشو»
  (the core's `do_not_disturb`, the profile sheet's switch; no reminders are scheduled) or the phone's own DND
  (Android's interruption filter: `device_quiet`, and `quiet` on the channel when it changes; iOS's Focus isn't
  read: it needs the Communication Notifications capability), green while the core's `reachable` is true (the
  system answered the last call: sign-in, sync, sending, `ping`), else an empty ring. `ping` (the connection test
  of the saved address, no sign-in) every five minutes while the app is in front and on return; a failed sync
  reads the status again. Status colors, ringed in the page's color.
- No background sync: the phone syncs on opening, on pull-to-refresh and when it comes back to the foreground, so
  only the reminders it can schedule itself exist (leave time and its heads-up, from Today's figures).
- **Periods**: the period today is in is the core's `status.period` (`Store.todayPeriod`; with pay periods from the
  21st, 21 Azar is in Dey's), else today's Jalali month. The calendar and تراز go to any period either way, as the
  desktop's arrows (report 1405/09/21: the phone stopped at its own idea of "today's" period, one behind).
- **Widgets in the skin** (asked 1405/09/28: "apply themes to widgets too, … if it's winter theme, use snow and tree
  on the snow and snowman, or for windows xp, use windows xp official wallpaper and etc."; spec
  `docs/specs/2026-12-19-disclaimer-text-calendar-table-themed-widgets-design.md`): every skin but the default has a
  scene, painted in Dart (`lib/theme/widget_scenes.dart`, square for the small widgets and wide for the medium, light and
  dark) and its colors (`widgetLook`, with a veil inside the ring so the worked time reads over any art); `Store.publishWidgetScene` sends the four PNGs and both looks on `widget_scene`
  at start and after a skin change (debounced, skipped when prefs' `widget_scene` already names the skin and
  `sceneRevision`: raise it when a drawing changes). The native side only shows them: Android keeps them in
  `files/widget_scene/` and `shenavar_widget_look` (not the lines' prefs, which `save` clears), draws each widget at its
  own size (the scene of the nearer shape, cropped to fill from its bottom left, at most 720 px, its corners), and on
  12+ sends the scene, ring, week and text colors as day/night pairs, so the launcher switches them with the phone;
  iOS keeps them in the group's `scene/` and `widget_look`, and puts the scene in `containerBackground` only where the
  system shows it (`showsWidgetContainerBackground`, full color). Drawn, never a photograph or a logo: XP's is a green
  hill under a blue sky, not Microsoft's «Bliss». Busy art keeps to the edges and the lower left, a medium's prop to
  the gap between its ring column and its lines (`propX`, for launchers' 1.7:1 as well as the scene's 2.1:1); the widgets test
  measures the ink's contrast where the lines and the rings sit (`test/widget_scenes_test.dart`, `SHOTS=1` writes every skin's
  widgets to `build/shots/widgets/`). Status colors stay the app's (light ink takes their dark-mode ones).
  «ابزارک‌ها با سبک» in «ظاهر» (prefs `widget_skin`, on) turns it off.
- Widgets (artboard 10) only show what the app last wrote (already formatted); they never call the core and never
  send. «یادداشت خروج» opens the app, which notes the time locally, as the desktop's tray does, and shows only
  where the core would take the note. A load that fails keeps their last lines (only signing out writes "signed
  out"). The demo's figures show on them marked «نمایشی» and without the countdown, since its day runs on the
  mock's clock (1405/07/19); it writes nothing to the reminders (asked 1405/09/17: "the widgets seems doesn't
  working": they had said «وارد Shenavar شو» under the demo). On iOS both targets find the app group the signing
  granted (`AppGroup`, in both Swift files: the built name, else the one in `embedded.mobileprovision` or
  `ALTAppGroups`; a sideloading tool may add its team's id), and say so when there is none; the report's client
  line names it (report 1405/09/21: under Sideloadly they said «وارد شناور شو» while signed in).
- **The disclaimer** (`lib/ui/disclaimer.dart`, 1405/09/25; the rule is the core's): after a fresh install's intro
  and before the login, or before the tabs, `_Root` shows only `DisclaimerPage` until prefs' `disclaimer` reaches
  `disclaimerRevision` (in step with the core's `dto::DISCLAIMER_REVISION`; the screens test accepts it on the real
  core). Prefs keep it because the demo's core is fresh each time; `accept_disclaimer` writes the core's config too,
  and a core that has it fills prefs at boot. Until then `Store.refresh` and `scheduleReminders` do nothing.
  «نمی‌پذیرم» shows why; Android offers «بستن شناور» (`SystemNavigator.pop`), iOS stays on that screen.
  «می‌پذیرم» opens after `disclaimerWait` (10) seconds in front, counted on it with a bar under it. The text is the
  user's own, word for word, in its formal register (asked 1405/09/28: "for disclaimer use this text instead"; it
  overrides the «تو» rule): `disclaimerTitle` over five points, the same as the desktop's but for the last one's way
  to report, shaking the phone or Settings' «گزارش مشکل», where the desktop's names the flag (revision 3).
- **«امتحان کن»** (`lib/ui/simulator.dart`, `SimulatorPage`, 1405/09/25): the desktop's Help panel as a page,
  from Settings (beside «راهنما») and the top of the Guide. Chips for the day's kind and presets, sliders for entry
  and exit (a press on the time opens `pickTime`), breaks and hourly leaves as rows with two times and a remove
  button, the day panel's bar (`TimelinePainter`), what Problems would say and the formula; the core's
  `simulate_day` answers each change (a slider waits 90 ms). The model is `SimDay`: Flutter has a `Simulation`.
- Notification permission is asked once, the first time there is a reminder to schedule (reminders are on
  by default), and again when the Settings switch is turned on.
- The app's icon is the desktop's (`assets/brand/source.png`, a clock floating on a wave); `make icons` makes the
  launcher icons, the notification icon and the in-app mark from it.

## Layout

```
lib/
  main.dart, app.dart   CupertinoApp, fa-IR, RTL, theme and skin (LookScope)
  core/fa.dart          Persian digits, clocks, spans, the balance's sign flip, names
  data/                 core.dart (dart:ffi, isolate), api.dart (ShenavarApi), models.dart (DTOs)
  state/store.dart      one store: session, what each tab last read, widget lines, reminders
  state/prefs.dart      this phone's choices: theme, skin, motion, experiments, notes read, intro seen, icon, lock
  version.dart          the phone app's own version (pubspec's, checked by a test)
  theme/                tokens.dart (the artboards' tokens), glass.dart (Liquid Glass, the tab bar's lens),
                        skins.dart (the desktop's skins, Backdrop and its moving pieces), app_icons.dart
  ui/                   one file per screen or sheet; send.dart is the only place that sends
test/screens_test.dart  every screen, light and dark, on the real core (host build)
android/                Kotlin: MainActivity (channel, Keystore), Reminders, widgets (AppWidgetProvider)
ios/Runner/             AppDelegate (channel, Keychain, notifications, app group), entitlements, privacy manifest
ios/ShenavarWidgets/    the WidgetKit extension with the Live Activity, a target of the project (its README)
scripts/                make-icons.py (+ skin-icons.json), make-licenses.py, core-ios.sh (the core per platform,
                        on a Mac), ios-project.rb (wires the core and the extension into the Xcode project),
                        ios-signing.rb (the release workflow's distribution signing, on its checkout only),
                        check-ios-core.sh (an iOS build exports shenavar_call/free: the linker once dropped the core)
core/                   the submodule: rules, adapters, mock, AppCore, mobile-ffi (its CLAUDE.md, its `make ci`)
.github/                workflows/release.yml (a tag → checks, APK, IPA to TestFlight, a draft release with the
                        APK, android.json and the unsigned IPA), actions/core (core/ at the recorded commit)
scripts/update-manifest.py  android.json for the draft release (the desktop repo has the same file)
docs/release.md         the secrets, Apple's and Android's one-time setup, each release's steps, Android updates
```

## Commands

`make help` lists them. Flutter is at `~/flutter`, JDK 21 at `~/jdk21`, the Android SDK at `~/Apps/Android`
(NDK 30); on this network the SDK's artifacts and packages come from mirrors (`MOBILE_ENV` in the Makefile).

- `make check`: analyze, every screen in a widget test on the host build of the core, compile the bundle
- `make shots`: PNGs of every screen in `build/shots/` to compare with the artboards
- `make android-debug`: builds the core for arm64 and x86_64, then the APK (this is what compiles the Kotlin;
  `make check` doesn't)
- `make icons`: regenerate every icon from `assets/brand/source.png`, and the skins' from `scripts/skin-icons.json`
- `make licenses`: refresh `assets/licenses/rust.json` from the core's crates (after a dependency change)
- iOS needs a Mac with Xcode: `make ios-core`, then `make ios` (unsigned) or Xcode. `make ios-project` rewires the
  Xcode project (any OS, the xcodeproj gem); run it after Flutter regenerates the project
- `make version`, `make tag`: the release (docs/release.md). The workflow (asked 1405/09/17: "be ready for the ios
  release … add github release for this part too") builds Android with the release key (the desktop's code-signing
  `.pfx`, asked 1405/09/21: "use the desktop keys for mobile too"; replaced once, 1405/09/22, by one without a
  company name, asked: "use anything else"; never again) and iOS with the
  distribution certificate when their secrets are set, and otherwise still builds both to show they compile,
  leaving the debug-key APK out of the release. The unsigned iOS build is an `.ipa` whose binaries carry their
  entitlements under an ad-hoc signature, attached to every release (asked 1405/09/22: "add ios output build in
  releases too, people sign it and install it on their phone"): people install it with Sideloadly or AltStore,
  which sign with what the binaries ask for (without it, no app group and no widgets). Builds take
  `SHENAVAR_DEFAULT_SERVER` from the environment (`DEFINES` in the Makefile; the workflow's secret).
  Nothing on iOS has been built yet: its first run is the test.

Updates (asked 1405/09/18, "Create a release updater for android too, but the iphone doesn't will work").
`lib/data/update.dart` reads `android.json` from this repo's latest published release
(`releases/latest/download/android.json`, no token: the repo is public; 1405/09/22), in release builds only, at
start and on return (at most every 6 hours); a 404 (nothing published yet) is "nothing newer". `lib/ui/update.dart`
is Today's line, «درباره»'s row (and the top of Settings while one waits) and the sheet; a version found is offered
once by itself (asked 1405/09/24: "notify user"): a toast with «ببین» after the opening (`Shell._update`, prefs
`update_told`). Android: MainActivity's `install_apk` checks the SHA-256 and hands the APK to Android's installer;
nothing installs without the user's press. iPhone (asked 1405/09/24, a notice only): only a sideloaded copy checks
(it carries an `embedded.mobileprovision`, which App Store and TestFlight copies don't; the channel's `sideloaded`),
and its sheet's «صفحه‌ی دانلود» opens the latest release's page (`open_url`, this repo's address only), where the
`.ipa` is, to be installed again with Sideloadly or AltStore. The release workflow writes `android.json` into the
draft (`scripts/update-manifest.py`), so publishing the draft is the gate (docs/release.md, «Updates»).

Commit or push only when the user asks. The remote is `git@github.com:shenavar-project/shenavar-mobile.git` (the desktop's
is `shenavar-project/shenavar-desktop`, the core's `shenavar-project/shenavar-core`). The release workflow still waits for its secrets
(docs/release.md, "Once"; all of both repos', with the commands: the desktop repo's `docs/release-secrets.md`).
All three repos use git's SHA-256 object format (a SHA-256 repo records only a SHA-256 submodule): GitHub Actions
needs `actions/checkout` v6.0.3 or later (`@v7`), and a GitHub repo is made SHA-256 only in its web form (the CLI and
the API make SHA-1 ones).
