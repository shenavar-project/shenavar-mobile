# Releasing the phone app

`.github/workflows/release.yml` checks, builds Android and iOS, uploads the iOS build to App Store Connect
(TestFlight) when it is signed, and drafts a GitHub release with the APK, `android.json` (what installed Android
copies read to update), the unsigned IPA (for people to sign and install themselves) and the version's CHANGELOG
section. It runs on a pushed tag `vX.Y.Z` (or by hand, as artifacts only). Nothing in it talks to Elm-o-Sanat.

## Once, before the first release

In this order:

1. **The core on GitHub.** The phone builds `core/crates/mobile-ffi` from the `core/` submodule
   (`shenavar-project/shenavar-core`), at the commit this repo records: push the core's commit before the tag that
   records it. The core repo must be SHA-256, like this one: GitHub makes that only in its web form («New
   repository» → the hash algorithm), never from the CLI or the API.
2. **This repo on GitHub**: `shenavar-project/shenavar-mobile` (the desktop is `shenavar-project/shenavar-desktop`), pushed
   1405/09/18.
3. **Secrets** (the repo's Settings → Secrets and variables → Actions):

   | Secret | What | Without it |
   |---|---|---|
   | `CORE_REPO_SSH_KEY` | only while the core repo is private: the private half of a read-only deploy key on `shenavar-core`. A new pair (`ssh-keygen -t ed25519 -N '' -f core-deploy`): GitHub refuses a key already on another repo, so the old desktop deploy key can't be reused; the same private half goes into the desktop repo's secret of this name. It never expires; the organization must allow deploy keys (Settings → Member privileges → Deploy keys). Once the core is public, delete it: `.github/actions/core` fetches over HTTPS without it | (private core) nothing builds |
   | `ANDROID_KEYSTORE` | the desktop's code-signing certificate, `shenavar-signing.pfx`, base64: the same value as the desktop's `WINDOWS_CERTIFICATE` (below, «Android's key») | the APK carries a throwaway debug key and stays out of the release |
   | `ANDROID_KEYSTORE_PASSWORD` | its password: the desktop's `WINDOWS_CERTIFICATE_PASSWORD` | |
   | `ANDROID_KEY_ALIAS` | leave unset: the workflow takes the keystore's one key (openssl names it `1`). Only for a keystore with several keys | |
   | `ANDROID_KEY_PASSWORD` | leave unset: a .pfx's key has the keystore's password. Only for a .jks whose key has its own | |
   | `IOS_CERTIFICATE` | the Apple Distribution certificate with its private key, as .p12, base64 | iOS is built unsigned, as an .ipa (the app group under an ad-hoc signature) for Sideloadly or AltStore; not in the release |
   | `IOS_CERTIFICATE_PASSWORD` | the .p12's password | |
   | `IOS_PROFILE_APP` | the App Store profile for `ir.shenavar.shenavar`, base64 | as above |
   | `IOS_PROFILE_WIDGETS` | the App Store profile for `ir.shenavar.shenavar.ShenavarWidgets`, base64 | as above |
   | `ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_P8` | an App Store Connect API key (role App Manager): its id, the issuer id, the .p8 file's text | the IPA is built but not uploaded (Transporter can upload it) |
   | `SHENAVAR_DEFAULT_SERVER` | the address the login starts with (`https://…`); a secret, not a variable, so the public repo's logs never show it | the login's address starts empty |
   | `SHENAVAR_REPORT_EMAIL` | where «گزارش مشکل» sends a report by default: an e-mail address | a report offers GitHub's issues and the share sheet |

   The core repo is `<owner>/shenavar-core`; another one is given to `.github/actions/core` as `repository`.

   The organization is on GitHub Free, where private repos can't read organization secrets: each one is set
   in this repo. The desktop repo's `docs/release-secrets.md` has all of them, both repos, with the commands.

### Android's key

The APK is signed with the desktop's code-signing certificate, `shenavar-signing.pfx` (the desktop repo's
`docs/signing.md`): one key for both apps (decided 1405/09/21). Android takes a .pfx as it is (PKCS12; Gradle and
`apksigner` read it; Android doesn't look at the certificate's *Code Signing* usage or its expiry), so there is
nothing to convert: the secrets are the desktop's, under Android's names. Each run writes the certificate's SHA-256
in its summary; it matches `openssl x509 -in shenavar-signing.crt -noout -fingerprint -sha256`.

Keep this exact .pfx and its password for good: Android installs an update only when it is signed with the same
**certificate** (not only the same key), so a lost or replaced one means every user uninstalls and installs again.
When the Windows certificate is renewed (`docs/signing.md`), only the desktop's `WINDOWS_*` secrets change: this
repo's `ANDROID_*` stay on this .pfx. (Android ignores the expiry; moving Android to a new key needs a key
rotation, `apksigner rotate`, which needs Android 9 and isn't wired.)

The certificate was replaced once, on 1405/09/22 (`CN=Shenavar, O=Shenavar Project`; the first one named a company,
asked to replace the one that named a company: "use anything else"). A phone with an APK signed by the first one
(the 0.1.0 draft) or by a debug key uninstalls it and installs the new one once; it signs in again.

For a local signed build, put `android/key.properties` (git ignores it) and run `make android-release`:

```properties
storeFile=/path/to/shenavar-signing.pfx
storePassword=…
keyAlias=1
keyPassword=…
```

`storeFile` is absolute or relative to `android/`; `keyPassword` is the same as `storePassword`; a backslash in
a password is written `\\`. `keytool -list -keystore shenavar-signing.pfx` shows the alias (it asks for the password).

### Apple

- A paid **Apple Developer Program** membership. Apple doesn't offer it in Iran (sanctions): the account has
  to be held where it is available. Without one there is no iOS release at all (TestFlight, the App Store and
  Apple Business Manager all need it).
- Developer portal → Identifiers: the App Group `group.ir.shenavar.shenavar`, and two App IDs,
  `ir.shenavar.shenavar` and `ir.shenavar.shenavar.ShenavarWidgets`, each with the *App Groups* capability set
  to that group (the widgets read what the app writes there).
- Certificates: an *Apple Distribution* certificate. From Keychain Access, export it with its private key as .p12.
- Profiles: one *App Store Connect* distribution profile per App ID, with that certificate. The workflow reads
  their names, UUIDs and the team from the files, and checks each is for the right app.
- App Store Connect: a new app with the bundle id `ir.shenavar.shenavar` and the name Shenavar; then the API key
  (Users and Access → Integrations).

## Each release

1. Bump `version` in `pubspec.yaml` and `lib/version.dart` together (a test checks). The build number after
   `+` must go up every time: App Store Connect refuses one it has seen, and Android's `versionCode` is it.
2. Rename CHANGELOG.md's «نسخه بعد» to `## X.Y.Z — <date>` (the workflow refuses a tag without that heading).
3. The core: the commit `core/` records is the one built. Move it (`git -C core pull`, then `git add core`) to the
   one you tested with, and push the core first.
4. `make check`, commit, `make tag`, then `git push origin main vX.Y.Z`.
5. Wait for the run. Review the draft release (its notes are the CHANGELOG section), then publish it.
   Publishing is what installed copies see: `releases/latest/download/android.json` then names this APK, with
   its SHA-256; installed Android copies see it on their next start or return to the app (at most every 6
   hours), as a line on Today and a row in «درباره».
6. In App Store Connect the build shows in TestFlight after Apple processes it. Add testers, or submit it.

## Updates

`lib/data/update.dart` reads `android.json` from this repo's latest published release
(`https://github.com/shenavar-project/shenavar-mobile/releases/latest/download/android.json`): the repo is public, so no
token. The release job writes the file into the draft (`scripts/update-manifest.py android …`: version, the
CHANGELOG section, the APK's download URL, SHA-256 and size), so nothing reaches a phone before the draft is
published; until the first one is, the address answers 404, which the app takes as "nothing newer". It downloads
the APK into the app's folder (`files/updates/`), `install_apk` (MainActivity) checks its SHA-256 and hands it to
Android's installer, which asks the user and refuses an APK signed with another key. The first time, Android asks
to allow installs from Shenavar (`REQUEST_INSTALL_PACKAGES`). Only release builds check (or one built with
`--dart-define=SHENAVAR_UPDATES=on`).

On iPhone only a sideloaded copy checks: one installed from the release's unsigned `.ipa` with Sideloadly or
AltStore carries a provisioning profile (`embedded.mobileprovision`), which App Store and TestFlight copies
don't (Apple updates those). It reads the same `android.json` for the version and its notes, says it once, and
its «صفحه‌ی دانلود» opens the latest release's page in the browser, where the `.ipa` is. Nothing is downloaded
by the app. So every published release must carry the `.ipa` (the workflow attaches it every time).

Phones on a build from before the updater (signed with the debug key), or one that read the old private
`shenavar-releases` with a token, need one manual install of a release; from then on they update themselves.

## Yours to decide (not set in the project)

- **Export compliance.** The app uses HTTPS and also its own ChaCha20-Poly1305 (the QR sign-in) and an encrypted
  password file. Until `ITSAppUsesNonExemptEncryption` is in `ios/Runner/Info.plist`, App Store Connect asks about
  encryption on every build (in TestFlight it waits as "Missing Compliance"). Which answer applies is a legal
  question, so it isn't set here.
- **App Review.** Reviewers can't reach the office network: put «نسخه نمایشی» in the review notes (any persona,
  password `demo`). App Store Connect also asks for a privacy policy URL and screenshots at its sizes
  (`make shots` makes 390×844 ones, for comparing with the artboards only).
- **How people get it.** TestFlight (a public link; external testers need a short beta review; a build lasts 90
  days), the App Store (it can be unlisted), or a custom app through Apple Business Manager.

## Not tried yet

Nothing on iOS has been built: this project's machine is Linux. The Xcode wiring (`scripts/ios-project.rb`), the
Swift, the iOS signing and the upload get their first test on the workflow's macOS runner (`macos-26`, Xcode 26).
The Android build and the checks are the same `make` targets as here, without this computer's mirrors: the workflow
points `pubspec.lock` at pub.dev, and Gradle skips the Aliyun mirrors when `CI` is set.
