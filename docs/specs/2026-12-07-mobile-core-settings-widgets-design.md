# Shenavar mobile, second pass: the core on the phone, real settings, the desktop's features, widgets

Asked 1405/09/16 after the first mobile build: "Add settings, implement more features, make it simple,
follow Apple guidelines for UI/UX, and match with current decisions with desktop app, the desktop app is
baked and have some users … Implement widgets too."

## The core runs on the phone

The first build drew the desktop core's answers saved as JSON (`DemoApi`) or asked `dev-api` on a
computer. Neither can change a setting and recompute, which is why its settings were read-only. Now the
phone runs `app-core` itself: `crates/mobile-ffi`, a C library (Android `.so`, iOS static library) with one
call, `shenavar_call(method, json)`, whose methods are the Tauri commands' own names and arguments
(`app/src/commands.rs`), calling the same `AppCore` functions. So every rule, decision and figure is the
desktop's, and a setting changed on the phone recomputes everything.

- **Real use**: the phone signs in to the system itself (the new system or the old site), from the office
  network like the desktop. Data in `<app files>/core`.
- **Demo**: `mock-elmosanat` runs in the same process on loopback (sim mode, its fixed "now" of
  1405/07/19 14:12), in `<app files>/demo`, cleared each time; it can't reach a real server. Personas
  `leaves`, `missing`, `telework`, `punctual`, `late`, `multi` sign in with `demo`. Requests filed in the demo
  go to the mock and wait there, as in the desktop's dev runs.
- **Password**: kept by the core in its encrypted file, as on Linux without a keyring, but the file's key
  is a random device key wrapped by Android Keystore (iOS: the Keychain), never derived from a guessable
  id. `AppCore::open_with_secrets` takes that store. The password is never in Dart's storage or logs.
- **Calls** run on a background isolate; the UI never blocks. `DemoApi`, `DevApi`, the bundled demo JSON
  and `scripts/mobile-demo-data.sh` go: one path, the core. Widget tests load the host build of the same
  library (`cargo build -p mobile-ffi`), so they exercise the real core too.
- **Android ABIs**: arm64-v8a (phones) and x86_64 (emulator), built by `make mobile-core` with the NDK
  installed here; the APK is limited to those two (`abiFilters`), so no ABI lacks the core.
- **iOS**: the same crate as a static library (`aarch64-apple-ios`, `-sim`) in an xcframework, built on a
  Mac by `scripts/mobile-core-ios.sh`; Dart finds it with `DynamicLibrary.process()`. Unbuilt here.

## Simpler screens (HIG review of the first build)

- Settings shows only what works on the phone, and every control in it works (`settings.md`: minimize
  settings; a control that does nothing confuses). No in-app theme switch: the phone follows the system's
  appearance (`settings.md`: don't duplicate system-wide settings). No Face ID row until it exists.
- Each tab's toolbar gets the desktop's «i» button (decision 1405/08/26): the screen's short note, the
  legend moved there. Calendar and Balance lose their always-on legends; the screens get shorter.
- Today: one hero (headline, ring), the day's punches with one primary button, then only lines that need
  action (remote day not in the system, the women's day, birthdays, today's occasion). «زمان» goes: its
  figures are in the hero's subline and the day's details (traceable there, with the formula).
- Problems: no filter (two groups and a handful of items are already grouped by section).
- Login: system address, personnel number, password, «ادامه»; «نسخه نمایشی» as a secondary button with
  the personas in an action sheet. No developer address on it.

## Settings (iOS Settings pattern: a grouped list that drills into pages)

Each row is the core's own setter; each page animates in.

- Account card → «حساب»: the profile (پست سازمانی، گروه کاری، قسمت، تاریخ تولد، تماس، پست الکترونیکی; only
  rows with a value), the system's address, «خروج از حساب» (with a confirmation).
- «محاسبه و دورکاری»: remote weekdays (a checked list), one-off remote dates (add with a date picker, swipe to
  delete), the remote-day reminder, «شروع دوره» (ماه شمسی / دوره سامانه / روز دیگر with a stepper),
  «ثبت سریع» entry and exit (time pickers, entry from 07:30), «علت درخواست» (text, up to 100, empty = default),
  «ثبت روز دورکاری» (ورود و خروج / ماموریت; only while the system files missions), «منطقه زمانی» (خودکار or a
  fixed offset).
- «قوانین»: every rule of `RuleSetDto` with its default and «بازگشت به پیش‌فرض» when it differs; saved
  through `set_rules` (the core's `policy::validate` refuses times out of order, shown under the row).
- «اعلان‌ها»: «ساعت رفتن» (a local notification at the leave time Today computes, scheduled on the phone),
  the heads-up minutes before, «تولد خودم», «کارت تولد همکاران», the women's day (on, remind, days before).
  The desktop's background ones (decisions, colleagues' birthdays, sync failures) need background sync,
  which the phone doesn't do, so they aren't listed; the phone syncs on opening, on pull-to-refresh and when
  it comes back to the foreground.
- «همگام‌سازی و امنیت»: «بستن نشست دیگر», «پذیرفتن گواهی بدون بررسی» (asks first; while on, every screen warns,
  as the desktop does).
- «راهنما» (the colors, the rules in effect, the gestures), «درباره». No «تغییرات»: CHANGELOG.md is the
  desktop's (title bars, Excel, the tray) and would mislead on a phone.

Left out as desktop-only: tray, start at login, title bar, skins, the secret room's sounds, experiments,
Excel import/export and the period report (files), the problem report.

## The desktop's features, on the phone

- Request form: «ورود/خروج دستی», «مرخصی ساعتی», «مرخصی روزانه» with a «نوع مرخصی» picker from the system's
  `leave_types` (one item for the whole-day kinds, 1405/08/26 and 1405/09/07), «اضافه‌کار» only while
  `can_overtime`, «ماموریت» only while `can_mission`. Daily kinds take a range (until). Reason/note as on
  the desktop.
- Confirm sheet (`send.dart`, the only path to `submit`): change a time, make a day a daily leave (when both
  times are new), leave a row out; every change re-checked by `preview_requests` (each request's check, each
  period's balance before → after); «ارسال دورکاری به‌صورت ماموریت» for remote days while `can_mission`;
  «فرستادن توضیح به سامانه» (off by default); sends one at a time; an edit sends the new request and withdraws
  the old one only after the new one is in; «ارسال دوباره» resends only what didn't reach the system. A batch
  that withdraws is refused while `can_withdraw` is false.
- «درخواست‌ها»: leave balance, pending / rejected / approved, the period's missions, the overtime archive;
  swipe a pending row for «ویرایش» (`can_modify`, or a new request then withdrawal) and «پس گرفتن»
  (`can_withdraw`), each through the confirm sheet.
- Day details: notes on any day up to today (1405/09/14), a pending manual punch or single-day leave edited
  or withdrawn there (1405/09/16), the timeline, the formula and the system's figure.
- «ثبت سریع» from Calendar and Problems (the core's `quick_fill`), into the confirm sheet.
- Today: noting now (arrival/departure, the tray's rules), today's occasion, birthdays (the user's own
  celebration; a colleague's card with a ready greeting and «کپی پیام»), the women's day reminder with a
  button to the leave form, remote days noted but not in the system with a button to send them.
- The session-taken question at login when «بستن نشست دیگر» is off.

## Widgets

From artboard 11 (`docs/ui/mobile/`, «ویجت‌ها»). The app writes the figures (already formatted, Persian
digits) after each load; a widget never calls the core and never sends anything.

- Small «امروز»: the ring (worked of the required day) and the leave time.
- Medium «امروز»: «ساعت … می‌توانی بروی», the entry, the time left counting down by itself (a system
  chronometer, not refreshes), the period's balance; a «یادداشت خروج» button opens the app and notes now
  (local, like the tray), never sends.
- Small «تراز»: the period's balance, the catch-up per day, the days with problems.
- A tap opens the matching tab. Android: `AppWidgetProvider`s (RemoteViews), light and dark. iOS: WidgetKit
  sources (the same three plus the Lock Screen's circular and rectangular) and the Live Activity of artboard
  10, in `ios/ShenavarWidgets/`, with the steps to add the extension target in Xcode; unbuilt here.
