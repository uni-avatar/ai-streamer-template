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
                    val hostId = call.argument<String>("hostId")
                    val key = call.argument<String>("key")
                    if (hostId.isNullOrBlank() || key?.startsWith("pk_live_") != true) {
                        result.error("invalid_call", "Host and access key are required", null)
                        return@setMethodCallHandler
                    }
                    startActivity(Intent(this, WebDemoActivity::class.java)
                        .putExtra("hostId", hostId).putExtra("key", key))
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}
