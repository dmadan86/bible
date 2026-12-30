package app.waves.bible

import android.app.Activity
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.os.Build
import android.util.Rational
import androidx.annotation.RequiresApi
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** The small window that goes on reading aloud over other apps. */
class MiniPlayer(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "app.waves.bible/mini_player")
    private val works =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)
    private var playing = false

    private val taps = object : BroadcastReceiver() {
        override fun onReceive(context: Context, intent: Intent) {
            channel.invokeMethod("tapped", intent.getStringExtra(BUTTON))
        }
    }

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "playing") {
                playing = call.arguments as Boolean
                if (works && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    activity.setPictureInPictureParams(params())
                }
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
        ContextCompat.registerReceiver(
            activity,
            taps,
            IntentFilter(TAPPED),
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        activity.unregisterReceiver(taps)
    }

    fun onChanged(isSmall: Boolean) = channel.invokeMethod("small", isSmall)

    fun onClosed() = channel.invokeMethod("closed", null)

    /** Newer systems open the window themselves. */
    fun onLeave() {
        if (!playing || !works) return
        if (Build.VERSION.SDK_INT !in Build.VERSION_CODES.O until Build.VERSION_CODES.S) return
        try {
            activity.enterPictureInPictureMode(params())
        } catch (_: IllegalStateException) {
            // Turned off for this app in the settings of the phone.
        }
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun params(): PictureInPictureParams {
        val builder = PictureInPictureParams.Builder()
            .setAspectRatio(Rational(3, 2))
            .setActions(
                listOf(
                    button("previous", "Verse before", R.drawable.ic_mini_previous),
                    if (playing) {
                        button("toggle", "Pause", R.drawable.ic_mini_pause)
                    } else {
                        button("toggle", "Play", R.drawable.ic_mini_play)
                    },
                    button("next", "Next verse", R.drawable.ic_mini_next),
                ),
            )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setAutoEnterEnabled(playing).setSeamlessResizeEnabled(false)
        }
        return builder.build()
    }

    @RequiresApi(Build.VERSION_CODES.O)
    private fun button(name: String, title: String, icon: Int): RemoteAction {
        val intent = Intent(TAPPED).setPackage(activity.packageName).putExtra(BUTTON, name)
        val tap = PendingIntent.getBroadcast(
            activity,
            name.hashCode(),
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )
        return RemoteAction(Icon.createWithResource(activity, icon), title, title, tap)
    }

    private companion object {
        const val TAPPED = "app.waves.bible.MINI_PLAYER_TAPPED"
        const val BUTTON = "button"
    }
}
