# The phone app's own repo, its icon, and the widgets finished

Asked 1405/09/17: "continue your work, also I think it's better to separate both projects as two different
repos, one for desktop and one for mobile", then "don't forget about adding logo too".

## Two repos

- `shenavar` (desktop) keeps the core and `crates/mobile-ffi`, the bridge the phone loads (asked: "Desktop
  repo"): the desktop's `make ci` keeps it compiling whenever the core changes.
- `shenavar-mobile` (this repo, local only for now, asked) holds the Flutter app, the Android and iOS
  projects, the artboards (`docs/design/`) and the phone's specs. It builds the bridge from a checkout of
  the desktop repo beside it (`SHENAVAR ?= ../shenavar`): `make host-core` for the widget tests,
  `make mobile-core` for the APK, `scripts/core-ios.sh` on a Mac.
- Nothing mobile had been committed in the desktop repo, so the move carried no history. The desktop's
  Makefile lost its mobile block, its CHANGELOG the phone's lines (now in this repo's CHANGELOG.md), and
  its CLAUDE.md names `crates/mobile-ffi` and points here.

## The icon

The desktop's icon (a clock floating on a wave, blue to teal) everywhere: `scripts/make-icons.py` takes
`assets/brand/source.png` apart (the gradient fitted as a linear function, the glyph's coverage solved
against it) and makes the iOS AppIcon set (full bleed, opaque), the iOS launch image, Android's adaptive
icon (gradient background, glyph foreground, the glyph again as the themed monochrome layer; the tile at
72 dp leaves the glyph 32.7 dp from the center, inside the 33 dp safe circle), the legacy icon, the
pre-Android-12 launch mark, the notification's white glyph, and the in-app mark (`ShenavarMark`, login and
About, with iOS's continuous corners).

## Widgets and reminders, native side

- Android: `Widgets.kt` (three `AppWidgetProvider`s drawing what the app wrote; a ring drawn on a bitmap;
  a chronometer for the time left, shown only where the phone writes Persian digits, since it can't be
  told to; a redraw at the leave time; lines older than today say «شناور را باز کن تا امروز را ببینی»),
  `Reminders.kt` (exact alarms where allowed, inexact otherwise, restored after a restart; channel
  «ساعت رفتن»), `MainActivity` (`schedule`, `notify_permission`). Checked on the emulator (API 30).
- iOS: `AppDelegate.swift` (the same channel: Keychain device key, notifications, the app group, the Live
  Activity), `ios/ShenavarWidgets/` (WidgetKit and ActivityKit sources, the Xcode steps). Unbuilt: no Mac.
- A widget's or notification's action is taken only with this install's random token (Android: an extra
  no other app can read; iOS: `?t=` in the `shenavar://` link), since the activity and the scheme are
  open to other apps and pages.
- «یادداشت خروج» shows only where the core would take it (the tray's rule: a work day the system has no
  punch for yet, with an arrival noted). Today's note buttons follow the desktop's `ask_times` the same
  way: found on the emulator, where a day with a device entry offered a note the core then refused.
- The demo writes nothing to the widgets, the Live Activity or the reminders (its day runs on the mock's
  clock, so its leave time isn't today's: the emulator had a real alarm for the demo's 17:07). Signing out
  cancels the reminders. Permission to notify is asked once, the first time a reminder is scheduled.
