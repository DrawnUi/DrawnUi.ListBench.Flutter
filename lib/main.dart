// Flutter twin of DrawnUi.ListBench: the same 10k rich-row list, the same runs and the same LISTBENCH log lines,
// so its numbers sit next to the DrawnUI and CollectionView ones from the same phone.
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'list_page.dart';
import 'loadmore_page.dart';
import 'probe.dart';
import 'row.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Probe.start();
  await BenchAutoRun.read();
  runApp(const ListBenchApp());
  // startup: process start to the end of the first frame (rasterized), on the boot clock (Android only)
  if (!kIsWeb) WidgetsBinding.instance.waitUntilFirstFrameRasterized.then((_) async {
    final ms = await const MethodChannel('listbench/extras').invokeMethod<int>('sinceStart');
    Probe.log('startup kind=flutter firstFrameMs=$ms');
    final mono = await const MethodChannel('listbench/extras').invokeMethod<int>('startMono');
    Probe.log('startMono kind=flutter ms=$mono');
  });
}

class ListBenchApp extends StatelessWidget {
  const ListBenchApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) =>
        ThemeData(colorSchemeSeed: const Color(0xFF6750A4), brightness: b, useMaterial3: true);
    final mode = BenchAutoRun.mode;
    final uneven = BenchAutoRun.uneven;
    return MaterialApp(
      title: 'List Benchmarks',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      // the phone runs in its dark theme; in the browser, as the DrawnUI twin, always dark
      themeMode: kIsWeb ? ThemeMode.dark : ThemeMode.system,
      // lists also scroll by dragging with the mouse, as the DrawnUI twin's (Flutter's default leaves the mouse out)
      scrollBehavior: const MaterialScrollBehavior().copyWith(dragDevices: PointerDeviceKind.values.toSet()),
      home: switch (mode) {
        'list' => ListPage(uneven: uneven, autorun: true),
        // the list with one cold run and no protocol: to look at it and to time the start
        'view' => ListPage(uneven: uneven),
        'loadmore' => LoadMorePage(uneven: uneven, autorun: true),
        _ => const _Menu(),
      },
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu();

  @override
  Widget build(BuildContext context) {
    final p = RowPalette.of(context);
    final scheme = Theme.of(context).colorScheme;
    Widget entry(String title, String subtitle, IconData icon, Widget Function() page) => Card.filled(
          color: p.header,
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            leading: CircleAvatar(backgroundColor: scheme.primaryContainer, child: Icon(icon, color: scheme.primary)),
            title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text(subtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => page())),
          ),
        );

    return Scaffold(
      backgroundColor: p.page,
      appBar: AppBar(title: const Text('Benchmarks Flutter')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('10,000 rows, same data and look in DrawnUI and Flutter.',
              style: TextStyle(color: p.text.withValues(alpha: 0.75))),
          const SizedBox(height: 16),
          Column(
            spacing: 10,
            children: [
              entry('Even rows', 'Every row same height', Icons.view_agenda_outlined,
                  () => const ListPage(uneven: false)),
              entry('Uneven rows', 'A bio of 1 to 4 lines', Icons.notes, () => const ListPage(uneven: true)),
              entry('Load more', 'Endless feed, 50-row pages', Icons.dynamic_feed_outlined,
                  () => const LoadMorePage(uneven: false)),
              entry('Load more, uneven', 'Endless feed with bios', Icons.playlist_add,
                  () => const LoadMorePage(uneven: true)),
            ],
          ),
        ],
      ),
    );
  }
}
