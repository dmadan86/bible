package app.waves.bible

import android.app.Activity
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** What the app and its widget on the home screen tell each other. */
class DailyWidgetLink(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "app.waves.bible/daily_widget")
    private var tapped: String? = null

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                "keep" -> {
                    DailyWidget.keep(activity.applicationContext, call.arguments as String)
                    result.success(null)
                }
                "take" -> {
                    result.success(tapped)
                    tapped = null
                }
                "canAdd" -> result.success(canAdd())
                "add" -> result.success(add())
                else -> result.notImplemented()
            }
        }
        onIntent(activity.intent)
    }

    fun dispose() = channel.setMethodCallHandler(null)

    /** The app fetches the verse itself, as it may still be starting. */
    fun onIntent(intent: Intent?) {
        val verse = intent?.getStringExtra(DailyWidget.VERSE) ?: return
        // Not once more when the system brings the app back by itself.
        intent.removeExtra(DailyWidget.VERSE)
        if (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return
        tapped = verse
        channel.invokeMethod("tapped", null)
    }

    private fun canAdd(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            AppWidgetManager.getInstance(activity)?.isRequestPinAppWidgetSupported == true

    private fun add(): Boolean =
        canAdd() && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            AppWidgetManager.getInstance(activity).requestPinAppWidget(
                ComponentName(activity, DailyWidget::class.java),
                null,
                null,
            )
}
