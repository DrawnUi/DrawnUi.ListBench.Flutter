// BenchmarkListViewModel.cs of DrawnUi.ListBench: same runs, same phase timings, same log lines.
import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

import 'data.dart';
import 'probe.dart';

class BenchModel extends ChangeNotifier {
  static String? _json;

  List<BenchmarkItem> items = const [];
  String totalText = '—', throughput = 'tap Run benchmark', runLabel = '';
  String phases = 'JSON — · LINQ — · Dates — · Bind —';
  bool loading = false, revealing = false;
  int bindStart = 0;
  int _runs = 0;

  bool get canRun => !loading && !revealing;

  Future<void> loadItems() async {
    if (loading) return;
    loading = true;
    phases = 'JSON … · LINQ … · Dates … · Bind …';
    totalText = '…';
    throughput = 'running';
    // empty the list first so the reload reads as a reload, as the bench does
    items = const [];
    notifyListeners();

    final json = _json ?? await _buildJson();
    _json = json;
    final r = await _runPhases(json);

    // phase 4: bind on the UI thread
    bindStart = Probe.now();
    final bindNs = Probe.nowNs();
    final sw = Stopwatch()..start();
    items = r.items;
    notifyListeners();
    final p4 = sw.elapsedMilliseconds;
    // the host takes the first frame presented from the one that builds the rows on
    final run = ' run=${_runs + 1}';
    Probe.mark('bind', bindNs, run);
    Probe.markNextFrame('rows', run);
    if (BenchAutoRun.diag) {
      Probe.msUntilRows(bindStart).then((ms) {
        Probe.log('rows kind=flutter run=$_runs ms=${ms.toStringAsFixed(1)} ${Probe.memory()}');
        lastRowsMs = ms;
      });
    }

    final total = r.total + p4;
    _runs++;
    runLabel = _runs == 1 ? 'to load data, cold' : 'to load data, warm #$_runs';
    phases = 'JSON ${r.json} ms · LINQ ${r.linq} ms · Dates ${r.dates} ms · Bind $p4 ms';
    final perSecond = total > 0 ? itemCount * 1000 / total : 0;
    throughput = '${_n(itemCount)} items · ${_n(perSecond.round())} items/s';
    Probe.log('result run=$_runs label=${runLabel.replaceAll(' ', '_')} total=$total '
        'json=${r.json} linq=${r.linq} dates=${r.dates} bind=$p4');
    loading = false;
    await _reveal(total);
  }

  static double lastRowsMs = 0;

  // static, so the isolate closures capture nothing of the model (listeners are not sendable)
  // the browser has no isolates: there the phases run on the main thread
  static Future<String> _buildJson() =>
      kIsWeb ? Future(() => buildJson(itemCount)) : Isolate.run(() => buildJson(itemCount));
  static Future<PhasesResult> _runPhases(String json) =>
      kIsWeb ? Future(() => runPhases(json)) : Isolate.run(() => runPhases(json));

  /// Presentation only: the total counts up over 420 ms (ease-out cubic), as the bench's reveal.
  Future<void> _reveal(int total) async {
    revealing = true;
    final sw = Stopwatch()..start();
    double t;
    while ((t = sw.elapsedMilliseconds / 420) < 1) {
      final eased = 1 - (1 - t) * (1 - t) * (1 - t);
      totalText = '${(total * eased).round()} ms';
      notifyListeners();
      await Future.delayed(const Duration(milliseconds: 16));
    }
    totalText = '$total ms';
    revealing = false;
    notifyListeners();
  }

  /// Resolves when the run button is enabled again.
  Future<void> whenCanRun() {
    if (canRun) return Future.value();
    final c = Completer<void>();
    void check() {
      if (canRun && !c.isCompleted) {
        removeListener(check);
        c.complete();
      }
    }

    addListener(check);
    return c.future;
  }

  static String _n(int v) => v.toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
}
