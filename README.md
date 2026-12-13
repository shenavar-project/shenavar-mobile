# Shenavar for Android and iPhone

[فارسی](README.fa.md)

The phone app of [Shenavar](https://github.com/shenavar-project/shenavar-desktop), the attendance companion for
Elm-o-Sanat: when you can leave today, the period's balance, what needs fixing, and the requests to fix
it. Persian, right to left, the Jalali calendar, the iOS look with Liquid Glass on both platforms.

<p align="center">
  <img src="docs/screenshots/today.png" width="24%" alt="Today: when you can leave, the ring of time worked">
  <img src="docs/screenshots/calendar.png" width="24%" alt="The period's calendar">
  <img src="docs/screenshots/balance.png" width="24%" alt="The period's balance and the catch-up a day needs">
  <img src="docs/screenshots/problems.png" width="24%" alt="What needs fixing, grouped">
</p>

- **Today:** when you can leave with no deficit, the ring of time worked, your arrival noted with one tap while
  the device's punch hasn't reached the system, a reminder before it's time to go.
- **Calendar, balance, problems:** each day in its status color, the period's balance with the catch-up a
  day needs, what's missing and the request that fixes it.
- **Requests:** manual in/out, leaves and missions, sent only from one confirm sheet after you press it.
- **Widgets** on the home screen (today, the balance, this week as icons), the Lock Screen and, on iPhone, a
  Live Activity for today's leave time. The desktop's 17 skins, light or dark.
- **Sign in** with your password, or scan the QR code the desktop app shows (same network).
- **«نسخه نمایشی»:** try everything with made-up people, anywhere; nothing leaves the phone.

It is native: Dart compiled ahead of time and drawn by Flutter's own engine with the Cupertino widgets. No
web view.

## Compatible Elm-o-Sanat versions

Shenavar is not made by or affiliated with Elm-o-Sanat. It talks to the system the way its own web pages do:

| System | Version | What works |
|---|---|---|
| The new system (web app with a JSON API, usually at `es.…`) | 3.0 (build code 0.5, published 1405/05/26) | everything: reading, and filing manual punches, leaves and telework missions |
| The old site (ASP.NET WebForms) | 1400.0.1.3 | reading; requests are built but not yet tried on a real server |

Another version may answer differently; if something reads wrong, shake the phone: «گزارش مشکل» makes a
report to send. Both systems answer only on their organization's network.

## Install

From [Releases](https://github.com/shenavar-project/shenavar-mobile/releases/latest):

- **Android** (7.0 or later): `Shenavar_<version>_android.apk`. Allow installs from your browser or file
  manager once. Installed copies update themselves from the releases page (a line on Today when a version is
  out; nothing installs without your press).
- **iPhone** (iOS 15 or later; the widgets and the Live Activity from iOS 16.1): `Shenavar_<version>_ios_unsigned.ipa`, which you sign with your own Apple ID
  and install with [Sideloadly](https://sideloadly.io) or [AltStore](https://altstore.io). They keep the app
  group the widgets need. A free Apple ID's signature lasts 7 days; install again (or let AltStore refresh it).

## The core is shared

The phone runs the same Rust core as the desktop app: `core/`, a git submodule
([shenavar-project/shenavar-core](https://github.com/shenavar-project/shenavar-core)), whose `crates/mobile-ffi` puts
`AppCore` behind one C function, `shenavar_call(method, json)`. Every figure on screen comes from it; Dart
only formats and draws.

- **Real use**: the phone signs in to the attendance system itself, from the organization's network.
- **The password** stays in the core's encrypted file, keyed by Android Keystore or the iOS Keychain.
- **Requests** go only from the confirm sheet (`lib/ui/send.dart`), after its button.

## Building

```sh
git clone --recurse-submodules https://github.com/shenavar-project/shenavar-mobile.git
# or, after a plain clone:
git submodule update --init
```

Git 2.42 or later (the repos use SHA-256 object names), Flutter 3.50, JDK 21, the Android SDK with NDK 30, and Rust stable. The Makefile looks for them in
`~/flutter`, `~/jdk21` and `~/Apps/Android` (`MOBILE_ENV` sets the paths and this project's package mirrors;
`make … MOBILE_ENV=` uses your own setup instead).

```sh
make check           # analyze, every screen in a widget test on the real core, compile
make shots           # every screen, light and dark, as PNGs in build/shots/
make android-debug   # the core for arm64 and x86_64, then the debug APK
make android-release # the release APK (SHENAVAR_DEFAULT_SERVER=… in the environment fills the login's address)
```

iOS needs a Mac with Xcode: `make ios-core`, then `make ios` (unsigned) or Xcode. Releases, signing and the
secrets: [docs/release.md](docs/release.md).

## Layout

```
core/                     the shared core (submodule): rules, adapters, mock, AppCore, mobile-ffi
lib/
  main.dart, app.dart     CupertinoApp, fa-IR, RTL, the theme and skin
  core/fa.dart            Persian digits, clocks, spans, the balance's sign flip, names
  data/                   the core through dart:ffi on a background isolate, its methods, the DTOs, the updater
  state/                  one store (the session, each tab's data, the widgets' lines, the reminders); prefs
  theme/                  the tokens, Liquid Glass, the desktop's skins, the app icons
  ui/                     one file per screen or sheet; send.dart is the only place that sends
test/                     every screen, light and dark, at 390×844, on the real core
android/                  MainActivity (channel, Keystore), the widgets, the reminders
ios/                      AppDelegate (channel, Keychain, notifications), the WidgetKit widgets and Live Activity
docs/                     the iOS artboards, the specs, releasing
```

## Privacy

- The password stays on the phone, in the core's encrypted file; never in a log or a report.
- Noted times stay on the phone and are never sent by themselves.
- A problem report (shake the phone) is a zip you share yourself; Shenavar sends nothing by itself.
