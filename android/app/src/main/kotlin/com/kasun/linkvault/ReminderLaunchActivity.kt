package com.kasun.linkvault

import android.app.Activity
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Bundle
import android.view.WindowManager

/**
 * Lightweight trampoline activity launched when a scheduled auto-open reminder fires.
 * Running the target launch from an Activity context avoids Android 10-15 silent
 * background-activity-launch blocks from BroadcastReceiver and wakes locked screens.
 */
class ReminderLaunchActivity : Activity() {
    private var launched = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(true)
            setTurnScreenOn(true)
        } else {
            @Suppress("DEPRECATION")
            window.addFlags(
                WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_DISMISS_KEYGUARD
            )
        }

        handleReminderIntent(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        launched = false
        handleReminderIntent(intent)
    }

    private fun handleReminderIntent(intent: Intent?) {
        if (launched || intent == null) return
        val linkId = intent.getStringExtra(ReminderReceiver.EXTRA_LINK_ID).orEmpty()
        val url = intent.getStringExtra(ReminderReceiver.EXTRA_URL).orEmpty()
        val isPrivate = intent.getBooleanExtra(ReminderReceiver.EXTRA_IS_PRIVATE, false)
        val openMode = intent.getStringExtra(ReminderReceiver.EXTRA_OPEN_MODE) ?: "smart"

        if (url.isBlank()) {
            finish()
            return
        }

        if (isPrivate) {
            launched = true
            val appIntent = Intent(this, MainActivity::class.java).apply {
                action = MainActivity.ACTION_OPEN_REMINDER_LINK
                putExtra(ReminderReceiver.EXTRA_LINK_ID, linkId)
                putExtra(ReminderReceiver.EXTRA_URL, url)
                putExtra(ReminderReceiver.EXTRA_IS_PRIVATE, true)
                putExtra(ReminderReceiver.EXTRA_OPEN_MODE, openMode)
                putExtra(ReminderReceiver.EXTRA_AUTO_OPEN, true)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            startActivity(appIntent)
            finish()
            return
        }

        val keyguard = getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && keyguard.isKeyguardLocked) {
            // Try dismissing keyguard smoothly so the browser or target app opens immediately
            keyguard.requestDismissKeyguard(
                this,
                object : KeyguardManager.KeyguardDismissCallback() {
                    override fun onDismissSucceeded() {
                        launchTarget(linkId, url, openMode)
                    }

                    override fun onDismissCancelled() {
                        finish()
                    }

                    override fun onDismissError() {
                        launchTarget(linkId, url, openMode)
                    }
                }
            )
        } else {
            launchTarget(linkId, url, openMode)
        }
    }

    private fun launchTarget(linkId: String, url: String, openMode: String) {
        if (launched) return
        launched = true
        val res = AppRouter.launchSmart(
            context = this,
            rawUrl = url,
            openMode = openMode,
            preferChrome = true,
            autoPlay = true
        )
        if (res.opened && linkId.isNotEmpty()) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(linkId.hashCode())
        }
        finish()
    }
}
