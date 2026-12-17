package app.phonedeck

import android.content.Intent
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null
    private var link: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // Reopening from the recent apps list repeats the old intent, so its link is ignored.
        val old = savedInstanceState != null ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        if (!old) link = pairingLink(intent)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "phonedeck/android").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeLink" -> {
                        result.success(link)
                        link = null
                    }
                    "developerSettings" -> {
                        openDeveloperSettings()
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        link = pairingLink(intent) ?: return
        channel?.invokeMethod("link", null)
    }

    private fun pairingLink(intent: Intent): String? =
        intent.takeIf { it.action == Intent.ACTION_VIEW }?.dataString

    private fun openDeveloperSettings() {
        try {
            startActivity(Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS))
        } catch (_: Exception) {
            // Hidden until Developer options are on, so open the main settings instead.
            startActivity(Intent(Settings.ACTION_SETTINGS))
        }
    }
}
