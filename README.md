# ListBench Flutter

Flutter twin of [DrawnUi.ListBench](../DrawnUi.ListBench): the same 10,000-row list, the same data, the same row and the same measurements, so Flutter's numbers sit next to the DrawnUI and MAUI CollectionView numbers from the same phone.

## Same as the .NET bench

- **Data**: the seeded generator of the bench (`.NET Random(42)` ported, byte-identical JSON, checked by `test/data_test.dart`), the same four timed phases (JSON, LINQ, Dates, Bind), logged as `LISTBENCH result`.
- **Row**: avatar with initials, name, email, two tag pills, score pill, department, status dot; the same sizes, paddings and colors. Uneven rows add the 1 to 4 line bio.
- **Even rows**: `ListView.builder` with `prototypeItem` (every row has the height of the first, like DrawnUI `MeasureFirst`). **Uneven rows**: every row measured as it comes.
- **List protocol**: 1 cold + 14 warm runs, then one scroll of 20,000 points at constant speed over 5 seconds, moved once per frame.
- **Load more**: 50-row pages, next page asked 20 rows before the end, 800 ms simulated network, 12 s of real flings sent by adb.

## What is measured

`LISTBENCH scroll kind=flutter`:

- `frames / median / p95 / p99 / max / long`: gaps between frames on the UI clock (as the bench counts the native list on Choreographer);
- `render: frames / median / p95 / p99 / long`: gaps between frames the raster thread finished (as the bench counts DrawnUI on its render thread), with `busy` (vsync to raster end), `build` (UI thread: build, layout, paint) and `raster` times;
- `long` = frames over 1.5x the median frame; `ws` = resident memory; `rowBuilds` = rows built during the scroll; `reload` = bind to the first frame with rows.

`LISTBENCH longframes`: each long frame, which side took the time (`build` or `raster`) and how many rows were built in it.

Flutter builds rows on the UI thread before the frame, so it never shows blank rows.

## Run

```
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n com.drawnui.listbench_flutter/.MainActivity -e BENCH_AUTORUN list -e BENCH_ROWS uneven
adb logcat | grep LISTBENCH
```

- `BENCH_AUTORUN`: `list` or `loadmore`
- `BENCH_ROWS`: `even` (default) or `uneven`

`dev/run-all.sh` runs all four checks. Without extras the app opens a menu of the four lists.
