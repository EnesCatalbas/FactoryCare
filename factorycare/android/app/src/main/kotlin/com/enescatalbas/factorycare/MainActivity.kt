// P-18.1 – Android'de küçültme
package com.enescatalbas.factorycare

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "factorycare/photo")
            .setMethodCallHandler { call, result ->
                if (call.method != "shrink") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val path = call.argument<String>("path")!!
                val maxSide = call.argument<Int>("maxSide")!!
                val maxBytes = call.argument<Int>("maxBytes")!!
                // Off the UI thread, so the page stays smooth meanwhile.
                thread {
                    val jpeg = try {
                        PhotoShrinker.shrink(path, maxSide, maxBytes)
                    } catch (e: Exception) {
                        null
                    } catch (e: OutOfMemoryError) {
                        null
                    }
                    runOnUiThread {
                        if (jpeg == null) {
                            result.error("unreadable", "The photo could not be read.", null)
                        } else {
                            result.success(jpeg)
                        }
                    }
                }
            }
    }
}
