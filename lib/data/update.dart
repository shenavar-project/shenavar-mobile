/// The updater (docs/release.md, «Updates»): `android.json` attached to this repo's latest published
/// release, read without a token (the repo is public). The release workflow puts it into the draft;
/// publishing the draft is the gate. Only release builds check (or one built with
/// `--dart-define=SHENAVAR_UPDATES=on`, to try it).
///
/// On Android the APK goes into the app's folder (`updates/`), its SHA-256 is checked, and Android's
/// installer takes it from there; Android also refuses an APK not signed with the installed app's key.
/// Nothing installs without the user's press.
///
/// On iPhone only a sideloaded copy (Sideloadly, AltStore: it carries a provisioning profile) checks,
/// and only to say a version came: it opens the release page, where the `.ipa` is, to be installed the
/// way this one was (asked 1405/09/24). App Store and TestFlight copies are updated by Apple.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../version.dart';

const _feed = 'https://github.com/shenavar-project/shenavar-mobile/releases/latest/download/android.json';

/// The latest published release's page: an iPhone's update is the `.ipa` there.
const releasePage = 'https://github.com/shenavar-project/shenavar-mobile/releases/latest';
const _tryIt = String.fromEnvironment('SHENAVAR_UPDATES') == 'on';

/// A newer version, as `android.json` names it.
class AppUpdate {
  const AppUpdate({
    required this.version,
    required this.notes,
    required this.url,
    required this.sha256,
    required this.size,
  });

  factory AppUpdate.fromJson(Map<String, dynamic> j) => AppUpdate(
    version: (j['version'] as String?)?.trim() ?? '',
    notes: (j['notes'] as String?) ?? '',
    url: (j['url'] as String?) ?? '',
    sha256: ((j['sha256'] as String?) ?? '').toLowerCase(),
    size: (j['size'] as num?)?.toInt() ?? 0,
  );

  final String version;

  /// The version's CHANGELOG section (`### group`, `- item`).
  final String notes;

  /// The APK's download address on the release (GitHub redirects it to its file host). Android only.
  final String url;
  final String sha256;
  final int size;
}

/// `a` is a later version than `b`: dotted numbers compared one by one ("0.10.0" > "0.9.3"); what
/// follows a `-` or `+` is ignored.
bool newer(String a, String b) {
  List<int> parts(String v) => v.split(RegExp('[-+]')).first.split('.').map((p) => int.tryParse(p) ?? 0).toList();
  final x = parts(a), y = parts(b);
  for (var i = 0; i < (x.length > y.length ? x.length : y.length); i++) {
    final p = i < x.length ? x[i] : 0, q = i < y.length ? y[i] : 0;
    if (p != q) return p > q;
  }
  return false;
}

enum UpdateStage { idle, checking, downloading, installing }

class Updater extends ChangeNotifier {
  Updater({bool? release, bool? android, bool? ios, this._sideloaded})
    : _release = release ?? (kReleaseMode || _tryIt),
      _android = android ?? Platform.isAndroid,
      _ios = ios ?? Platform.isIOS;

  static const _platform = MethodChannel('shenavar/platform');
  static const every = Duration(hours: 6);

  final bool _release;
  final bool _android;
  final bool _ios;

  /// iPhone: this copy was sideloaded (asked once, at the first check; null until then).
  bool? _sideloaded;

  /// This build checks: an Android release build (a debug build on the emulator stays quiet), or a
  /// sideloaded iPhone release build. False on an iPhone until the platform has answered.
  bool get enabled => _release && (_android || (_ios && _sideloaded == true));

  /// An iPhone's notice: the version is said and its release page opened; nothing is downloaded.
  bool get pageOnly => !_android;

  AppUpdate? found;

  /// The last check found nothing newer.
  bool upToDate = false;

  /// The last check or install failed, in the user's words.
  String? error;
  UpdateStage stage = UpdateStage.idle;
  int downloaded = 0, total = 0;
  DateTime? _checked;

  bool get busy => stage == UpdateStage.downloading || stage == UpdateStage.installing;

  /// Asks the latest release, at most every 6 hours unless `force` (Settings' «بررسی به‌روزرسانی»).
  Future<void> check({bool force = false}) async {
    if (_release && _ios && _sideloaded == null) {
      try {
        _sideloaded = await _platform.invokeMethod<bool>('sideloaded') ?? false;
      } catch (_) {
        _sideloaded = false;
      }
      notifyListeners();
    }
    if (!enabled || stage != UpdateStage.idle) return;
    final last = _checked;
    if (!force && last != null && DateTime.now().difference(last) < every) return;
    stage = UpdateStage.checking;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(_feed));
      req.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final res = await req.close().timeout(const Duration(seconds: 30));
      // No release published yet (or none with the file): nothing newer, not a failure.
      if (res.statusCode == HttpStatus.notFound) {
        await res.drain<void>();
        _checked = DateTime.now();
        found = null;
        upToDate = true;
        return;
      }
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        throw HttpException('android.json: ${res.statusCode}');
      }
      final u = AppUpdate.fromJson(jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, dynamic>);
      _checked = DateTime.now();
      if (u.version.isNotEmpty && (u.url.isNotEmpty || pageOnly) && newer(u.version, appVersion)) {
        found = u;
        upToDate = false;
      } else {
        found = null;
        upToDate = true;
      }
    } catch (_) {
      error = 'به سرور نسخه‌ها نرسیدم. اینترنت را بررسی کن و دوباره امتحان کن.';
    } finally {
      client.close(force: true);
      stage = UpdateStage.idle;
      notifyListeners();
    }
  }

  /// iPhone: the release page in the browser, where the version's `.ipa` is.
  Future<void> openPage() async {
    error = null;
    var ok = false;
    try {
      ok = await _platform.invokeMethod<bool>('open_url', {'url': releasePage}) ?? false;
    } catch (_) {}
    if (!ok) error = 'صفحه‌ی انتشار باز نشد. در مرورگر برو به github.com/shenavar-project/shenavar-mobile/releases.';
    notifyListeners();
  }

  /// Downloads the version found into `dir/updates/`, then hands it to Android's installer.
  Future<void> install(String dir) async {
    final u = found;
    if (u == null || stage != UpdateStage.idle) return;
    stage = UpdateStage.downloading;
    downloaded = 0;
    total = u.size;
    error = null;
    notifyListeners();
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 15);
    try {
      final folder = Directory('$dir/updates');
      if (await folder.exists()) await folder.delete(recursive: true);
      await folder.create(recursive: true);
      final file = File('${folder.path}/shenavar-${u.version}.apk');
      // GitHub answers a release file with a redirect to its file host, which HttpClient follows.
      final res = await (await client.getUrl(Uri.parse(u.url))).close();
      if (res.statusCode != HttpStatus.ok) {
        await res.drain<void>();
        throw HttpException('apk: ${res.statusCode}');
      }
      if (total <= 0 && res.contentLength > 0) total = res.contentLength;
      final sink = file.openWrite();
      var shown = DateTime.now();
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          downloaded += chunk.length;
          if (DateTime.now().difference(shown) > const Duration(milliseconds: 120)) {
            shown = DateTime.now();
            notifyListeners();
          }
        }
      } finally {
        await sink.close();
      }
      stage = UpdateStage.installing;
      notifyListeners();
      final r = await _platform.invokeMethod<String>('install_apk', {'path': file.path, 'sha256': u.sha256});
      error = switch (r) {
        'started' => null,
        'permission' => 'اجازه‌ی «نصب برنامه‌های ناشناس» را برای شناور روشن کن، برگرد و دوباره «دانلود و نصب» را بزن.',
        'bad_hash' => 'فایل دریافت‌شده با نسخه‌ی منتشرشده نمی‌خواند، برای همین نصبش نکردم. دوباره امتحان کن.',
        _ => 'نصب‌کننده‌ی اندروید باز نشد. دوباره امتحان کن.',
      };
    } on PlatformException {
      error = 'نصب‌کننده‌ی اندروید باز نشد. دوباره امتحان کن.';
    } catch (_) {
      error = 'دریافت نسخه‌ی تازه نیمه‌کاره ماند. اینترنت را بررسی کن و دوباره امتحان کن.';
    } finally {
      client.close(force: true);
      stage = UpdateStage.idle;
      notifyListeners();
    }
  }
}
