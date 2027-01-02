package com.kasun.linkvault

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import java.util.Calendar

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "linkvault_reminders"
        const val EXTRA_LINK_ID = "link_id"
        const val EXTRA_TITLE = "link_title"
        const val EXTRA_URL = "link_url"
        const val EXTRA_IS_PRIVATE = "link_is_private"
        const val EXTRA_AUTO_OPEN = "link_auto_open"
        const val EXTRA_OPEN_MODE = "link_open_mode"
        const val EXTRA_REPEAT_RULE = "link_repeat_rule"
        const val ACTION_SNOOZE = "com.kasun.linkvault.SNOOZE_REMINDER"

        fun schedule(
            context: Context,
            id: String,
            title: String,
            url: String,
            triggerAtMs: Long,
            isPrivate: Boolean,
            autoOpen: Boolean,
            openMode: String,
            repeatRule: String
        ) {
            if (id.isEmpty() || url.isEmpty() || triggerAtMs <= System.currentTimeMillis()) return
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = Intent(context, ReminderReceiver::class.java).apply {
                putExtra(EXTRA_LINK_ID, id)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_URL, url)
                putExtra(EXTRA_IS_PRIVATE, isPrivate)
                putExtra(EXTRA_AUTO_OPEN, autoOpen)
                putExtra(EXTRA_OPEN_MODE, openMode)
                putExtra(EXTRA_REPEAT_RULE, repeatRule)
            }
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                id.hashCode(),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            alarmManager.setAndAllowWhileIdle(
                AlarmManager.RTC_WAKEUP,
                triggerAtMs,
                pendingIntent
            )
        }

        fun nextOccurrenceMs(fromMs: Long, repeatRule: String): Long? {
            if (repeatRule.isBlank() || repeatRule == "none") return null
            val cal = Calendar.getInstance().apply { timeInMillis = maxOf(fromMs, System.currentTimeMillis()) }
            when (repeatRule) {
                "daily" -> cal.add(Calendar.DAY_OF_YEAR, 1)
                "weekdays" -> {
                    do {
                        cal.add(Calendar.DAY_OF_YEAR, 1)
                    } while (cal.get(Calendar.DAY_OF_WEEK) == Calendar.SATURDAY ||
                        cal.get(Calendar.DAY_OF_WEEK) == Calendar.SUNDAY
                    )
                }
                "weekly" -> cal.add(Calendar.WEEK_OF_YEAR, 1)
                else -> return null
            }
            return cal.timeInMillis
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val linkId = intent.getStringExtra(EXTRA_LINK_ID) ?: return
        val title = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() } ?: "Saved Link"
        val url = intent.getStringExtra(EXTRA_URL) ?: return
        val isPrivate = intent.getBooleanExtra(EXTRA_IS_PRIVATE, false)
        val autoOpen = intent.getBooleanExtra(EXTRA_AUTO_OPEN, false)
        val openMode = intent.getStringExtra(EXTRA_OPEN_MODE) ?: "smart"
        val repeatRule = intent.getStringExtra(EXTRA_REPEAT_RULE) ?: "none"

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        val notifId = linkId.hashCode()

        // Handle Snooze +10m directly from notification button
        if (intent.action == ACTION_SNOOZE) {
            manager.cancel(notifId)
            val snoozeAt = System.currentTimeMillis() + 10L * 60L * 1000L
            schedule(context, linkId, title, url, snoozeAt, isPrivate, autoOpen, openMode, repeatRule)
            return
        }

        // Reschedule recurring reminder automatically
        nextOccurrenceMs(System.currentTimeMillis(), repeatRule)?.let { nextMs ->
            schedule(context, linkId, title, url, nextMs, isPrivate, autoOpen, openMode, repeatRule)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "LinkVault Reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Reminders for saved links with optional auto-open & playback"
            }
            manager.createNotificationChannel(channel)
        }

        val target = AppRouter.resolveTarget(url)
        val installedAppName = if (openMode != "browser" && target.candidatePackages.isNotEmpty()) {
            val hasApp = target.candidatePackages.any { AppRouter.isPackageInstalled(context, it) }
            if (hasApp) target.appName else null
        } else {
            null
        }

        // Attempt auto-open directly when enabled & not private
        var autoLaunched = false
        if (autoOpen && !isPrivate) {
            val launch = AppRouter.launchSmart(
                context = context,
                rawUrl = url,
                openMode = openMode,
                preferChrome = true,
                autoPlay = true
            )
            autoLaunched = launch.opened
        }

        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            action = MainActivity.ACTION_OPEN_REMINDER_LINK
            putExtra(EXTRA_LINK_ID, linkId)
            putExtra(EXTRA_URL, url)
            putExtra(EXTRA_IS_PRIVATE, isPrivate)
            putExtra(EXTRA_OPEN_MODE, openMode)
            putExtra(EXTRA_AUTO_OPEN, autoOpen)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }

        val contentPendingIntent = PendingIntent.getActivity(
            context,
            notifId,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val snoozeIntent = Intent(context, ReminderReceiver::class.java).apply {
            action = ACTION_SNOOZE
            putExtra(EXTRA_LINK_ID, linkId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_URL, url)
            putExtra(EXTRA_IS_PRIVATE, isPrivate)
            putExtra(EXTRA_AUTO_OPEN, autoOpen)
            putExtra(EXTRA_OPEN_MODE, openMode)
            putExtra(EXTRA_REPEAT_RULE, repeatRule)
        }
        val snoozePendingIntent = PendingIntent.getBroadcast(
            context,
            notifId + 1,
            snoozeIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val displayHost = try {
            Uri.parse(url).host?.removePrefix("www.") ?: url
        } catch (_: Exception) {
            url
        }

        val openLabel = when {
            installedAppName != null && target.isMedia -> "Play in $installedAppName"
            installedAppName != null -> "Open in $installedAppName"
            target.isMedia -> "Open & Play"
            else -> "Open"
        }

        val contentText = when {
            isPrivate -> "Tap to unlock LinkVault and view"
            autoLaunched && installedAppName != null -> "Opened in $installedAppName"
            autoLaunched -> "Opened $displayHost in browser"
            installedAppName != null -> "Tap to open in $installedAppName"
            else -> "Tap to open $displayHost"
        }

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_qs_save_link)
            .setContentTitle(if (isPrivate) "Private Link Reminder" else title)
            .setContentText(contentText)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setAutoCancel(true)
            .setContentIntent(contentPendingIntent)
            .addAction(0, openLabel, contentPendingIntent)
            .addAction(0, "Snooze 10m", snoozePendingIntent)

        // When auto-open is enabled on locked/restricted screens, attach full-screen intent
        if (autoOpen && !isPrivate && !autoLaunched) {
            builder.setFullScreenIntent(contentPendingIntent, true)
        }

        manager.notify(notifId, builder.build())
    }
}
