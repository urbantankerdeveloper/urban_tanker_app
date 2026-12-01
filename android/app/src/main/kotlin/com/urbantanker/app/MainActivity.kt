package com.urbantanker.app

import android.media.AudioAttributes
import android.media.MediaPlayer
import android.view.WindowManager
import java.io.File
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    // Screens that hold sensitive data each request the flag. It stays set until the last one clears it.
    private var secureRequests = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "urban_tanker/secure")
            .setMethodCallHandler { call, result ->
                if (call.method != "setSecure") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val secure = call.argument<Boolean>("secure") ?: false
                if (secure) {
                    secureRequests++
                } else if (secureRequests > 0) {
                    secureRequests--
                }
                if (secureRequests > 0) {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                } else {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                }
                result.success(null)
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "urban_tanker/order_alert")
            .setMethodCallHandler { call, result ->
                if (call.method != "play") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val bytes = call.arguments as? ByteArray
                if (bytes == null || bytes.isEmpty()) {
                    result.error("invalid_audio", "The order alert audio was empty.", null)
                    return@setMethodCallHandler
                }

                val audioFile = File.createTempFile("order-alert-", ".wav", cacheDir)
                try {
                    audioFile.writeBytes(bytes)
                    val player = MediaPlayer()
                    player.setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_NOTIFICATION)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build(),
                    )
                    player.setDataSource(audioFile.absolutePath)
                    player.setOnPreparedListener {
                        try {
                            it.start()
                            result.success(null)
                        } catch (error: Exception) {
                            it.release()
                            audioFile.delete()
                            result.error("playback_failed", error.message, null)
                        }
                    }
                    player.setOnCompletionListener {
                        it.release()
                        audioFile.delete()
                    }
                    player.setOnErrorListener { current, _, _ ->
                        current.release()
                        audioFile.delete()
                        result.error("playback_failed", "Could not play the order alert.", null)
                        true
                    }
                    player.prepareAsync()
                } catch (error: Exception) {
                    audioFile.delete()
                    result.error("playback_failed", error.message, null)
                }
            }
    }
}
