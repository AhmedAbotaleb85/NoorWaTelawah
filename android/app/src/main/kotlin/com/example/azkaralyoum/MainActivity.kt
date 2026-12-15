package com.gdary.quran.noor

import android.content.Intent
import android.view.WindowManager
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {
  private val wakelockChannel = "com.gdary.quran.noor/screen_wakelock"
  private val shareChannel = "com.gdary.quran.noor/share"

  override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
    super.configureFlutterEngine(flutterEngine)
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, wakelockChannel)
      .setMethodCallHandler { call, result ->
        if (call.method == "setKeepScreenOn") {
          val enabled = call.argument<Boolean>("enabled") ?: false
          runOnUiThread {
            if (enabled) {
              window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
              window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
          }
          result.success(null)
        } else {
          result.notImplemented()
        }
      }
    MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shareChannel)
      .setMethodCallHandler { call, result ->
        if (call.method == "shareText") {
          val text = call.argument<String>("text")
          if (text.isNullOrBlank()) {
            result.error("invalid_argument", "Text to share is required", null)
          } else {
            val intent = Intent(Intent.ACTION_SEND).apply {
              type = "text/plain"
              putExtra(Intent.EXTRA_TEXT, text)
              call.argument<String>("subject")?.let {
                putExtra(Intent.EXTRA_SUBJECT, it)
              }
            }
            startActivity(Intent.createChooser(intent, null))
            result.success(null)
          }
        } else {
          result.notImplemented()
        }
      }
  }
}
