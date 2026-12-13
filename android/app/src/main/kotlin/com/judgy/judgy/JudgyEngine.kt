package com.judgy.judgy

import android.app.Activity
import android.content.Context
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor
import java.lang.ref.WeakReference

/**
 * Keeps one Flutter engine (and so one Dart brain) alive for the whole
 * process. The screen attaches to it when open; the [WatchService] keeps the
 * process alive when the screen is closed, so Judgy never stops ticking.
 */
object JudgyEngine {
    private const val ENGINE_ID = "judgy_brain"

    /** The visible screen, if any. Needed to ask for runtime permissions. */
    var activity: WeakReference<Activity>? = null

    @Synchronized
    fun ensure(context: Context): FlutterEngine {
        FlutterEngineCache.getInstance().get(ENGINE_ID)?.let { return it }
        val app = context.applicationContext
        // The constructor loads Flutter and registers the pub plugins.
        val engine = FlutterEngine(app)
        JudgyChannel.register(app, engine)
        engine.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint.createDefault())
        FlutterEngineCache.getInstance().put(ENGINE_ID, engine)
        return engine
    }
}
