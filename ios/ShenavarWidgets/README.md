# iOS: the core, the widgets and the Live Activity

None of this has been built yet: this project's machine is Linux, and iOS needs a Mac with Xcode. The
Swift is written against the iOS 17 SDK and the Flutter 3.50 embedding (UIScene, implicit engine).
The release workflow's macOS run is its first test (docs/release.md); fix what Xcode reports here and in
`ios/Runner/AppDelegate.swift`.

## Building

```sh
make ios-core     # the core: ios/Frameworks/{iphoneos,iphonesimulator}/libmobile_ffi.a (git ignores them)
make ios          # the release build, unsigned; or open ios/Runner.xcworkspace
```

The Xcode project is already wired, by `scripts/ios-project.rb` (`make ios-project`; any OS, with the
xcodeproj gem; safe to run again). It did what used to be clicked through here:

- **Runner** links the core whole (`-force_load $(PROJECT_DIR)/Frameworks/$(PLATFORM_NAME)/libmobile_ffi.a`,
  with Security and CoreFoundation, which its crates use) and keeps its symbols (`STRIP_STYLE = non-global`):
  nothing in Swift calls the core, Dart looks its two functions up at run time (`DynamicLibrary.process()`),
  so without these the app says it can't find `shenavar_call`. It has `Runner/Runner.entitlements` (the app
  group) and `Runner/PrivacyInfo.xcprivacy`.
- **ShenavarWidgets**, the WidgetKit extension (bundle id `ir.shenavar.shenavar.ShenavarWidgets`, iOS 16.1+ for
  the Lock Screen widgets and the Live Activity; the app stays at 15.0): this folder's two Swift files, its
  `Info.plist` (version from Flutter's, as App Store Connect wants the app's), `ShenavarWidgets.entitlements`,
  `PrivacyInfo.xcprivacy` and the Vazirmatn Regular and Bold cuts (`UIAppFonts`). Embedded in Runner before
  "Thin Binary" (after it, Xcode 15+ reports "Cycle inside Runner").
- Signing is automatic for a Mac with an Apple account; the release workflow switches the Release builds to
  its distribution certificate and profiles on its own checkout (`scripts/ios-signing.rb`).

Both targets read and write the widgets' lines in the app group `group.ir.shenavar.shenavar` (`WidgetLines`
in `AppDelegate.swift`, `Lines.read()` here). Without the group in the signing, the app works and the widgets
show «وارد شناور شو».

If the wired project ever needs redoing by hand: File → New → Target → Widget Extension (`ShenavarWidgets`,
"Include Live Activity", no configuration intent), replace its Swift with this folder's two files, add App
Groups to both targets, link the core and set Strip Style as above.

`Runner/Info.plist` already has `NSSupportsLiveActivities` and the `shenavar://` scheme the widgets'
taps use (`shenavar://today`, `shenavar://balance`, `shenavar://note_out`, each with this install's
token, `?t=…`: the app takes an action only with it, since any app or page can open the scheme).

## What each piece does

- `AppDelegate.swift`: the channel `shenavar/platform` (as Android's `MainActivity`): `info` (the app's
  folder and the device key from the Keychain), `widget` (the lines into the app group, then the Live
  Activity started, updated or ended), `launch` (what a tap asked for), `schedule` and
  `notify_permission` (the leave-time reminders).
- `ShenavarWidgets.swift`: small «امروز» (the ring and the leave time), medium «امروز» (the headline,
  the entry and the time left counting down, the balance, «یادداشت خروج»), small «تراز», and the Lock
  Screen's circular, rectangular and inline ones. A timeline entry now and at the leave time; a new
  timeline after midnight, when yesterday's lines give way to «شناور را باز کن تا امروز را ببینی».
- `ShenavarActivity.swift`: the Live Activity of artboard 10, on the Lock Screen and in the Dynamic
  Island; past the leave time it counts the overtime. `ShenavarActivityAttributes` is defined twice (here
  and in `AppDelegate.swift`) so Runner builds before this target exists; keep the two identical.

Nothing here computes a figure or sends a request: the widgets and the Live Activity show the lines
the app wrote from the core, and «یادداشت خروج» only opens the app, which notes the time on the phone.
