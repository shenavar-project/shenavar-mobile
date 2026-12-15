/// The phone app's own version (asked 1405/09/17: "the versioning is different of desktop version, so keep
/// this in mind"). It is not the desktop's: the phone is released on its own, and the core it carries
/// reports the desktop checkout's version (`Status.appVersion`), shown second as the core's.
///
/// Kept equal to pubspec.yaml's `version` (`appVersion+appBuild`) by `test/version_test.dart`; bump both
/// on release, and rename CHANGELOG.md's «نسخه بعد» to this version and the date.
library;

const appVersion = '1.0.1';
const appBuild = 3;
