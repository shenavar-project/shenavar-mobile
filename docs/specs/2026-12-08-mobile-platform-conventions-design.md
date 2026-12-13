# The conventions phone apps share

Asked 1405/09/17: "Also follow any standards all mobile phone apps do and apply them, for example shake phone for report
or etc."

## Already there (checked, nothing to build)

Pull to refresh on every tab; swipe from the edge to go back (iOS, `CupertinoPageRoute`); haptics on choices and notes;
dark mode and a theme switch; reduced motion respected; text size follows the phone (no clamp); home-screen widgets;
notifications with their own sound; a launch screen; an intro on a fresh install; deep links (`shenavar://`).

## Built here

### 1. Shake to report a problem

As Google's and Slack's apps do: shake the phone, and «گزارش مشکل» opens with a picture of the screen you were on.

- Detection, native, only while the app is in front: Android `SensorManager` accelerometer (`MainActivity`, registered
  in `onResume`, removed in `onPause`); iOS `CMMotionManager` accelerometer (no permission needed for raw acceleration),
  started when the scene becomes active and stopped when it resigns. A shake is two peaks over 2.5 g within 0.8 s (a
  peak counts only after the reading drops under 1.8 g, so one long push is one peak); then quiet for 2 s. Sampled at 50
  Hz (`SENSOR_DELAY_GAME`, `1.0 / 50`): a shake turns every 80–150 ms, and a slower rate can miss the dip between two
  pushes. It reaches Dart as `shake` on `shenavar/platform`.
- Dart: the store counts shakes (`Store.shakes`); the app root (`app.dart`, so the login page too) opens the report if
  «تکان بده و گزارش بده» is on (prefs `shake_report`, **on by default**, Settings → «گزارش مشکل»), no report is open,
  and the app isn't in the intro. The picture is taken first (a `RepaintBoundary` around the whole app), so the sheet
  isn't in it.
- The sheet («گزارش مشکل», `lib/ui/report.dart`): what goes («لاگ‌ها، ترددهای دو ماه اخیر، توضیحت و تصویر این صفحه؛ رمز
  و نشست در فایل نیست»), «چه شد؟» (multi-line), the picture's thumbnail with «تصویر این صفحه هم برود» (on), and
  «آماده کردن و فرستادن…». The address (the desktop's `diagnostics_email`) is filled in by mail apps from the share.
- The zip is the desktop's own (`app_core::diagnostics::prepare`, through `mobile-ffi`'s `report`): `summary.txt`,
  status, config, policy, attendance, `screenshot.png`, the redacted logs. Written in the app's own folder
  (`<core dir>/reports/`, the last three kept). Then the system's share sheet with the zip, the subject and the body
  (Android `ACTION_SEND` through a `FileProvider`, the address prefilled for mail apps; iOS `UIActivityViewController`).
  Shenavar sends nothing itself, as on the desktop: the user picks mail, Telegram or anything else, and sends.
- Also reachable without shaking: Settings → «گزارش مشکل».

### 2. Quick actions on the app icon

Long-press the icon (Android shortcuts, iOS Home Screen quick actions): «یادداشت ورود», «یادداشت خروج», «تقویم», «تراز».

- Android: dynamic shortcuts set by `MainActivity` (API 25+), each carrying this install's launch token, like the
  widgets' taps (`ShenavarWidgets.actionOf`), so no other app can fire them.
- iOS: `UIApplication.shortcutItems` set by the app (so only it can define them), handled on a cold start
  (`connectionOptions.shortcutItem`) and while running (`windowScene(_:performActionFor:)`).
- Dart: the store's launch actions grow `note_in` and `calendar`. Noting goes through `noteNow` (the tray's checks; local
  only, never sent), and its refusal or success is a toast, as from the widget.

### 3. Tap the current tab again to go to the top

iOS and Android both: tapping the tab you are on scrolls its page to the top (`TabPage.retap`, bumped by
`Shell` when the glass tab bar reports the tab already shown; `TabPage` animates its own scroll back when it is the one
shown).

### 4. Android's back

On a tab other than Today, back goes to Today first; on Today, back leaves the app as usual. A panel that handles back
itself (the calendar's day) keeps it.

## Not built

- App lock with fingerprint or Face ID: needs a plugin or the activity type changed; offered, not built.
- An open-source licenses page: Flutter lists its packages, but not the Rust core's crates or the bundled font, so the
  list would be partial. Offered, not built.
- Long-press menus on calendar days (the desktop's right-click menu): the day panel has the same actions a tap away.
