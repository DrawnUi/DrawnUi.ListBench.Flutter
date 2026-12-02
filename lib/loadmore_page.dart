// LoadMorePage.cs of DrawnUi.ListBench: an endless feed that starts with one page of rows and asks for the next page
// 20 rows before its end; each page arrives after a simulated network wait. BENCH_AUTORUN=loadmore watches 12 s of
// flings the host sends (adb input swipe).
import 'package:flutter/material.dart';

import 'bench_model.dart';
import 'data.dart';
import 'probe.dart';
import 'row.dart';

class LoadMorePage extends StatefulWidget {
  static const pageSize = 50;
  static const rowsAhead = 20;
  static const networkWait = Duration(milliseconds: 800);
  static const watchSeconds = 12.0;

  final bool uneven, autorun;
  const LoadMorePage({super.key, required this.uneven, this.autorun = false});

  @override
  State<LoadMorePage> createState() => _LoadMorePageState();
}

class _LoadMorePageState extends State<LoadMorePage> {
  final _source = BenchModel();
  final _scroll = ScrollController();
  final _shown = <BenchmarkItem>[];
  List<BenchmarkItem> _all = const [];
  bool _loading = false;
  int _pages = 0, _watchStart = 0;
  String _status = 'loading data…';

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _source.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    // the data of the list benchmark, built once; the feed then hands it out page by page
    await _source.loadItems();
    _all = _source.items;
    setState(() {
      _shown.addAll(_all.take(LoadMorePage.pageSize));
      _status = '${_shown.length} rows, first page';
    });
    if (widget.autorun) _autoRun();
  }

  void _loadMore() async {
    // the builder asks for every row it builds near the end: log only the asks that start a page
    if (_loading || _all.isEmpty || _shown.length >= _all.length) return;
    Probe.log('loadmore asked at=${((Probe.now() - _watchStart) / 1000).toStringAsFixed(0)} rows=${_shown.length}');
    _loading = true;
    Probe.checkEnd();
    await Future.delayed(LoadMorePage.networkWait);
    if (!mounted) return;
    setState(() {
      _shown.addAll(_all.skip(_shown.length).take(LoadMorePage.pageSize));
      _pages++;
      _status = '${_shown.length} rows, $_pages pages loaded';
    });
    _loading = false;
    // the extent grew: the list is no longer at its end once this frame is laid out
    WidgetsBinding.instance.addPostFrameCallback((_) => Probe.checkEnd());
  }

  // at its end (scrolled as far as it goes) while the next page is on its way, as in every twin app
  bool _atEnd() => _loading && _scroll.hasClients && _scroll.position.pixels >= _scroll.position.maxScrollExtent - 1;

  Future<void> _autoRun() async {
    await Future.delayed(const Duration(seconds: 3));
    _watchStart = Probe.now();
    // the host starts its flings on this line
    Probe.log('scroll ready kind=flutter');
    if (BenchAutoRun.diag) {
      final frames = await Probe.watch(LoadMorePage.watchSeconds, _atEnd);
      Probe.log('loadmore kind=flutter $frames rows=${_shown.length} pages=$_pages');
      Probe.log('longframes ${Probe.longFrameReport()}');
    } else {
      await Probe.watchMarks(LoadMorePage.watchSeconds, _scroll, _atEnd);
      Probe.log('loadmore kind=flutter rows=${_shown.length} pages=$_pages');
    }
    Probe.log('autorun done');
  }

  @override
  Widget build(BuildContext context) {
    final p = RowPalette.of(context);
    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(title: Text('Flutter, load more${widget.uneven ? ', uneven' : ''}')),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SizedBox(height: 20, child: Align(alignment: Alignment.centerLeft, child: Text(_status, maxLines: 1, style: TextStyle(fontSize: 13, color: p.text)))),
          ),
          Expanded(
            child: ListView.builder(
              controller: _scroll,
              padding: EdgeInsets.zero,
              itemCount: _shown.length,
              prototypeItem: widget.uneven || _shown.isEmpty ? null : RichRow(item: _shown[0], withBio: false, p: p),
              itemBuilder: (context, i) {
                // the next page is asked for 20 rows before the end (CollectionView RemainingItemsThreshold)
                if (i >= _shown.length - LoadMorePage.rowsAhead) _loadMore();
                return RichRow(item: _shown[i], withBio: widget.uneven, p: p);
              },
            ),
          ),
        ],
      ),
    );
  }
}
