# Swipes, periods ahead, icon choice, iPhone widgets and shake (1405/09/21)

Asked on 1405/09/21:

- "The calendar doesn't go to the next month, only shows azar, and not the next months."
- "In the تراز page, the calendar show previous period too."
- "The widgets doesn't work on the iphone."
- "Add animations everywhere, include icons I move and drag them, and movable all pages for every page, for
  example in the calendar page, on the calendar, when I move my finger left to right, the calendar go to next
  month, and when I move my finger same direction under the calendar page, go to تراز page."
- "Shake screen to submit report doesn't [work] too."
- "Add icon selection in the settings too, also add icons for all themes, for xmas, add Santa Claus hat too."

Answers to questions asked on the way: installed on the iPhone with Sideloadly; the widgets say «وارد شناور شو»;
the icons meant are the tab bar's; the shake fails on the iPhone.

## Periods

**Cause.** `Store.todayPeriod` was today's Jalali month. With pay periods from the 21st (the user's desktop has
`period_start_day = 21`), 21 Azar already belongs to the period ending in Dey, which the core reports as
`status.period`. The phone ignored that field. It treated Azar as today's period, and the calendar's `_shift`
refused any month after it. تراز's list counted back from the same wrong period.

**Change.**
- `Status.period` is read.
- `todayPeriod` is `status.period ?? today's month`.
- A load that was showing today's period follows it into the new one.
- The calendar steps to any period, as the desktop's `PeriodNav` does (`shiftPeriod` is its `shift_month`).
- تراز has the calendar's arrows around its period name, which opens the list.
- The list has today's period (marked «اکنون»), the three after it and nine before it.

## Swipes

- **Direction.** In RTL a finger moving right brings what lies to the left: the next period, the next tab. This
  matches «دوره بعد»'s chevron and the tab bar's order (`swipeStep`).
- **`SwipeStep`.** A horizontal swipe over its child steps by one. The child follows the finger at 0.55 and
  springs back. 44 pt or a fling of 420 pt/s steps.
- **Where it is used.**
  - The calendar's month and the day panel's week strip.
  - تراز's chart, which shows the period's days just as the month shows them.
  - Each is deeper than the shell's recognizer, so it wins where it lies.
- **The shell.** A horizontal swipe anywhere else on a page moves to the tab beside it, by the bar's current
  `ids` (experiments hide tabs).
  - The page follows the finger and the neighbour comes in a screen's width behind it. At an end the page
    gives at 0.3.
  - 30% of the width, or a fling of 500 pt/s, switches; then the tab change is applied without a second
    animation.
  - It is off while the day panel is open (`Shell.chrome`).
  - Every tab keeps one wrapper (Offstage → TickerMode → IgnorePointer → Opacity → translate → scale) whatever
    its part, so no tab is rebuilt by a swipe.
- **Semantics.** Both detectors are excluded from semantics. A drag's scroll actions merged the whole page into
  one node, which the widget tests caught. VoiceOver and TalkBack use the tab bar and the arrows.
- **Transitions.** A period or week that changes slides in from its side, and the one leaving goes the other way.

## The tab bar's icons

- Under the lifted lens, an icon grows (up to +18%) and rises 3 pt toward it, eased by its distance from the lens.
- The tab picked gives a bounce: up 16% in 30% of 520 ms, then back with an elastic overshoot.
- No bounce under reduced motion.

## iPhone shake

- iOS's own shake gesture (`UIWindow.motionEnded`, `.motionShake`, the one "shake to undo" uses) calls
  `ShenavarPlatform.shaken()`.
- The accelerometer (two peaks over 2.5 g in 0.8 s) stays behind it.
- Both share the 2 s quiet time.
- Android is unchanged; there it works.

## iPhone widgets

**Cause.** The CI's iOS build had no certificate, so it was `--no-codesign`: no signature, no entitlements in
either binary. Sideloadly signs with what the binaries ask for, so neither target got the app group. Each then
used a private `UserDefaults(suiteName:)`, and the widget never saw the app's lines.

**Change.**
- **The workflow.**
  - The unsigned build is signed ad hoc with `Runner.entitlements` and `ShenavarWidgets.entitlements`
    (frameworks first, then the extension, then the app).
  - It checks that both signatures name the group.
  - It is packed as an `.ipa` (`Payload/Runner.app`).
- **`AppGroup` (both Swift targets, kept identical).**
  - It uses the built name if granted.
  - Otherwise it takes the granted groups listed in `embedded.mobileprovision` or AltStore's `ALTAppGroups`,
    preferring one that starts with the built name. A tool may add its team's id.
  - Without any group, the widget says «ویجت به داده‌های شناور دسترسی ندارد» instead of «وارد شناور شو».
  - The report's client line names the group, or `none`.

Not built or run here (no Mac): the next workflow run compiles it, and the phone shows whether it works.

## App icons

- **The picker.** `AppIconPage` comes from Settings (a row under «ظاهر») and from «ظاهر» itself.
  - It shows three icons a row, each drawn by `Mark.icon`, the one set ringed in the accent with a check.
  - The choices are «هم‌رنگ سبک» (the skin's icon with a brush), «اصلی», then every skin's icon in the skins'
    order.
- **The preference.** `app_icon`: `skin`, `default` or a skin id. The old `icon_follows_skin` on reads as
  `skin`.
- **When it applies.** A pick applies at once. «هم‌رنگ سبک» still follows a new skin when «ظاهر» closes.
- **The Santa Claus hat.** Christmas's icon wears one: `skin-icons.json`'s `hat`, mirrored in `skinHats`, in
  the icon's 512 grid.
  - It is a red body edged in white (the glyph's line style), so it reads on the red tile, with a white fur
    brim and pompom.
  - `make-icons.py` draws it on the light, dark and tinted iOS sets and on Android's foreground.
  - `MarkPainter` draws the same path.
  - A test keeps the two equal.
