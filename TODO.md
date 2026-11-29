# TODO

- Presented frames for all three lists: read SurfaceFlinger present times (`dumpsys SurfaceFlinger --latency <layer>`, last 127 frames, so sampled during the scroll) instead of each framework's own clock. Flutter's raster-finish gaps and DrawnUI's render-thread gaps are not proof of what reached the screen.
- `rows=` per long frame never shows: matching `currentSystemFrameTimeStamp` with `FrameTiming` vsync start fails. Match by frame number or drop it.
- iOS run on the Mac (agent-mac): Flutter iOS build, `BENCH_*` from launch environment, flings from code as the .NET bench does there.
