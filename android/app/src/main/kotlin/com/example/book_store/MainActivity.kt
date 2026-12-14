package com.example.book_store

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.book_store/app_settings"
        ).setMethodCallHandler { call, result ->
            if (call.method == "openAppSettings") {
                val intent = Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null)
                ).apply {
                    addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                }
                startActivity(intent)
                result.success(true)
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.book_store/scan_haptics"
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "playSuccess" -> result.success(triggerScanHaptic(isSuccess = true))
                "playFailure" -> result.success(triggerScanHaptic(isSuccess = false))
                else -> result.notImplemented()
            }
        }
    }

    private fun resolveVibrator(): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            getSystemService(VibratorManager::class.java)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun triggerScanHaptic(isSuccess: Boolean): Boolean {
        val vibrator = resolveVibrator() ?: return false
        if (!vibrator.hasVibrator()) return false

        return try {
            val timings = if (isSuccess) {
                // Single crisp confirmation pulse using the same waveform API as failure.
                longArrayOf(0L, 120L)
            } else {
                // Distinct double decline pulse when no matching book is found.
                longArrayOf(0L, 70L, 70L, 120L)
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createWaveform(timings, -1))
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(timings, -1)
            }
            true
        } catch (_: SecurityException) {
            false
        }
    }
}
