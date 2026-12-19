# The profile icon's dot: online, offline, do not disturb (1405/09/28)

Asked (both apps): "if I'm online and connected to the network, add to my profile icon a little green circle that
shows I'm online, if I'm not, show empty circle, and if my do not disturb is enabled too, show red circle."

Settled with the user the same day: "online" is **the system answers** (it does only on the office network), and
"do not disturb" is **both** a switch of Shenavar's own and the device's Do Not Disturb, where it can be read.

## What the dot says

On the profile icon's lower corner (the end side: left in the right-to-left page), a small circle ringed in the
page's color, so it reads on any skin:

| Dot | When |
|---|---|
| red, filled | «مزاحم نشو» is on (Shenavar's), or the device's Do Not Disturb is on where Shenavar can see it |
| green, filled | signed in and the last contact with the system worked |
| empty (a gray ring) | signed out, never reached yet, or the last contact failed (outside the office, no network) |

Red wins over green. The colors are the status colors (approved green, rejected red): they don't change with a
skin. A change animates (the dot scales and fades from one to the other; still under reduced motion). The icon's
accessibility label (and the desktop's tooltip) says it in words: «به سامانه وصلی», «به سامانه وصل نیستی»,
«مزاحم نشو روشن است».

## Online (the core)

- `AppCore` keeps `reachable: Option<bool>`: true when a call that goes to the system (sign-in, sync, sending,
  withdrawing, `ping`) got an answer, false when it failed for the network (`ProviderError::Network`: no route,
  timeout, certificate), unchanged by anything else (a local error, a report). None until the first try and after
  signing out. `StatusDto.reachable` carries it (new field, `#[serde(default)]`).
- `ping`: the connection test of the saved address, without signing in or looking the user up (one GET of the
  login page); sets `reachable` and returns the status. The apps call it every five minutes while their window or
  screen is in front, and on coming back; syncs update it in between.

## Do not disturb

- **Shenavar's own**: config `do_not_disturb` (off), `StatusDto.do_not_disturb`, `set_do_not_disturb(on)` (core,
  Tauri command, `mobile-ffi`). Per install: the QR sign-in doesn't carry it. While on, Shenavar shows no
  notification of its own: the desktop's `reminder::notify` (reminders, decisions, a failed sync, birthdays, the
  update notice, which then waits) returns early, while `reminder::tell`, the answer to something the user just did
  (a note from the tray, a batch sent in the background), still shows; the phone schedules no reminders (and cancels
  those scheduled). Turning it off brings them back from the next schedule.
- **The device's**, shown only (the device silences its own notifications):
  - Android: `NotificationManager.currentInterruptionFilter` other than "all", read on the channel
    (`device_quiet`) and pushed when it changes (`ACTION_INTERRUPTION_FILTER_CHANGED`).
  - Linux: the running notification server, by its name (`GetServerInformation`), asked its own way: dunst
    (`dunstctl is-paused`), mako (the `do-not-disturb` mode), SwayNotificationCenter (`swaync-client -D`), GNOME
    (`show-banners` false), else the spec's `Inhibited` property (KDE Plasma); the desktop's `device_quiet` command
    (`app/src/quiet.rs`), asked with each ping and when the window gets the focus.
  - Windows: notifications turned off for all apps (`NOC_GLOBAL_SETTING_TOASTS_ENABLED` 0). Focus Assist and
    Windows 11's Do Not Disturb have no public API and aren't read.
  - iPhone and macOS: not read. iOS tells an app its Focus only with Apple's Communication Notifications
    capability and a permission; that needs the capability on the App ID and in every signing profile (the release
    workflow's and sideloading's), so it waits for the user's go-ahead. macOS has no public API.
- Where: the phone's profile sheet has «مزاحم نشو» (a switch; under it, when the phone's own is on, «مزاحم نشوی
  گوشی روشن است»); the desktop's profile menu has the same switch, and Settings → اعلان و صدا too.
