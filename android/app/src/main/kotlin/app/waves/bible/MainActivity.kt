package app.waves.bible

import android.content.Intent
import android.content.res.Configuration
import androidx.lifecycle.Lifecycle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    private var miniPlayer: MiniPlayer? = null
    private var dailyWidget: DailyWidgetLink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        miniPlayer = MiniPlayer(this, flutterEngine.dartExecutor.binaryMessenger)
        dailyWidget = DailyWidgetLink(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        miniPlayer?.dispose()
        miniPlayer = null
        dailyWidget?.dispose()
        dailyWidget = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        dailyWidget?.onIntent(intent)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        miniPlayer?.onLeave()
    }

    override fun onPictureInPictureModeChanged(isSmall: Boolean, newConfig: Configuration) {
        super.onPictureInPictureModeChanged(isSmall, newConfig)
        miniPlayer?.onChanged(isSmall)
        // The window was closed, not made large again.
        if (!isSmall && !lifecycle.currentState.isAtLeast(Lifecycle.State.STARTED)) {
            miniPlayer?.onClosed()
        }
    }
}
