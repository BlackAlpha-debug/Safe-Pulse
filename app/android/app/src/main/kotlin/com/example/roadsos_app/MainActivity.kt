package com.example.roadsos_app

import android.content.Context
import android.media.AudioManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.safepulse/audio")
            .setMethodCallHandler { call, result ->
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                when (call.method) {
                    "setSpeakerphone" -> {
                        audioManager.isSpeakerphoneOn = call.argument<Boolean>("on") ?: false
                        result.success(null)
                    }
                    "setTtsStreamToCall" -> {
                        audioManager.mode = AudioManager.MODE_IN_COMMUNICATION
                        result.success(null)
                    }
                    "restoreTtsStream" -> {
                        audioManager.mode = AudioManager.MODE_NORMAL
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }
}
