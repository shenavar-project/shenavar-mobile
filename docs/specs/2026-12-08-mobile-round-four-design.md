# Phone, fourth pass: skin icons, one guide, the queue's count, widgets, its own version

Asked 1405/09/17 (verbatim): "Add the skin-matched alternate icons too, Also do everything you can with remaining tokens
too. And also for info in all pages, make it one, And when you press add to queue, show a notification number to of
that icon that have in queue request too. do your best. And fix the widgets too, the widgets seems doesn't working right
now, also the versioning is diffrent of desktop version, so keep this in mind too."

## 1. The phone's own version

The phone app is versioned on its own (pubspec `version`, now 0.1.0+1), not as the desktop (0.5.1). The core it carries
is built from the desktop checkout, so it reports the desktop's version: that is the core's version, shown second.

- `lib/version.dart`: `appVersion`, `appBuild`; a test fails when they drift from pubspec.yaml.
- About: «نسخه ۰.۱.۰ (۱)» and, under it, «هسته‌ی محاسبه ۰.۵.۱، همان Shenavar رایانه».
- «تغییرات» (About): the phone's own CHANGELOG.md, bundled, its «نسخه بعد» shown as «این نسخه». After an update
  (prefs `seen_version` older than `appVersion`) a sheet shows that version's «تازه‌ها» once; a fresh install has the
  intro instead and only records the version.
- «گزارش مشکل»: the report says which app it came from: `mobile-ffi`'s `report` takes `client`
  («Shenavar Android 0.1.0 (1) · …»), and `app_core::diagnostics::Extra::client` puts it in the body above the core's
  line (desktop: none, unchanged).
- Release (phone CLAUDE.md): bump pubspec and `lib/version.dart` together, rename «نسخه بعد» to the version and date.

## 2. One guide

The profile sheet listed five guides («راهنمای صفحه‌ها»: one per tab) and Settings had a sixth («راهنما»: colors,
rules, gestures). Now one «راهنما» (`lib/ui/info.dart`, `GuidePage`): every tab's note as a section, in the tabs'
order, then the colors once, the day's rules from the core, the gestures. One row on the profile with one dot until it
is opened; Settings' «راهنما» opens the same page.

## 3. The queue's count

«افزودن به صف» puts a number on the icon that leads to the queue, in the accent (a count of waiting work, not a
problem, so not red), springing in and bumping when it changes:

- phone: the «درخواست‌ها» tab; with «درخواست‌ها داخل تقویم» on, the calendar tab and its «درخواست‌ها» button;
- desktop: the sidebar's «درخواست‌ها» and «درخواست‌های من»'s «درخواست تازه» icon; with the experiment on, the
  sidebar item is hidden and the queue pill at the window's foot already shows the count, so nothing more there.
The count is the requests waiting (a day off and its pair count as their requests).

## 4. Widgets

Seen on the emulator: signed in to the demo, every widget said «وارد Shenavar شو». That was deliberate (the demo runs on
the mock's clock) but reads as broken. And a load that failed wrote "signed out" over the last good lines.

- The demo's figures show, marked «نمایشی» (the small line and the balance's period), without the countdown (the demo's
  clock isn't the phone's).
- A load that fails keeps the widgets' last lines; only signing out writes "signed out".
- Checked against the mock as a real system (the phone signed in to the host's mock at 10.0.2.2), not only the demo:
  ring, leave time, balance and the «یادداشت خروج» button shown; with the mock stopped, the lines stayed. A tap on the
  widget opens Today (in the demo); the «یادداشت خروج» tap itself wasn't re-run this round (its code is unchanged).

## 5. Skin-matched icons

«ظاهر» → «آیکون برنامه»: «هم‌رنگ سبک» (prefs `icon_follows_skin`, off). On, the app's icon is the skin's: the same clock
on a wave, in the skin's colors (a gradient tile and a glyph; terminal's green on black, chrome hearts' silver on
graphite, Windows 98's teal). Colors only, as the skins: no logo or asset of a brand. A preview shows the icon to come.

- Icons made by `make icons` from `scripts/skin-icons.json` (one entry per skin: top, bottom, glyph); the app's preview
  reads the same table (`lib/theme/app_icons.dart`; a test keeps the two equal).
- iOS: an `AppIcon-<skin>` set per skin (any, dark, tinted, single-size), listed in
  `ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES`; `setAlternateIconName`. iOS confirms each change with its own
  message, so the change is made once, when «ظاهر» closes (or when the switch is flipped), not on every skin tapped.
- Android 8+: an `activity-alias` per icon (`.IconDefault` enabled, the others not); the switch is applied when the app
  leaves the screen (Android may close an app whose launcher entry changes under it), and the icon's quick actions are
  published again for the new entry. Below Android 8 the row says it isn't available.
- At startup the app sets the icon again if it differs from the setting (a reinstall resets it).

## 6. Also

- «قفل برنامه» (Settings → همگام‌سازی و امنیت; prefs `app_lock`, off): the phone's own lock (fingerprint, face or the
  screen lock) when the app opens and when it comes back after a minute away. Native, no plugin: Android 10+
  `BiometricPrompt` with the screen lock allowed (needs `USE_BIOMETRIC`; below, the keyguard's confirm screen), iOS `LocalAuthentication`
  (`deviceOwnerAuthentication`). While locked the app draws a blurred cover; nothing is read or sent. Turned on only
  after one successful unlock (so a phone without a lock can't lock itself out); offered only where the phone has one.
- «مجوزها» (About): the open-source parts and their licenses: Flutter's packages (from the license registry), the Rust
  crates the core is built from (`scripts/make-licenses.py` → `assets/licenses/rust.json`: name, version, license, from
  `cargo metadata`), and the Vazirmatn font (OFL).

## Not changed

The calendar's long-press menu was already there (the report's "not built" was wrong). Notifications for decisions,
sync and birthdays stay desktop-only: the phone reads nothing while it is closed.
