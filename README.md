# DrawnUi.ListBench.Flutter

Benchmark app: a 10,000-row recycled list built with Flutter, for Android and the browser. For internal use and anyone interested in measuring lists on a phone.

One of three twin apps running the same benchmark:

| App | Built with | Repo |
|---|---|---|
| Flutter | Flutter 3.50 `ListView.builder` | this repo |
| DrawnUI for Rust | `drawnui` crate, Skia, Vulkan | [DrawnUi.ListBench.Rust](https://github.com/DrawnUi/DrawnUi.ListBench.Rust) |
| .NET MAUI | DrawnUI for .NET list and MAUI `CollectionView` in one app | [DrawnUi.ListBench](https://github.com/DrawnUi/DrawnUi.ListBench) |

All three use same data, same row design and size, same menu and header, same Roboto font (from the phone on Android, shipped with the page in the browser), and same measurements.

## What the app does

- **Data**: 10,000 contact cards from a seeded generator. It's a port of .NET's `Random(42)` and produces JSON byte for byte identical to the .NET bench (`test/data_test.dart` checks it). Same four timed phases as the original: JSON, LINQ, Dates, Bind.
- **Row**: avatar with initials, name, email, two tag pills, score pill, department and status dot. Rows of different heights add a bio of 1 to 4 lines.
- **Rows of same height**: `ListView.builder` with `prototypeItem`, so every row gets the height of the first one. **Rows of different heights**: each row is measured as it comes.
- **List test**: 1 cold and 14 warm loads, then one scroll of 20,000 points at constant speed over 5 seconds, moved once per frame from code.
- **Endless feed**: 50-row pages, next page asked 20 rows before the end, 800 ms of simulated network, 16 real flings over 12 s, sent through Android's input system.

## What is measured

Measured from outside the apps, the same way for every app: `dev/measure.sh` in [DrawnUi.ListBench](https://github.com/DrawnUi/DrawnUi.ListBench) reads the frames the phone actually showed from Android's compositor (`dumpsys SurfaceFlinger --latency`), and Chrome's own frame trace for the web builds.

- Late frame: a gap of more than 1.5 refreshes between two frames on screen.
- Rows on screen after reload: from binding the new items to the first frame the display showed with rows (median of the 14 warm reloads).
- Endless feed: scored only while the list moves; every app gets the same 16 flings through Android's input system.
- Rounds with the apps in a different order each round, Do Not Disturb on; runs where the phone had capped its CPU, was hot or low on battery are left out.

The app's own `LISTBENCH` lines are its marks for that script, plus its own diagnostics. Each check prints `LISTBENCH` lines to logcat (tag `flutter`):

- `LISTBENCH scroll kind=flutter`:
  - `frames`, `median`, `p95`, `p99`, `max`: gaps between frames on the UI clock;
  - `render: ...`: gaps between frames the raster thread finished, with `busy` (vsync to raster end), `build` (UI thread: build, layout, paint) and `raster` times;
  - `long`: late frames, over 1.5 times the median frame;
  - `ws`: resident memory;
  - `rowBuilds`: rows built during the scroll;
  - `reload`: from binding the new items to the first frame that shows rows.
- `LISTBENCH longframes`: each late frame, which side took the time (`build` or `raster`) and how many rows were built in it.

App start can be read from a screen recording, frame by frame: from the tap on the icon to the first frame where the app's content starts to appear, from a stopped app that is not on its first run after install.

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

## Build for the browser

Live builds: [listbench.drawnui.net](https://listbench.drawnui.net) (DrawnUI for Rust), [listbenchfl.drawnui.net](https://listbenchfl.drawnui.net) (Flutter, WebAssembly), [listbenchfljs.drawnui.net](https://listbenchfljs.drawnui.net) (Flutter, standard JavaScript build).

```
flutter build web --release --wasm --no-web-resources-cdn -o build/web-wasm   # WebAssembly build
flutter build web --release --no-web-resources-cdn -o build/web-js            # standard build (app code in JavaScript)
```

Serve the folder over http (`web/_headers` holds the response headers the sites use). In the browser the app is always dark, prepares its data on the main thread and also scrolls by dragging with the mouse. Checks run from the page address: `?bench=list|loadmore|view&rows=even|uneven`, results in the browser console.

## Links

- DrawnUI for Rust: [repo](https://github.com/DrawnUi/DrawnUi.Rust), [crate](https://crates.io/crates/drawnui)
- DrawnUI for .NET: [drawnui.net](https://drawnui.net)
- Data generator and row design: "Virtual list (10k items)" page of the [HorusStudio Material Design Controls](https://github.com/HorusSoftwareUY/Maui.MaterialDesignControls) sample by Seba Cabrera
