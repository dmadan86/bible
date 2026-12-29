package app.waves.bible

import android.content.res.Configuration
import androidx.lifecycle.Lifecycle
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : AudioServiceActivity() {
    private var miniPlayer: MiniPlayer? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        miniPlayer = MiniPlayer(this, flutterEngine.dartExecutor.binaryMessenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        miniPlayer?.dispose()
        miniPlayer = null
        super.cleanUpFlutterEngine(flutterEngine)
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
