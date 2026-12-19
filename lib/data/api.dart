/// The one seam between the screens and the attendance data: the core on the phone
/// (`core.dart`, crates/mobile-ffi). Screens never open a socket; they ask [ShenavarApi], which
/// answers with the desktop core's own DTOs. Real use and the demo (the mock in the same
/// process) are the same code, so every figure is the core's.
library;

import 'core.dart';
import 'models.dart';

export 'core.dart' show ApiError;

class ShenavarApi {
  ShenavarApi({this.persona});

  /// The demo's persona while in the demo, else null.
  final String? persona;
  bool get isDemo => persona != null;

  Status? _status;

  /// Where requests go, as the confirm sheet names it.
  String get server {
    if (isDemo) return 'روی همین گوشی، بدون شبکه';
    final url = _status?.baseUrl ?? '';
    final host = Uri.tryParse(url)?.host ?? '';
    return host.isNotEmpty ? host : url;
  }

  static const personas = ['leaves', 'missing', 'telework', 'punctual', 'late', 'multi'];

  Future<dynamic> call(String method, [Map<String, Object?> args = const {}]) => Core.call(method, args);

  Future<Status> _s(Future<dynamic> f) async => _status = Status.fromJson(await f as Json);

  /// Opens the core: the demo (fresh each time) or the user's own data.
  Future<Status> open() => _s(Core.open(demo: isDemo));
  Future<Status> status() => _s(call('status'));
  Future<Status> setBaseUrl(String url) => _s(call('set_base_url', {'base_url': url}));
  Future<Json> connectionTest(String url, String username) async =>
      await call('connection_test', {'base_url': url, 'username': username}) as Json;

  /// `force`: end the user's session elsewhere (the new system allows one).
  Future<Status> login(String username, String password, {bool force = false}) =>
      _s(call('login', {'username': username, 'password': password, 'force': force}));
  Future<void> logout() => call('logout');

  /// Signs in from the desktop's QR code (`shenavar://pair?…`): the core reaches the desktop on the
  /// network, takes the account and its settings, and checks the password with the system.
  /// `pair_unreachable` when the desktop doesn't answer; then [pairPeek] fills the form.
  Future<Status> pairJoin(String text, String device) => _s(call('pair_join', {'text': text, 'device': device}));

  /// What a code says without connecting: its system address, personnel number and desktop's name.
  Future<({String? baseUrl, String? username, String? hostName})> pairPeek(String text) async {
    final j = await call('pair_peek', {'text': text}) as Json;
    return (baseUrl: j['base_url'] as String?, username: j['username'] as String?, hostName: j['host_name'] as String?);
  }

  Future<Status> sync() => _s(call('sync'));

  /// Whether the system answers now, without signing in (the profile's dot, between syncs).
  Future<Status> ping() => _s(call('ping'));
  Future<Today> today() async => Today.fromJson(await call('today') as Json);
  Future<Month> month(int year, int month) async =>
      Month.fromJson(await call('month', {'year': year, 'month': month}) as Json);
  Future<DayDetail> day(JDate date) async => DayDetail.fromJson(await call('day', {'date': date.path}) as Json);
  Future<List<Issue>> issues() async =>
      ((await call('issues') as Json)['issues'] as List<dynamic>).map((e) => Issue.fromJson(e as Json)).toList();
  Future<Leaves> leaves() async => Leaves.fromJson(await call('leaves') as Json);
  Future<Profile> profile() async => Profile.fromJson(await call('profile') as Json);
  Future<QuickFill> quickFill(int year, int month) async =>
      QuickFill.fromJson(await call('quick_fill', {'year': year, 'month': month}) as Json);
  Future<Json> rules() async => await call('rules') as Json;
  Future<Json> setRules(Json rules) async => await call('set_rules', {'rules': rules}) as Json;
  Future<Json> help() async => await call('help') as Json;

  /// An imagined day today (`simulate_day`): `{stays: [{start, end}], leaves: [{start, end}],
  /// whole_day: {type}}`. Nothing is stored or sent.
  Future<SimDay> simulateDay(Json day) async => SimDay.fromJson(await call('simulate_day', {'day': day}) as Json);

  /// What a batch would do once in the system (the confirm sheet, before sending).
  Future<Preview> preview(List<Request> requests, {bool strict = false}) async => Preview.fromJson(
    await call('preview_requests', {'requests': requests.map((r) => r.toJson()).toList(), 'strict': strict}) as Json,
  );

  /// Files one request. Called only from the confirm sheet (`ui/send.dart`).
  Future<String> submit(Request request) async =>
      ((await call('submit', {'req': request.toJson()}) as Json)['id'] as String?) ?? '';

  /// A day's noted arrival and departure (both null forgets them). Kept, never sent.
  Future<DayDetail> note(JDate date, {int? arrival, int? departure}) async =>
      DayDetail.fromJson(await call('note', {'date': date.path, 'arrival': arrival, 'departure': departure}) as Json);

  Future<Json?> womenDayDue() async => await call('women_day_due') as Json?;
  Future<void> closeWomenDay(String key) => call('close_women_day', {'key': key});
  Future<List<Json>> remoteNotEntered() async => ((await call('remote_not_entered')) as List<dynamic>).cast<Json>();

  /// A setting: the core's own setter by its Tauri name, answering with the new status.
  Future<Status> set(String method, Map<String, Object?> args) => _s(call(method, args));
}
