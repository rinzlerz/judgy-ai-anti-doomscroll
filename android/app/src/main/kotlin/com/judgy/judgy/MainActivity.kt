package com.judgy.judgy

import android.content.Context
import android.content.pm.PackageManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import java.lang.ref.WeakReference

/**
 * The screen. It borrows the long-lived engine from [JudgyEngine] instead of
 * making its own, so closing the screen does not stop Judgy's brain.
 */
class MainActivity : FlutterActivity() {
    override fun provideFlutterEngine(context: Context): FlutterEngine =
        JudgyEngine.ensure(context)

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun onResume() {
        super.onResume()
        JudgyEngine.activity = WeakReference(this)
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
