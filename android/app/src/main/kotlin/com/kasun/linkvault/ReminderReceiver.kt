package com.kasun.linkvault

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat

class ReminderReceiver : BroadcastReceiver() {
    companion object {
        const val CHANNEL_ID = "linkvault_reminders"
        const val EXTRA_LINK_ID = "link_id"
        const val EXTRA_TITLE = "link_title"
        const val EXTRA_URL = "link_url"
        const val EXTRA_IS_PRIVATE = "link_is_private"
    }

    override fun onReceive(context: Context, intent: Intent) {
        val linkId = intent.getStringExtra(EXTRA_LINK_ID) ?: return
        val title = intent.getStringExtra(EXTRA_TITLE)?.takeIf { it.isNotBlank() } ?: "Saved Link"
        val url = intent.getStringExtra(EXTRA_URL) ?: return
        val isPrivate = intent.getBooleanExtra(EXTRA_IS_PRIVATE, false)

        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val channel = NotificationChannel(
                CHANNEL_ID,
                "Read Later Reminders",
                NotificationManager.IMPORTANCE_HIGH
            ).apply {
                description = "Reminders for links you saved to read later"
            }
            manager.createNotificationChannel(channel)
        }

        val openAppIntent = Intent(context, MainActivity::class.java).apply {
            action = MainActivity.ACTION_OPEN_REMINDER_LINK
            putExtra(EXTRA_LINK_ID, linkId)
            putExtra(EXTRA_URL, url)
            putExtra(EXTRA_IS_PRIVATE, isPrivate)
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
        }

        val notifId = linkId.hashCode()
        val contentPendingIntent = PendingIntent.getActivity(
            context,
            notifId,
            openAppIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val displayHost = try {
            Uri.parse(url).host?.removePrefix("www.") ?: url
        } catch (_: Exception) {
            url
        }

        val notification = NotificationCompat.Builder(context, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_qs_save_link)
            .setContentTitle(if (isPrivate) "Private Link Reminder" else title)
            .setContentText(
                if (isPrivate) "Tap to unlock LinkVault and view" else "Tap to open $displayHost"
            )
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(contentPendingIntent)
            .build()

        manager.notify(notifId, notification)
    }
}
