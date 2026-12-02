// ListPage.cs of DrawnUi.ListBench: the stats of the last run on top, the 10k list below. BENCH_AUTORUN=list runs the
// protocol of the bench: 1 cold + 14 warm runs, then one scroll of 20,000 points in 5 s.
import 'package:flutter/material.dart';

import 'bench_model.dart';
import 'probe.dart';
import 'row.dart';

class ListPage extends StatefulWidget {
  final bool uneven, autorun;
  const ListPage({super.key, required this.uneven, this.autorun = false});

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  final _vm = BenchModel();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    // arrive with data: the first (cold) run starts with the page
    _vm.loadItems();
    if (widget.autorun) _autoRun();
  }

  @override
  void dispose() {
    _vm.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _autoRun() async {
    for (var i = 0; i < BenchAutoRun.listWarmRuns; i++) {
      do {
        await _vm.whenCanRun();
        await Future.delayed(BenchAutoRun.humanPause);
      } while (!_vm.canRun);
      _vm.loadItems();
    }
    await _vm.whenCanRun();
    await Future.delayed(const Duration(seconds: 2));
    Probe.log('scroll ready kind=flutter');
    await Future.delayed(const Duration(seconds: 2));
    final frames = await Probe.scroll(_scroll);
    Probe.log('scroll kind=flutter $frames reload=${BenchModel.lastRowsMs.toStringAsFixed(1)}');
    if (BenchAutoRun.diag) Probe.log('longframes ${Probe.longFrameReport()}');
    Probe.log('autorun done');
  }

  @override
  Widget build(BuildContext context) {
    final p = RowPalette.of(context);
    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(title: Text(widget.uneven ? 'Flutter, uneven rows' : 'Flutter, even rows')),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) => Column(
          children: [
            _StatsHeader(vm: _vm, p: p),
            Expanded(child: _list(p)),
          ],
        ),
      ),
    );
  }

  Widget _list(RowPalette p) {
    final items = _vm.items;
    Widget row(int i) => RichRow(item: items[i], withBio: widget.uneven, p: p);
    return ListView.builder(
      controller: _scroll,
      padding: EdgeInsets.zero,
      itemCount: items.length,
      // even rows: every row has the height of the first one (DrawnUI MeasureFirst); uneven rows are measured as they come
      prototypeItem: widget.uneven || items.isEmpty ? null : row(0),
      itemBuilder: (context, i) => row(i),
    );
  }
}

/// Result of the last run and the run button, as the bench's StatsHeader.
class _StatsHeader extends StatelessWidget {
  final BenchModel vm;
  final RowPalette p;
  const _StatsHeader({required this.vm, required this.p});

  @override
  Widget build(BuildContext context) {
    final t = p.text;
    return Container(
      // one height in every run and in the other apps: the list gets the same room whatever the numbers say
      height: 166,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: p.header, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 4,
        children: [
          Row(
            spacing: 8,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(vm.totalText, style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: t)),
              Text(vm.runLabel, style: TextStyle(fontSize: 12, color: t)),
            ],
          ),
          Text(vm.throughput, maxLines: 1, style: TextStyle(fontSize: 12, color: t)),
          Text(vm.phases, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: t.withValues(alpha: 0.8))),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(onPressed: vm.canRun ? vm.loadItems : null, child: const Text('Run benchmark')),
            ),
          ),
        ],
      ),
    );
  }
}
