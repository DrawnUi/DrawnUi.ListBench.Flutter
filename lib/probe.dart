// What DrawnUi.ListBench measures (ListProbe.cs, ListBenchDriver.cs), measured in Flutter: the scroll of 20,000 points
// at constant speed over 5 s driven once per frame, frame gaps on the UI clock (as the native list is counted) and on
// the raster thread (frames Flutter presented, as DrawnUI is counted on its render thread), long frames with their
// causes, time from bind to the first frame with rows, memory.
import 'dart:async';
import 'dart:developer' show Timeline;
import 'dart:io' show ProcessInfo;
import 'dart:ui' show FramePhase, FrameTiming;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

class Probe {
  static const scrollDistance = 20000.0; // points, about 250 rich rows
  static const scrollSeconds = 5.0;

  /// Rich rows built so far (one build = a row made or rebound to an item).
  static int rowBuilds = 0;

  static final _timings = <FrameTiming>[];
  static final _rowsWaiters = <(int, Completer<double>)>[];
  static final _rowsPerFrame = <int, int>{}; // vsync start (us) -> rows built in that frame
  static int _rowsAtLastFrame = 0;
  static bool _started = false;

  static void log(String line) => print('LISTBENCH $line'); // ignore: avoid_print

  /// Time of a mark in ns: CLOCK_MONOTONIC on Android (the clock of SurfaceFlinger's present times, which the host
  /// reads), the wall clock in the browser (the host maps it to the phone's monotonic clock).
  static int nowNs() => kIsWeb ? DateTime.now().microsecondsSinceEpoch * 1000 : Timeline.now * 1000;

  /// A moment the host lines up with the presented frames (dev/measure.sh of DrawnUi.ListBench).
  static void mark(String name, int ns, [String extra = '']) => log('mark $name t=$ns$extra');

  /// Marks the frame that builds what the caller just changed: its start (the engine's vsync time, monotonic).
  static void markNextFrame(String name, [String extra = '']) {
    SchedulerBinding.instance.addPostFrameCallback((_) => mark(name,
        kIsWeb ? nowNs() : SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds * 1000, extra));
  }

  // same monotonic clock as the engine's frame timestamps; the browser build reports no frame timings, there a stopwatch
  static final _web = Stopwatch()..start();
  static int now() => kIsWeb ? _web.elapsedMicroseconds : Timeline.now;

  static double _ms(int fromUs, int toUs) => (toUs - fromUs) / 1000.0;

  /// In-app diagnostics (frame timings, extra frames, long-frame report): off in scored runs.
  static void start() {
    if (_started || !BenchAutoRun.diag) return;
    _started = true;
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    SchedulerBinding.instance.addPersistentFrameCallback((_) {
      final built = rowBuilds - _rowsAtLastFrame;
      _rowsAtLastFrame = rowBuilds;
      if (built > 0) {
        _rowsPerFrame[SchedulerBinding.instance.currentSystemFrameTimeStamp.inMicroseconds] = built;
      }
    });
  }

  static void _onTimings(List<FrameTiming> timings) {
    _timings.addAll(timings);
    if (_timings.length > 20000) _timings.removeRange(0, 10000);
    for (final t in timings) {
      final build = t.timestampInMicroseconds(FramePhase.buildStart);
      final raster = t.timestampInMicroseconds(FramePhase.rasterFinish);
      _rowsWaiters.removeWhere((w) {
        if (build < w.$1) return false;
        w.$2.complete(_ms(w.$1, raster));
        return true;
      });
    }
  }

  /// Milliseconds from [bindStart] to the end of the first frame built after it (raster done, on screen next vsync).
  static Future<double> msUntilRows(int bindStart) {
    final c = Completer<double>();
    if (kIsWeb) {
      // no frame timings in the browser: the start of the frame after the one that built the rows, as the DrawnUI twin
      SchedulerBinding.instance.addPostFrameCallback((_) {
        SchedulerBinding.instance.scheduleFrameCallback((_) => c.complete(_ms(bindStart, now())));
        SchedulerBinding.instance.scheduleFrame();
      });
      SchedulerBinding.instance.scheduleFrame();
      return c.future;
    }
    _rowsWaiters.add((bindStart, c));
    _keepFramesComing(() => c.isCompleted);
    return c.future;
  }

  /// The engine hands frame timings over in batches: draws frames until [done], at most 3 s.
  static void _keepFramesComing(bool Function() done) {
    final until = now() + 3000000;
    void tick(Duration _) {
      if (done() || now() > until) return;
      SchedulerBinding.instance.scheduleFrameCallback(tick);
      SchedulerBinding.instance.scheduleFrame();
    }

    SchedulerBinding.instance.scheduleFrameCallback(tick);
    SchedulerBinding.instance.scheduleFrame();
  }

  static Future<void> _timingsUntil(int us) {
    if (kIsWeb) return Future.value(); // the browser build reports no frame timings
    final c = Completer<void>();
    bool covered() => _timings.isNotEmpty && _timings.last.timestampInMicroseconds(FramePhase.vsyncStart) >= us;
    void check(List<FrameTiming> _) {
      if (covered() && !c.isCompleted) c.complete();
    }

    SchedulerBinding.instance.addTimingsCallback(check);
    _keepFramesComing(() => c.isCompleted);
    Future.delayed(const Duration(seconds: 3), () {
      if (!c.isCompleted) c.complete();
    });
    return c.future.whenComplete(() => SchedulerBinding.instance.removeTimingsCallback(check));
  }

  // the browser gives a page no process memory reading (as the DrawnUI twin's web build: ws=?)
  static String memory() => kIsWeb ? 'ws=?' : 'ws=${(ProcessInfo.currentRss / 1048576).toStringAsFixed(1)}MB';

  static double _at(List<double> sorted, double q) => sorted[((q * sorted.length).toInt()).clamp(0, sorted.length - 1)];
  static String _f(double v) => v.toStringAsFixed(1);

  static String _summary(List<double> gaps) {
    gaps.sort();
    final median = _at(gaps, 0.5);
    return 'frames=${gaps.length} median=${_f(median)} p95=${_f(_at(gaps, 0.95))} p99=${_f(_at(gaps, 0.99))} '
        'max=${_f(gaps.last)} long=${gaps.where((g) => g > median * 1.5).length}';
  }

  /// Raster-side summary and long-frame report of the frames whose vsync falls in [fromUs, toUs].
  static (String, String) _renderReport(int fromUs, int toUs) {
    final frames = _timings.where((t) {
      final v = t.timestampInMicroseconds(FramePhase.vsyncStart);
      return v >= fromUs && v <= toUs;
    }).toList();
    if (frames.length < 2) return ('', '');
    final gaps = <double>[], busy = <double>[], build = <double>[], raster = <double>[];
    final rows = <(double, double, FrameTiming)>[]; // gap, at, frame
    for (var i = 1; i < frames.length; i++) {
      final gap = _ms(frames[i - 1].timestampInMicroseconds(FramePhase.rasterFinish),
          frames[i].timestampInMicroseconds(FramePhase.rasterFinish));
      gaps.add(gap);
      busy.add(frames[i].totalSpan.inMicroseconds / 1000);
      build.add(frames[i].buildDuration.inMicroseconds / 1000);
      raster.add(frames[i].rasterDuration.inMicroseconds / 1000);
      rows.add((gap, _ms(fromUs, frames[i].timestampInMicroseconds(FramePhase.rasterFinish)), frames[i]));
    }
    final sortedGaps = [...gaps]..sort();
    final median = _at(sortedGaps, 0.5);
    busy.sort();
    build.sort();
    raster.sort();
    final render = ' render: frames=${gaps.length} median=${_f(median)} p95=${_f(_at(sortedGaps, 0.95))} '
        'p99=${_f(_at(sortedGaps, 0.99))} long=${gaps.where((g) => g > median * 1.5).length} '
        'busyP50=${_f(_at(busy, 0.5))} busyP99=${_f(_at(busy, 0.99))} '
        'buildP50=${_f(_at(build, 0.5))} buildP99=${_f(_at(build, 0.99))} '
        'rasterP50=${_f(_at(raster, 0.5))} rasterP99=${_f(_at(raster, 0.99))}';

    // each long frame: which side took the time (UI build+layout+paint, or raster) and rows built in it
    final longFrames = rows.where((r) => r.$1 > median * 1.5).toList();
    final causes = <String, int>{};
    final list = <String>[];
    for (final r in longFrames) {
      final t = r.$3;
      final b = t.buildDuration.inMicroseconds / 1000, ra = t.rasterDuration.inMicroseconds / 1000;
      final built = _rowsPerFrame[t.timestampInMicroseconds(FramePhase.vsyncStart)] ?? 0;
      final events = [b >= ra ? 'build' : 'raster', if (built > 0) 'rows=$built'];
      for (final e in events) {
        final k = e.split('=')[0];
        causes[k] = (causes[k] ?? 0) + 1;
      }
      if (list.length < 25) {
        list.add('t=${r.$2.toStringAsFixed(0)}ms gap=${r.$1.toStringAsFixed(0)} '
            'build=${b.toStringAsFixed(0)} raster=${ra.toStringAsFixed(0)} ${events.join(' ')}');
      }
    }
    final report = 'long=${longFrames.length} causes[${causes.entries.map((e) => '${e.key}:${e.value}').join(',')}] '
        'frames: ${list.join(' | ')}';
    return (render, report);
  }

  /// Scrolls [controller] by [scrollDistance] points in [scrollSeconds], moved once per frame at constant speed.
  static Future<String> scroll(ScrollController controller) async {
    final done = Completer<void>();
    final gaps = <double>[];
    int start = 0, last = 0;
    final rows0 = rowBuilds;
    void tick(Duration _) {
      final t = now();
      if (start == 0) {
        start = last = t;
        mark('scroll-start', nowNs());
      } else {
        gaps.add(_ms(last, t));
        last = t;
      }
      final progress = (_ms(start, t) / (scrollSeconds * 1000)).clamp(0.0, 1.0);
      controller.jumpTo((progress * scrollDistance).clamp(0.0, controller.position.maxScrollExtent));
      if (progress < 1) {
        SchedulerBinding.instance.scheduleFrameCallback(tick);
      } else {
        mark('scroll-end', nowNs());
        done.complete();
      }
    }

    SchedulerBinding.instance.scheduleFrameCallback(tick);
    SchedulerBinding.instance.scheduleFrame();
    await done.future;
    final end = now();
    final built = rowBuilds - rows0;
    if (!BenchAutoRun.diag) return 'rowBuilds=$built';
    await _timingsUntil(end);
    final (render, report) = _renderReport(start, end);
    _lastLongReport = report;
    return '${_summary(gaps)}$render ${memory()} rowBuilds=$built';
  }

  static String _lastLongReport = '';
  static String longFrameReport() => _lastLongReport;

  /// [seconds] of whatever moves the list (flings from the host), with no frame asked for: marks when the list moves
  /// (its scroll activity, as the other apps' scroll state) and when it sits at its end. [atEnd] is checked again by
  /// the caller when a page arrives (the extent grows).
  static Future<void> watchMarks(double seconds, ScrollController controller, bool Function() atEnd) async {
    final position = controller.position;
    var wasAtEnd = false;
    void moving() => mark(position.isScrollingNotifier.value ? 'move-on' : 'move-off', nowNs());
    checkEnd = () {
      final end = atEnd();
      if (end != wasAtEnd) mark(end ? 'end-on' : 'end-off', nowNs());
      wasAtEnd = end;
    };
    mark('watch-start', nowNs());
    position.isScrollingNotifier.addListener(moving);
    controller.addListener(checkEnd);
    await Future.delayed(Duration(milliseconds: (seconds * 1000).round()));
    mark('watch-end', nowNs());
    position.isScrollingNotifier.removeListener(moving);
    controller.removeListener(checkEnd);
    checkEnd = () {};
  }

  static void Function() checkEnd = () {};

  /// Frames over [seconds] of whatever moves the list (flings from the host), with [atEnd] time. Diagnostics only:
  /// it asks for a frame at every vsync.
  static Future<String> watch(double seconds, bool Function() atEnd) async {
    final done = Completer<void>();
    final gaps = <double>[];
    double endMs = 0;
    int start = 0, last = 0;
    void tick(Duration _) {
      final t = now();
      if (start == 0) {
        start = last = t;
      } else {
        final dt = _ms(last, t);
        gaps.add(dt);
        last = t;
        if (atEnd()) endMs += dt;
      }
      if (_ms(start, t) < seconds * 1000) {
        SchedulerBinding.instance.scheduleFrameCallback(tick);
        SchedulerBinding.instance.scheduleFrame(); // the UI clock keeps ticking while nothing moves, as Choreographer does
      } else {
        done.complete();
      }
    }

    SchedulerBinding.instance.scheduleFrameCallback(tick);
    SchedulerBinding.instance.scheduleFrame();
    await done.future;
    final end = now();
    await _timingsUntil(end);
    final (render, report) = _renderReport(start, end);
    _lastLongReport = report;
    gaps.sort();
    final median = _at(gaps, 0.5);
    return 'frames=${gaps.length} median=${_f(median)} p99=${_f(_at(gaps, 0.99))} '
        'long=${gaps.where((g) => g > median * 1.5).length} atEndMs=${endMs.toStringAsFixed(0)}$render ${memory()}';
  }
}

/// BENCH_AUTORUN / BENCH_ROWS, read from the launch intent's extras (adb shell am start ... -e BENCH_AUTORUN list).
class BenchAutoRun {
  static String? mode;
  static bool uneven = false;

  /// BENCH_DIAG=1 (browser: ?diag=1): in-app diagnostics on.
  static bool diag = false;

  /// Warm runs after the cold one, the protocol of the original benchmark (15 total).
  static const listWarmRuns = 14;

  /// Pause before each simulated press, roughly what a person takes.
  static const humanPause = Duration(milliseconds: 1200);

  static Future<void> read() async {
    if (kIsWeb) {
      // in the browser: ?bench=list|loadmore|view&rows=even|uneven, as the DrawnUI twin's web page
      final q = Uri.base.queryParameters;
      mode = q['bench'];
      uneven = q['rows'] == 'uneven';
      diag = q['diag'] != null;
      return;
    }
    try {
      final m = await const MethodChannel('listbench/extras').invokeMapMethod<String, String?>('get');
      mode = m?['BENCH_AUTORUN'];
      uneven = m?['BENCH_ROWS'] == 'uneven';
      diag = m?['BENCH_DIAG'] == '1';
      if (mode == null) {
        // launched from the icon: the phone setting the DrawnUI twin reads (view,even opens the list)
        final s = await const MethodChannel('listbench/extras').invokeMethod<String>('setting') ?? '';
        if (s.startsWith('view')) {
          mode = 'view';
          uneven = s.contains('uneven');
        }
      }
    } on MissingPluginException {
      // no host side (other platforms): menu only
    }
  }
}
