package com.judgy.judgy

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import java.lang.ref.WeakReference

/**
 * The screen. It borrows the long-lived engine from [JudgyEngine] instead of
 * making its own, so closing the screen does not stop Judgy's brain.
 */
class MainActivity : FlutterActivity() {
    companion object {
        const val ACTION_OPEN_HABITS = "com.judgy.judgy.OPEN_HABITS"

        /** A habit reminder was tapped; Dart picks this up and shows the tab. */
        var openHabits = false
    }

    private fun checkOpenHabits(intent: Intent?) {
        // Reopening from Recents repeats the old intent: that is not a tap.
        val again = (intent?.flags ?: 0) and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0
        if (intent?.action == ACTION_OPEN_HABITS && !again) openHabits = true
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        // Before super, which may start Dart.
        if (savedInstanceState == null) checkOpenHabits(intent)
        super.onCreate(savedInstanceState)
    }

    override fun onNewIntent(intent: Intent) {
        checkOpenHabits(intent)
        super.onNewIntent(intent)
    }

    override fun provideFlutterEngine(context: Context): FlutterEngine =
        JudgyEngine.ensure(context)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onResume() {
        super.onResume()
        JudgyEngine.activity = WeakReference(this)
        // A force stop drops alarms; opening the app brings them back.
        HabitReminders.sync(this)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        // Notifications just got allowed: show the one Android dropped.
        if (grantResults.any { it == PackageManager.PERMISSION_GRANTED }) {
            WatchService.repost(this)
        }
    }

    override fun onDestroy() {
        if (JudgyEngine.activity?.get() === this) JudgyEngine.activity = null
        super.onDestroy()
    }
}
