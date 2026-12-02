package com.drawnui.listbench_flutter

import android.os.SystemClock
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

/** Hands the launch extras (adb shell am start ... -e BENCH_AUTORUN list -e BENCH_ROWS uneven) to Dart. */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "listbench/extras").setMethodCallHandler { call, result ->
            when (call.method) {
                // when the process started on the monotonic clock (uptimeMillis, SurfaceFlinger's clock), the same way
                // the phone setting the DrawnUI twin reads (adb shell setprop debug.listbench view,even): a launch from
                // the icon carries no extras
                "setting" -> {
                    // read in-process (no getprop process: that would cost the start tens of ms)
                    val get = Class.forName("android.os.SystemProperties").getMethod("get", String::class.java)
                    result.success(get.invoke(null, "debug.listbench") as String)
                }
                "startMono" -> {
                    val fields = File("/proc/self/stat").readText().substringAfterLast(')').trim().split(' ')
                    val since = SystemClock.elapsedRealtime() - fields[19].toLong() * 10
                    result.success(SystemClock.uptimeMillis() - since)
                }
                // ms since the process started: /proc/self/stat start time (clock ticks since boot, 10 ms) against
                // the boot clock, the same way the Rust twin reads it
                "sinceStart" -> {
                    val fields = File("/proc/self/stat").readText().substringAfterLast(')').trim().split(' ')
                    val startTicks = fields[19].toLong() // field 22 of the line, counted after the command name
                    result.success(SystemClock.elapsedRealtime() - startTicks * 10)
                }
                else -> {
                    val extras = intent?.extras
                    result.success(mapOf(
                        "BENCH_AUTORUN" to extras?.getString("BENCH_AUTORUN"),
                        "BENCH_ROWS" to extras?.getString("BENCH_ROWS"),
                        "BENCH_DIAG" to extras?.getString("BENCH_DIAG"),
                    ))
                }
            }
        }
    }
}
