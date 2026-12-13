package com.judgy.judgy

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

/** Starts watching again after a reboot or an app update, if it was on. */
class BootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            Intent.ACTION_BOOT_COMPLETED, Intent.ACTION_MY_PACKAGE_REPLACED ->
                if (WatchService.isEnabled(context) && JudgyChannel.hasUsageAccess(context)) {
                    WatchService.start(context)
                }
        }
    }
}
