package com.kasun.linkvault

import android.app.ActivityManager
import android.app.AlarmManager
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import androidx.core.app.NotificationCompat
import org.json.JSONObject
import java.util.Calendar

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "linkvault_reminders_auto_open"
        private const val PREFS_NAME = "linkvault_reminders_store"
        private const val KEY_REMINDERS = "scheduled_reminders"

        const val EXTRA_LINK_ID = "link_id"
        const val EXTRA_TITLE = "link_title"
        const val EXTRA_URL = "link_url"
        const val EXTRA_IS_PRIVATE = "link_is_private"
        const val EXTRA_AUTO_OPEN = "link_auto_open"
        const val EXTRA_OPEN_MODE = "link_open_mode"
        const val EXTRA_REPEAT_RULE = "link_repeat_rule"

        const val ACTION_TRIGGER = "com.kasun.linkvault.TRIGGER_REMINDER"
        const val ACTION_SNOOZE = "com.kasun.linkvault.SNOOZE_REMINDER"

        private fun requestCodeFor(id: String, offset: Int): Int {
            return (id.hashCode() and 0x7FFFFF00) + offset
        }

        private fun readStore(context: Context): JSONObject {
            val raw = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .getString(KEY_REMINDERS, null)
            return if (raw.isNullOrBlank()) {
                JSONObject()
            } else {
                try {
                    JSONObject(raw)
                } catch (_: Exception) {
                    JSONObject()
                }
            }
        }

        private fun writeStore(context: Context, json: JSONObject) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_REMINDERS, json.toString())
                .apply()
        }

        private fun saveToStore(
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
            val store = readStore(context)
            val entry = JSONObject().apply {
                put("id", id)
                put("title", title)
                put("url", url)
                put("triggerAtMs", triggerAtMs)
                put("isPrivate", isPrivate)
                put("autoOpen", autoOpen)
                put("openMode", openMode)
                put("repeatRule", repeatRule)
            }
            store.put(id, entry)
            writeStore(context, store)
        }

        private fun removeFromStore(context: Context, id: String) {
            val store = readStore(context)
            if (store.has(id)) {
                store.remove(id)
                writeStore(context, store)
            }
        }

        private fun buildTriggerIntent(
            context: Context,
            id: String,
            title: String,
            url: String,
            isPrivate: Boolean,
            autoOpen: Boolean,
            openMode: String,
            repeatRule: String
        ): Intent {
            return Intent(context, ReminderReceiver::class.java).apply {
                action = ACTION_TRIGGER
                putExtra(EXTRA_LINK_ID, id)
                putExtra(EXTRA_TITLE, title)
                putExtra(EXTRA_URL, url)
                putExtra(EXTRA_IS_PRIVATE, isPrivate)
                putExtra(EXTRA_AUTO_OPEN, autoOpen)
                putExtra(EXTRA_OPEN_MODE, openMode)
                putExtra(EXTRA_REPEAT_RULE, repeatRule)
            }
        }

        fun canScheduleExact(context: Context): Boolean {
            if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            return alarmManager.canScheduleExactAlarms()
        }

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

            // Persist so reminders survive device reboots and app updates
            saveToStore(context, id, title, url, triggerAtMs, isPrivate, autoOpen, openMode, repeatRule)

            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val intent = buildTriggerIntent(
                context, id, title, url, isPrivate, autoOpen, openMode, repeatRule
            )
            val pendingIntent = PendingIntent.getBroadcast(
                context,
                requestCodeFor(id, 0),
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )

            // Use setAlarmClock() when exact alarms are allowed: exact to the second,
            // wakes the device from Doze, and avoids OEM batching delays.
            val canExact = Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarmManager.canScheduleExactAlarms()
            try {
                if (canExact) {
                    val showIntent = Intent(context, MainActivity::class.java).apply {
                        action = MainActivity.ACTION_OPEN_REMINDER_LINK
                        putExtra(EXTRA_LINK_ID, id)
                        putExtra(EXTRA_URL, url)
                        putExtra(EXTRA_IS_PRIVATE, isPrivate)
                        putExtra(EXTRA_OPEN_MODE, openMode)
                        putExtra(EXTRA_AUTO_OPEN, autoOpen)
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    }
                    val showPendingIntent = PendingIntent.getActivity(
                        context,
                        requestCodeFor(id, 3),
                        showIntent,
                        PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
                    )
                    alarmManager.setAlarmClock(
                        AlarmManager.AlarmClockInfo(triggerAtMs, showPendingIntent),
                        pendingIntent
                    )
                } else {
                    alarmManager.setAndAllowWhileIdle(
                        AlarmManager.RTC_WAKEUP,
                        triggerAtMs,
                        pendingIntent
                    )
                }
            } catch (_: SecurityException) {
                alarmManager.setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,
                    triggerAtMs,
                    pendingIntent
                )
            }
        }

        fun cancel(context: Context, id: String) {
            if (id.isEmpty()) return
            removeFromStore(context, id)

            val alarmManager = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
            val newIntent = Intent(context, ReminderReceiver::class.java).apply {
                action = ACTION_TRIGGER
            }
            val newPi = PendingIntent.getBroadcast(
                context,
                requestCodeFor(id, 0),
                newIntent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (newPi != null) {
                alarmManager.cancel(newPi)
                newPi.cancel()
            }

            // Also cancel any legacy v1.3.0 alarm created without ACTION_TRIGGER
            val legacyIntent = Intent(context, ReminderReceiver::class.java)
            val legacyPi = PendingIntent.getBroadcast(
                context,
                id.hashCode(),
                legacyIntent,
                PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
            )
            if (legacyPi != null) {
                alarmManager.cancel(legacyPi)
                legacyPi.cancel()
            }
        }

        fun rescheduleAll(context: Context) {
            val store = readStore(context)
            val now = System.currentTimeMillis()
            val keys = store.keys().asSequence().toList()
            var changed = false

            for (key in keys) {
                val entry = store.optJSONObject(key) ?: continue
                val id = entry.optString("id", key)
                val title = entry.optString("title", "Saved Link")
                val url = entry.optString("url", "")
                var triggerAtMs = entry.optLong("triggerAtMs", 0L)
                val isPrivate = entry.optBoolean("isPrivate", false)
                val autoOpen = entry.optBoolean("autoOpen", false)
                val openMode = entry.optString("openMode", "smart")
                val repeatRule = entry.optString("repeatRule", "none")

                if (url.isBlank() || triggerAtMs <= 0L) {
                    store.remove(key)
                    changed = true
                    continue
                }

                if (triggerAtMs <= now) {
                    val next = nextOccurrenceMs(triggerAtMs, repeatRule)
                    if (next != null) {
                        triggerAtMs = next
                        entry.put("triggerAtMs", triggerAtMs)
                        changed = true
                    } else {
                        store.remove(key)
                        changed = true
                        continue
                    }
                }

                schedule(context, id, title, url, triggerAtMs, isPrivate, autoOpen, openMode, repeatRule)
            }

            if (changed) {
                writeStore(context, store)
            }
        }

        fun nextOccurrenceMs(fromMs: Long, repeatRule: String): Long? {
            if (repeatRule.isBlank() || repeatRule == "none") return null
            val now = System.currentTimeMillis()
            val cal = Calendar.getInstance().apply { timeInMillis = fromMs }
            var safety = 0
            do {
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
                safety += 1
            } while (cal.timeInMillis <= now && safety < 400)
            return cal.timeInMillis
        }

        private fun isAppInForeground(context: Context): Boolean {
            val am = context.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager ?: return false
            val procs = am.runningAppProcesses ?: return false
            val myPkg = context.packageName
            return procs.any {
                it.processName == myPkg &&
                    it.importance == ActivityManager.RunningAppProcessInfo.IMPORTANCE_FOREGROUND
            }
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

        // Advance recurring reminder or clean up one-time entry from persistent store
        val nextMs = nextOccurrenceMs(System.currentTimeMillis(), repeatRule)
        if (nextMs != null) {
            schedule(context, linkId, title, url, nextMs, isPrivate, autoOpen, openMode, repeatRule)
        } else {
            removeFromStore(context, linkId)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "LinkVault Reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Exact reminders for saved links with auto-open & playback"
                enableVibration(true)
                lockscreenVisibility = Notification.VISIBILITY_PUBLIC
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
            requestCodeFor(linkId, 0),
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val launchActivityIntent = Intent(context, ReminderLaunchActivity::class.java).apply {
            putExtra(EXTRA_LINK_ID, linkId)
            putExtra(EXTRA_TITLE, title)
            putExtra(EXTRA_URL, url)
            putExtra(EXTRA_IS_PRIVATE, isPrivate)
            putExtra(EXTRA_OPEN_MODE, openMode)
            putExtra(EXTRA_AUTO_OPEN, autoOpen)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_CLEAR_TOP or
                Intent.FLAG_ACTIVITY_SINGLE_TOP
        }
        val fullScreenPendingIntent = PendingIntent.getActivity(
            context,
            requestCodeFor(linkId, 2),
            launchActivityIntent,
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
            requestCodeFor(linkId, 1),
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

        // Launch directly through our Activity trampoline when permitted (overlay or foreground).
        // Never blindly assume startActivity() from BroadcastReceiver succeeded on Android 10-15!
        var launchedDirectly = false
        if (autoOpen && !isPrivate) {
            val keyguard = context.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            val canOverlay = Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(context)
            val canBypassBal = canOverlay || isAppInForeground(context)

            if (canBypassBal && !keyguard.isKeyguardLocked) {
                try {
                    context.startActivity(launchActivityIntent)
                    launchedDirectly = true
                } catch (_: Exception) {
                    launchedDirectly = false
                }
            }
        }

        val contentText = when {
            isPrivate -> "Tap to unlock LinkVault and view"
            launchedDirectly && installedAppName != null -> "Opening in $installedAppName…"
            launchedDirectly -> "Opening $displayHost…"
            installedAppName != null -> "Tap to open in $installedAppName"
            else -> "Tap to open $displayHost"
        }

        val builder = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_qs_save_link)
            .setContentTitle(if (isPrivate) "Private Link Reminder" else title)
            .setContentText(contentText)
            .setPriority(if (autoOpen && !isPrivate) NotificationCompat.PRIORITY_MAX else NotificationCompat.PRIORITY_HIGH)
            .setCategory(if (autoOpen && !isPrivate) NotificationCompat.CATEGORY_ALARM else NotificationCompat.CATEGORY_REMINDER)
            .setVisibility(if (isPrivate) NotificationCompat.VISIBILITY_PRIVATE else NotificationCompat.VISIBILITY_PUBLIC)
            .setAutoCancel(true)
            .setContentIntent(contentPendingIntent)
            .addAction(0, openLabel, contentPendingIntent)
            .addAction(0, "Snooze 10m", snoozePendingIntent)

        // Always attach full-screen intent when auto-open is enabled on non-private reminders
        // so locked screens or background-launch restrictions still launch ReminderLaunchActivity.
        if (autoOpen && !isPrivate) {
            builder.setFullScreenIntent(fullScreenPendingIntent, true)
        }

        manager.notify(notifId, builder.build())
    }
}
