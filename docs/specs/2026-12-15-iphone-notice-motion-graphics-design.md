# The iPhone's update notice, and more motion and drawings (1.0.1)

Asked 1405/09/24: "add the iphone notice too … for the both platforms, add more animations and graphics if you
can", before releasing 1.0.1 of both apps. The desktop's half is in its repo
(`docs/superpowers/specs/2026-12-15-motion-and-graphics-design.md`).

## The iPhone's update notice

Only a sideloaded copy hears of a new version: one installed from the release's unsigned `.ipa` with Sideloadly
or AltStore carries a provisioning profile (`embedded.mobileprovision`); App Store and TestFlight copies don't,
and Apple updates those. The channel's `sideloaded` answers it, asked once at the first check.

- The same feed as Android (`android.json` on the latest release): its version and notes. The APK's address is
  not needed.
- The same places: the toast with «ببین» once per version, Today's line, the top of Settings, «درباره»'s row.
- The sheet's button is «صفحه‌ی دانلود»: the channel's `open_url` opens the latest release's page in the
  browser (this repo's address only). The text says the `.ipa` is there, to install as last time with
  Sideloadly or AltStore. No Android text (installer, signature, «نصب برنامه‌های ناشناس») shows.
- Nothing is downloaded or installed by the app.

## Motion and drawings

The app already moves a lot (entrances, the ring's sweep and count, the balance counting, the tab bar's lens
and bounce, the boot mark). What is still plain:

1. **Pull to refresh draws the mark** (`PullMark`, `lib/ui/art.dart`), in place of the stock spinner: as the
   page is pulled, the clock's ring draws itself and the hands wind with the finger; while syncing the hands turn
   and the wave flows; when it ends it shrinks away with the pull's own collapse. The mark is `MarkPainter`'s
   glyph in the accent, no tile. Under reduced motion the ring follows the finger (that is not motion the app
   makes) and syncing shows the system's activity indicator.
2. **Drawn empty states** (`AllClearArt`, `EmptyTrayArt`): Problems' «همه چیز مرتب است» shows a calendar page
   that pops in, a check drawn across it and three sparkles that twinkle once (in green, the approved color);
   Requests' empty period shows a tray a sheet drops into (in the accent), above its line. Each plays once
   when it appears; under reduced motion the last frame shows at once.
3. **A burst when everything arrived** (`Burst`, `lib/ui/motion.dart`): in the send sheet, when every request
   arrived, a ring of small dots flies out of the server's tile once, in its color, as the check pops.

Every one is finite or ends with its state (the widget tests settle), and keeps still under reduced motion.
