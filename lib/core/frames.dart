/// Frame timings, to see the app's smoothness in numbers: the engine reports each frame's build
/// and raster time ([SchedulerBinding.addTimingsCallback]); this keeps a rolling window and
/// summarizes it. Shown by the «نمایش سرعت فریم» experiment, and logged every few seconds when the
/// app is built with `--dart-define=SHENAVAR_FRAMES=1` (how `make perf` reads a release build).
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

class FrameStats {
  const FrameStats({
    required this.frames,
    required this.fps,
    required this.janky,
    required this.buildP90,
    required this.rasterP90,
    required this.worst,
  });
  final int frames;
  final double fps;

  /// Frames over the budget of one refresh (16.7 ms at 60 Hz).
  final int janky;
  final double buildP90, rasterP90, worst;

  @override
  String toString() =>
      'frames=$frames fps=${fps.toStringAsFixed(1)} janky=$janky '
      'build90=${buildP90.toStringAsFixed(1)}ms raster90=${rasterP90.toStringAsFixed(1)}ms '
      'worst=${worst.toStringAsFixed(1)}ms';
}

class Frames {
  Frames._();
  static const _log = bool.fromEnvironment('SHENAVAR_FRAMES');
  static final stats = ValueNotifier<FrameStats?>(null);

  /// Each frame with when it was reported (the engine's own timestamps aren't wall time).
  static final _window = <(int, FrameTiming)>[];
  static int _users = 0;
  static Timer? _timer;

  /// Starts collecting (each caller stops once); the log starts by itself in a perf build.
  static void start() {
    if (_users++ > 0) return;
    SchedulerBinding.instance.addTimingsCallback(_take);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _summarize());
  }

  static void stop() {
    if (--_users > 0) return;
    _users = 0;
    SchedulerBinding.instance.removeTimingsCallback(_take);
    _timer?.cancel();
    _window.clear();
    stats.value = null;
  }

  static void bootLog() {
    if (_log) start();
  }

  static void _take(List<FrameTiming> t) {
    final at = DateTime.now().microsecondsSinceEpoch;
    _window.addAll(t.map((f) => (at, f)));
    final cutoff = _window.length - 600;
    if (cutoff > 0) _window.removeRange(0, cutoff);
  }

  static int _ticks = 0;

  static void _summarize() {
    if (_window.isEmpty && _log) return;
    final now = DateTime.now().microsecondsSinceEpoch;
    // The last two seconds of frames (one when logging, each second its own line).
    final span = _log ? 1000000 : 2000000;
    final recent = [
      for (final (at, f) in _window)
        if (now - at < span) f,
    ];
    if (recent.isEmpty) {
      stats.value = const FrameStats(frames: 0, fps: 0, janky: 0, buildP90: 0, rasterP90: 0, worst: 0);
      return;
    }
    double ms(Duration d) => d.inMicroseconds / 1000;
    final build = recent.map((f) => ms(f.buildDuration)).toList()..sort();
    final raster = recent.map((f) => ms(f.rasterDuration)).toList()..sort();
    final total = recent.map((f) => ms(f.totalSpan)).toList()..sort();
    double p90(List<double> l) => l[((l.length - 1) * .9).round()];
    final s = FrameStats(
      frames: recent.length,
      fps: recent.length / (span / 1000000),
      janky: total.where((v) => v > 16.7).length,
      buildP90: p90(build),
      rasterP90: p90(raster),
      worst: total.last,
    );
    stats.value = s;
    if (_log) debugPrint('SHENAVAR_FRAMES ${++_ticks} $s');
  }
}
