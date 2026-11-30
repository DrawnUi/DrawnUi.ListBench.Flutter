# DrawnUi.ListBench.Flutter

10,000-row recycled list on Android, built with Flutter. It's one of three twin apps that run the same benchmark:

| App | Built with | Repo |
|---|---|---|
| Flutter | Flutter 3.50 `ListView.builder` | this repo |
| DrawnUI for Rust | `drawnui` crate, Skia, Vulkan | [DrawnUi.ListBench.Rust](https://github.com/taublast/DrawnUi.ListBench.Rust) |
| .NET MAUI | DrawnUI for .NET list and MAUI `CollectionView` in one app | [DrawnUi.ListBench](https://github.com/taublast/DrawnUi.ListBench) |

All three use same data, same row design and size, same menu and header, same Roboto font from the phone, and same measurements.

## Results

Blackview BV8800 (90 Hz screen), Android, Release builds, 3 runs each.

| | DrawnUI for Rust | Flutter |
|---|---|---|
| **General** | | |
| App start: tap on icon to first content<br><sub>median of 20 starts</sub> | 0.209 s (0.178–0.259) | 0.269 s (0.231–0.353) |
| Frames drawn while scrolling<br><sub>smoothness: a new picture on every screen refresh, 90 times a second</sub> | every frame | every frame |
| Endless feed: late frames in 12 s of flings | 0 | 0–2 |
| Endless feed: waiting at list end<br><sub>time at the end of the feed before the next page shows</sub> | 0–0.2 s | 0–0.4 s |
| **Rows of same height** | | |
| Late frames per scroll<br><sub>stutters: moments the picture froze for at least one refresh</sub> | 0 | 5–6 |
| Slowest 1% of frames<br><sub>worst hitches: 11 ms looks smooth, 100 ms is a freeze you see</sub> | 11.8–12.1 ms | 17.1–20.8 ms |
| Rows on screen after reload<br><sub>from new data to rows on screen</sub> | 10–11 ms | 19–31 ms |
| Memory | 224 MB | 226 MB |
| **Rows of different heights** | | |
| Late frames per scroll | 1 | 2–5 |
| Slowest 1% of frames | 12.0–12.4 ms | 13.8–17.3 ms |
| Rows on screen after reload | 9–12 ms | 13–25 ms |
| Memory | 290 MB | 225 MB |

All four lists side by side (with DrawnUI for .NET and CollectionView): [DrawnUi.ListBench](https://github.com/taublast/DrawnUi.ListBench).

## What the app does

- **Data**: 10,000 contact cards from a seeded generator. It's a port of .NET's `Random(42)` and produces JSON byte for byte identical to the .NET bench (`test/data_test.dart` checks it). Same four timed phases as the original: JSON, LINQ, Dates, Bind.
- **Row**: avatar with initials, name, email, two tag pills, score pill, department and status dot. Rows of different heights add a bio of 1 to 4 lines.
- **Rows of same height**: `ListView.builder` with `prototypeItem`, so every row gets the height of the first one. **Rows of different heights**: each row is measured as it comes.
- **List test**: 1 cold and 14 warm loads, then one scroll of 20,000 points at constant speed over 5 seconds, moved once per frame from code.
- **Endless feed**: 50-row pages, next page asked 20 rows before the end, 800 ms of simulated network, 12 s of real flings sent by adb.

## What is measured

Each check prints `LISTBENCH` lines to logcat (tag `flutter`):

- `LISTBENCH scroll kind=flutter`:
  - `frames`, `median`, `p95`, `p99`, `max`: gaps between frames on the UI clock;
  - `render: ...`: gaps between frames the raster thread finished, with `busy` (vsync to raster end), `build` (UI thread: build, layout, paint) and `raster` times;
  - `long`: late frames, over 1.5 times the median frame;
  - `ws`: resident memory;
  - `rowBuilds`: rows built during the scroll;
  - `reload`: from binding the new items to the first frame that shows rows.
- `LISTBENCH longframes`: each late frame, which side took the time (`build` or `raster`) and how many rows were built in it.

App start is read from screen recordings, frame by frame: from the tap on the icon to the first frame with content. The app was not on its first run after install. Both apps were started 20 times each, alternating, from a stopped app; DrawnUI for Rust showed its content first in all 20 rounds. The first frame with content is found by a script on the recording's own frame timestamps: the first frame where the app's content starts to appear, by the same rule for both apps.

## Build and run

You need Flutter 3.50 with the Android toolchain (`flutter doctor`). Gradle installs the NDK the project pins if it is missing. Every dependency comes from pub.dev.

```
flutter build apk --release
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell am start -n com.drawnui.listbench_flutter/.MainActivity -e BENCH_AUTORUN list -e BENCH_ROWS uneven
adb logcat | grep LISTBENCH
```

- `BENCH_AUTORUN`: `list` or `loadmore`
- `BENCH_ROWS`: `even` (default) or `uneven`
- Without extras the app opens a menu of the four lists.
- `dev/run-all.sh [rounds] [list|loadmore]` runs all four checks and prints the result lines.

## Links

- DrawnUI for Rust: [repo](https://github.com/DrawnUi/DrawnUi.Rust), [crate](https://crates.io/crates/drawnui), [demo in your browser](https://hellorust.drawnui.net)
- DrawnUI for .NET: [drawnui.net](https://drawnui.net)
- Data generator and row design: "Virtual list (10k items)" page of the [HorusStudio Material Design Controls](https://github.com/HorusSoftwareUY/Maui.MaterialDesignControls) sample by Seba Cabrera
