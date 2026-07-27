package com.example.roadsos_app

import android.content.Context
import android.hardware.camera2.CameraManager
import android.media.AudioManager
import android.os.Build
import android.telephony.PhoneStateListener
import android.telephony.TelephonyCallback
import android.telephony.TelephonyManager
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var phoneStateListener: PhoneStateListener? = null
    private var telephonyCallback: Any? = null
    private var savedVolume: Int = -1
    private var savedVoiceCallVolume: Int = -1
    private var savedMusicVolume: Int = -1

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
                    "configureCallAudio" -> {
                        savedVoiceCallVolume = audioManager.getStreamVolume(AudioManager.STREAM_VOICE_CALL)
                        savedMusicVolume = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                        audioManager.mode = AudioManager.MODE_IN_CALL
                        audioManager.isSpeakerphoneOn = true
                        val maxVoice = audioManager.getStreamMaxVolume(AudioManager.STREAM_VOICE_CALL)
                        val maxMusic = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        audioManager.setStreamVolume(AudioManager.STREAM_VOICE_CALL, maxVoice, 0)
                        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, maxMusic, 0)
                        result.success(null)
                    }
                    "restoreCallAudio" -> {
                        audioManager.mode = AudioManager.MODE_NORMAL
                        audioManager.isSpeakerphoneOn = false
                        if (savedVoiceCallVolume >= 0) {
                            audioManager.setStreamVolume(AudioManager.STREAM_VOICE_CALL, savedVoiceCallVolume, 0)
                            savedVoiceCallVolume = -1
                        }
                        if (savedMusicVolume >= 0) {
                            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, savedMusicVolume, 0)
                            savedMusicVolume = -1
                        }
                        result.success(null)
                    }
                    "setTorchMode" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        try {
                            val cameraManager = getSystemService(Context.CAMERA_SERVICE) as CameraManager
                            val cameraId = cameraManager.cameraIdList[0]
                            cameraManager.setTorchMode(cameraId, on)
                            result.success(null)
                        } catch (e: Exception) {
                            result.success(null)
                        }
                    }
                    "maxVolume" -> {
                        savedVolume = audioManager.getStreamVolume(AudioManager.STREAM_MUSIC)
                        val max = audioManager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
                        audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, max, 0)
                        result.success(savedVolume)
                    }
                    "restoreVolume" -> {
                        val volume = call.argument<Int>("volume") ?: savedVolume
                        if (volume >= 0) {
                            audioManager.setStreamVolume(AudioManager.STREAM_MUSIC, volume, 0)
                        }
                        result.success(null)
                    }
                    "setScreenBrightness" -> {
                        val brightness = (call.argument<Double>("brightness") ?: 1.0).toFloat()
                        runOnUiThread {
                            val params = window.attributes
                            params.screenBrightness = brightness
                            window.attributes = params
                        }
                        result.success(null)
                    }
                    "setKeepScreenOn" -> {
                        val on = call.argument<Boolean>("on") ?: false
                        runOnUiThread {
                            if (on) {
                                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            } else {
                                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                            }
                        }
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "com.safepulse/call_state")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    val telephonyManager = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager

                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        val callback = object : TelephonyCallback(), TelephonyCallback.CallStateListener {
                            override fun onCallStateChanged(state: Int) {
                                val stateStr = when (state) {
                                    TelephonyManager.CALL_STATE_IDLE -> "idle"
                                    TelephonyManager.CALL_STATE_RINGING -> "ringing"
                                    TelephonyManager.CALL_STATE_OFFHOOK -> "offhook"
                                    else -> "unknown"
                                }
                                events?.success(stateStr)
                            }
                        }
                        telephonyManager.registerTelephonyCallback(mainExecutor, callback)
                        telephonyCallback = callback
                    } else {
                        @Suppress("DEPRECATION")
                        val listener = object : PhoneStateListener() {
                            @Deprecated("Deprecated in API 31")
                            override fun onCallStateChanged(state: Int, phoneNumber: String?) {
                                val stateStr = when (state) {
                                    TelephonyManager.CALL_STATE_IDLE -> "idle"
                                    TelephonyManager.CALL_STATE_RINGING -> "ringing"
                                    TelephonyManager.CALL_STATE_OFFHOOK -> "offhook"
                                    else -> "unknown"
                                }
                                events?.success(stateStr)
                            }
                        }
                        @Suppress("DEPRECATION")
                        telephonyManager.listen(listener, PhoneStateListener.LISTEN_CALL_STATE)
                        phoneStateListener = listener
                    }
                }

                override fun onCancel(arguments: Any?) {
                    val telephonyManager = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        (telephonyCallback as? TelephonyCallback)?.let {
                            telephonyManager.unregisterTelephonyCallback(it)
                        }
                        telephonyCallback = null
                    } else {
                        @Suppress("DEPRECATION")
                        telephonyManager.listen(phoneStateListener, PhoneStateListener.LISTEN_NONE)
                        phoneStateListener = null
                    }
                }
            })
    }
}
