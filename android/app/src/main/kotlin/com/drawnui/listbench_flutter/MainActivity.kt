package com.drawnui.listbench_flutter

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/** Hands the launch extras (adb shell am start ... -e BENCH_AUTORUN list -e BENCH_ROWS uneven) to Dart. */
class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "listbench/extras").setMethodCallHandler { _, result ->
            val extras = intent?.extras
            result.success(mapOf(
                "BENCH_AUTORUN" to extras?.getString("BENCH_AUTORUN"),
                "BENCH_ROWS" to extras?.getString("BENCH_ROWS"),
            ))
        }
    }
}
