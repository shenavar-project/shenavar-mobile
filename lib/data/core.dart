/// The core on the phone: `libmobile_ffi` (crates/mobile-ffi), the desktop's own AppCore behind a
/// C function that takes a method and JSON arguments and answers JSON. Every call runs on one of a
/// few long-lived background isolates, so the screen never waits on it and no call pays for
/// starting an isolate (a refresh makes seven calls at once).
library;

import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

typedef _CallC = Pointer<Utf8> Function(Pointer<Utf8>, Pointer<Utf8>);
typedef _FreeC = Void Function(Pointer<Utf8>);
typedef _FreeD = void Function(Pointer<Utf8>);

/// What the core answered instead of a result: its `ErrorDto`.
class ApiError implements Exception {
  const ApiError(this.message, {this.code = 'internal'});
  final String code;
  final String message;

  /// The system didn't answer (reachable only from the office network).
  bool get offline => code == 'network' || code == 'server';
  @override
  String toString() => message;
}

/// On a phone the library the app carries; on the computer running the widget tests, the host
/// build of the core submodule (`make host-core`), or `SHENAVAR_CORE`.
DynamicLibrary _lib() {
  if (Platform.isIOS || Platform.isMacOS) return DynamicLibrary.process();
  if (Platform.isAndroid) return DynamicLibrary.open('libmobile_ffi.so');
  final path = Platform.environment['SHENAVAR_CORE'] ?? 'core/target/debug/libmobile_ffi.so';
  return DynamicLibrary.open(path);
}

// Looked up once per isolate.
final _libHere = _lib();
final _call = _libHere.lookupFunction<_CallC, _CallC>('shenavar_call');
final _free = _libHere.lookupFunction<_FreeC, _FreeD>('shenavar_free');

String _callNow(String method, String args) {
  final call = _call, free = _free;
  final m = method.toNativeUtf8();
  final a = args.toNativeUtf8();
  try {
    final r = call(m, a);
    try {
      return r.toDartString();
    } finally {
      free(r);
    }
  } finally {
    malloc.free(m);
    malloc.free(a);
  }
}

class Core {
  Core._();
  static const _platform = MethodChannel('shenavar/platform');
  static String? _hostDir;

  /// The app's private folder and the device key: Android and iOS give them (the key wrapped by
  /// the Keystore or the Keychain); elsewhere (tests) a temporary folder and a fixed key.
  static Future<(String, String)> platform() async {
    if (Platform.isAndroid || Platform.isIOS) {
      final info = (await _platform.invokeMapMethod<String, String>('info'))!;
      return (info['dir']!, info['key']!);
    }
    _hostDir ??= Directory.systemTemp.createTempSync('shenavar-core').path;
    return (_hostDir!, 'host-test-key');
  }

  /// The phone's name as the desktop shows it once the phone has taken its code («Pixel 9»).
  static Future<String> deviceName() async {
    if (Platform.isAndroid || Platform.isIOS) {
      try {
        final info = await _platform.invokeMapMethod<String, String>('info');
        final d = info?['device']?.trim() ?? '';
        if (d.isNotEmpty) return d;
      } catch (_) {}
    }
    return 'گوشی';
  }

  /// Runs `method` with `args` in the core and returns its answer (a DTO as JSON).
  static Future<dynamic> call(String method, [Map<String, Object?> args = const {}]) async {
    final body = jsonEncode(args);
    final text = await _Pool.run(method, body);
    final j = jsonDecode(text) as Map<String, dynamic>;
    final err = j['err'];
    if (err is Map<String, dynamic>) {
      throw ApiError(_message(err), code: (err['code'] as String?) ?? 'internal');
    }
    return j['ok'];
  }

  /// Opens the core: the demo (the mock in the same process, its own folder) or the user's own.
  static Future<dynamic> open({required bool demo}) async {
    final (dir, key) = await platform();
    return call('open', {'dir': dir, 'key': key, 'demo': demo});
  }

  /// The core's message, else one in the app's words for its code.
  static String _message(Map<String, dynamic> err) {
    final m = (err['message'] as String?) ?? '';
    return switch (err['code']) {
      'network' => m.isNotEmpty ? m : 'سامانه جواب نداد. فقط از شبکه اداره در دسترس است.',
      'bad_credentials' => m.isNotEmpty ? m : 'شماره پرسنلی یا رمز درست نیست.',
      _ => m.isNotEmpty ? m : 'کار انجام نشد.',
    };
  }
}

/// Three isolates that stay up and take calls in turn: the least busy one gets the next. Three, so
/// a slow call (a sync waiting on the network) doesn't hold up the others.
class _Pool {
  static const _size = 3;
  static final _workers = <_Worker>[];
  static Future<void>? _starting;

  static Future<String> run(String method, String args) async {
    await (_starting ??= _start());
    final w = _workers.reduce((a, b) => a.busy <= b.busy ? a : b);
    w.busy++;
    try {
      final reply = ReceivePort();
      w.port.send((method, args, reply.sendPort));
      final text = await reply.first as String;
      reply.close();
      return text;
    } finally {
      w.busy--;
    }
  }

  static Future<void> _start() async {
    for (var i = 0; i < _size; i++) {
      final hello = ReceivePort();
      await Isolate.spawn(_serve, hello.sendPort, debugName: 'core-$i');
      _workers.add(_Worker(await hello.first as SendPort));
      hello.close();
    }
  }

  static void _serve(SendPort hello) {
    final inbox = ReceivePort();
    hello.send(inbox.sendPort);
    inbox.listen((m) {
      final (String method, String args, SendPort reply) = m as (String, String, SendPort);
      reply.send(_answer(method, args));
    });
  }

  /// The core's answer; if calling it throws (a phone build without the core: its functions can't be
  /// found), that as the core's own refusal. Unanswered, the caller would wait for good: 0.1.0's
  /// first iPhone build stayed on the opening screen.
  static String _answer(String method, String args) {
    try {
      return _callNow(method, args);
    } catch (e) {
      return jsonEncode({
        'err': {'code': 'internal', 'message': 'هسته‌ی شناور جواب نداد ($e)'},
      });
    }
  }
}

class _Worker {
  _Worker(this.port);
  final SendPort port;
  int busy = 0;
}
