package com.uniavatar.dhlive

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.uniavatar.dhlive/webview")
            .setMethodCallHandler { call, result ->
                if (call.method == "open") {
                    startActivity(Intent(this, WebDemoActivity::class.java))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
