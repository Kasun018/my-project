package com.kasun.linkvault

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.PendingIntent
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader
import java.nio.charset.StandardCharsets

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val CHANNEL = "com.kasun.linkvault/native"
        private const val REQ_EXPORT_JSON = 4101
        private const val REQ_IMPORT_JSON = 4102
        private const val REQ_NOTIFICATION_PERMISSION = 4103
        const val ACTION_QUICK_SAVE_CLIPBOARD = "com.kasun.linkvault.QUICK_SAVE_CLIPBOARD"
        const val ACTION_OPEN_REMINDER_LINK = "com.kasun.linkvault.OPEN_REMINDER_LINK"
    }

    private var methodChannel: MethodChannel? = null
    private var initialIncoming: Map<String, String>? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportContent: String? = null
    private var pendingImportResult: MethodChannel.Result? = null
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        initialIncoming = extractIncomingPayload(intent)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val payload = extractIncomingPayload(intent)
        if (payload != null) {
            methodChannel?.invokeMethod("onIncomingAction", payload)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "openInChrome" -> {
                    val rawUrl = call.argument<String>("url") ?: ""
                    result.success(openUrl(rawUrl, preferChrome = true))
                }
                "openInDefaultBrowser" -> {
                    val rawUrl = call.argument<String>("url") ?: ""
                    result.success(openUrl(rawUrl, preferChrome = false))
                }
                "shareText" -> {
                    val text = call.argument<String>("text") ?: ""
                    val subject = call.argument<String>("subject")
                    shareText(text, subject)
                    result.success(true)
                }
                "getInitialIncoming" -> {
                    val payload = initialIncoming
                    initialIncoming = null
                    result.success(payload)
                }
                "exportJsonFile" -> {
                    val fileName = call.argument<String>("fileName") ?: "linkvault_backup.json"
                    val content = call.argument<String>("content") ?: "{}"
                    startExportJson(fileName, content, result)
                }
                "importJsonFile" -> {
                    startImportJson(result)
                }
                "setPrivacyScreen" -> {
                    val enabled = call.argument<Boolean>("enabled") ?: false
                    runOnUiThread {
                        if (enabled) {
                            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        } else {
                            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                        }
                    }
                    result.success(true)
                }
                "canAuthenticate" -> {
                    result.success(canAuthenticateDevice())
                }
                "authenticate" -> {
                    val title = call.argument<String>("title") ?: "Unlock LinkVault"
                    val subtitle = call.argument<String>("subtitle") ?: "Verify your identity to continue"
                    runOnUiThread {
                        authenticateDevice(title, subtitle, result)
                    }
                }
                "encryptLocal" -> {
                    val plain = call.argument<String>("plainText") ?: ""
                    try {
                        result.success(CryptoHelper.encryptLocal(plain))
                    } catch (e: Exception) {
                        result.error("ENCRYPT_ERROR", e.localizedMessage, null)
                    }
                }
                "decryptLocal" -> {
                    val cipher = call.argument<String>("cipherText") ?: ""
                    try {
                        result.success(CryptoHelper.decryptLocal(cipher))
                    } catch (e: Exception) {
                        result.error("DECRYPT_ERROR", e.localizedMessage, null)
                    }
                }
                "encryptBackup" -> {
                    val plain = call.argument<String>("plainText") ?: ""
                    val passphrase = call.argument<String>("passphrase") ?: ""
                    if (passphrase.length < 4) {
                        result.error("WEAK_PASSPHRASE", "Passphrase must be at least 4 characters", null)
                    } else {
                        try {
                            result.success(CryptoHelper.encryptWithPassphrase(plain, passphrase))
                        } catch (e: Exception) {
                            result.error("ENCRYPT_ERROR", e.localizedMessage, null)
                        }
                    }
                }
                "decryptBackup" -> {
                    val cipher = call.argument<String>("cipherText") ?: ""
                    val passphrase = call.argument<String>("passphrase") ?: ""
                    try {
                        result.success(CryptoHelper.decryptWithPassphrase(cipher, passphrase))
                    } catch (e: Exception) {
                        result.error("DECRYPT_ERROR", "Wrong passphrase or corrupted backup", null)
                    }
                }
                "requestNotificationPermission" -> {
                    requestNotificationPermission(result)
                }
                "scheduleReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    val title = call.argument<String>("title") ?: "Saved Link"
                    val url = call.argument<String>("url") ?: ""
                    val triggerAtMs = (call.argument<Number>("triggerAtMs") ?: 0L).toLong()
                    val isPrivate = call.argument<Boolean>("isPrivate") ?: false
                    scheduleReminder(id, title, url, triggerAtMs, isPrivate)
                    result.success(true)
                }
                "cancelReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    cancelReminder(id)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun canAuthenticateDevice(): Boolean {
        val manager = BiometricManager.from(this)
        val authenticators = BiometricManager.Authenticators.BIOMETRIC_STRONG or
            BiometricManager.Authenticators.DEVICE_CREDENTIAL
        return manager.canAuthenticate(authenticators) == BiometricManager.BIOMETRIC_SUCCESS
    }

    private fun authenticateDevice(
        title: String,
        subtitle: String,
        result: MethodChannel.Result
    ) {
        if (!canAuthenticateDevice()) {
            result.success(
                mapOf(
                    "success" to false,
                    "error" to "No fingerprint, face, or screen lock is set on this device"
                )
            )
            return
        }

        val executor = ContextCompat.getMainExecutor(this)
        var replied = false
        val prompt = BiometricPrompt(
            this,
            executor,
            object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(authResult: BiometricPrompt.AuthenticationResult) {
                    if (!replied) {
                        replied = true
                        result.success(mapOf("success" to true, "error" to null))
                    }
                }

                override fun onAuthenticationError(errorCode: Int, errString: CharSequence) {
                    if (!replied) {
                        replied = true
                        result.success(mapOf("success" to false, "error" to errString.toString()))
                    }
                }
            }
        )

        val promptInfo = BiometricPrompt.PromptInfo.Builder()
            .setTitle(title)
            .setSubtitle(subtitle)
            .setAllowedAuthenticators(
                BiometricManager.Authenticators.BIOMETRIC_STRONG or
                    BiometricManager.Authenticators.DEVICE_CREDENTIAL
            )
            .build()

        prompt.authenticate(promptInfo)
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            result.success(true)
            return
        }
        val granted = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.POST_NOTIFICATIONS
        ) == PackageManager.PERMISSION_GRANTED
        if (granted) {
            result.success(true)
            return
        }
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.POST_NOTIFICATIONS),
            REQ_NOTIFICATION_PERMISSION
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_NOTIFICATION_PERMISSION) {
            val callback = pendingPermissionResult
            pendingPermissionResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            callback?.success(granted)
        }
    }

    private fun scheduleReminder(
        id: String,
        title: String,
        url: String,
        triggerAtMs: Long,
        isPrivate: Boolean
    ) {
        if (id.isEmpty() || url.isEmpty() || triggerAtMs <= System.currentTimeMillis()) return
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, ReminderReceiver::class.java).apply {
            putExtra(ReminderReceiver.EXTRA_LINK_ID, id)
            putExtra(ReminderReceiver.EXTRA_TITLE, title)
            putExtra(ReminderReceiver.EXTRA_URL, url)
            putExtra(ReminderReceiver.EXTRA_IS_PRIVATE, isPrivate)
        }
        val pendingIntent = PendingIntent.getBroadcast(
            this,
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

    private fun cancelReminder(id: String) {
        if (id.isEmpty()) return
        val alarmManager = getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val intent = Intent(this, ReminderReceiver::class.java)
        val pendingIntent = PendingIntent.getBroadcast(
            this,
            id.hashCode(),
            intent,
            PendingIntent.FLAG_NO_CREATE or PendingIntent.FLAG_IMMUTABLE
        )
        if (pendingIntent != null) {
            alarmManager.cancel(pendingIntent)
            pendingIntent.cancel()
        }
    }

    private fun normalizeUrl(raw: String): String {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return ""
        return if (trimmed.startsWith("http://", ignoreCase = true) ||
            trimmed.startsWith("https://", ignoreCase = true)
        ) {
            trimmed
        } else {
            "https://$trimmed"
        }
    }

    private fun openUrl(rawUrl: String, preferChrome: Boolean): Map<String, Any?> {
        val normalized = normalizeUrl(rawUrl)
        if (normalized.isEmpty()) {
            return mapOf("opened" to false, "usedChrome" to false, "error" to "URL is empty")
        }
        val uri = try {
            Uri.parse(normalized)
        } catch (e: Exception) {
            return mapOf("opened" to false, "usedChrome" to false, "error" to "Invalid URL")
        }

        if (preferChrome) {
            val chromePackages = listOf("com.android.chrome", "com.chrome.beta", "com.chrome.dev")
            for (pkg in chromePackages) {
                try {
                    val chromeIntent = Intent(Intent.ACTION_VIEW, uri).apply {
                        setPackage(pkg)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    startActivity(chromeIntent)
                    return mapOf("opened" to true, "usedChrome" to true, "error" to null)
                } catch (_: ActivityNotFoundException) {
                    // Try next Chrome channel or fall back to default browser.
                } catch (_: Exception) {
                    // Fall through to default browser fallback.
                }
            }
        }

        return try {
            val defaultIntent = Intent(Intent.ACTION_VIEW, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(defaultIntent)
            mapOf("opened" to true, "usedChrome" to false, "error" to null)
        } catch (e: Exception) {
            mapOf(
                "opened" to false,
                "usedChrome" to false,
                "error" to (e.localizedMessage ?: "No browser app found to open this link")
            )
        }
    }

    private fun shareText(text: String, subject: String?) {
        val sendIntent = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            if (!subject.isNullOrBlank()) {
                putExtra(Intent.EXTRA_SUBJECT, subject)
            }
        }
        val chooser = Intent.createChooser(sendIntent, "Share link")
        startActivity(chooser)
    }

    private fun extractIncomingPayload(intent: Intent?): Map<String, String>? {
        if (intent == null) return null
        return when (intent.action) {
            ACTION_QUICK_SAVE_CLIPBOARD -> mapOf("type" to "quick_save_clipboard")
            ACTION_OPEN_REMINDER_LINK -> {
                val url = intent.getStringExtra(ReminderReceiver.EXTRA_URL)?.trim().orEmpty()
                val linkId = intent.getStringExtra(ReminderReceiver.EXTRA_LINK_ID)?.trim().orEmpty()
                val isPrivate = intent.getBooleanExtra(ReminderReceiver.EXTRA_IS_PRIVATE, false)
                if (url.isNotEmpty()) {
                    mapOf(
                        "type" to "open_reminder",
                        "text" to url,
                        "linkId" to linkId,
                        "isPrivate" to isPrivate.toString()
                    )
                } else null
            }
            Intent.ACTION_SEND -> {
                if (intent.type?.startsWith("text/") == true) {
                    val text = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
                    val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim().orEmpty()
                    if (text.isNotEmpty()) {
                        mapOf("type" to "shared_text", "text" to text, "title" to subject)
                    } else null
                } else null
            }
            Intent.ACTION_PROCESS_TEXT -> {
                val selected = intent.getCharSequenceExtra(Intent.EXTRA_PROCESS_TEXT)?.toString()?.trim().orEmpty()
                if (selected.isNotEmpty()) {
                    mapOf("type" to "shared_text", "text" to selected, "title" to "")
                } else null
            }
            else -> null
        }
    }

    private fun startExportJson(fileName: String, content: String, result: MethodChannel.Result) {
        if (pendingExportResult != null) {
            result.error("BUSY", "Another export is already in progress", null)
            return
        }
        pendingExportResult = result
        pendingExportContent = content
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "application/json"
            putExtra(Intent.EXTRA_TITLE, fileName)
        }
        try {
            startActivityForResult(intent, REQ_EXPORT_JSON)
        } catch (e: Exception) {
            pendingExportResult = null
            pendingExportContent = null
            result.error("EXPORT_FAILED", e.localizedMessage ?: "Cannot open file saver", null)
        }
    }

    private fun startImportJson(result: MethodChannel.Result) {
        if (pendingImportResult != null) {
            result.error("BUSY", "Another import is already in progress", null)
            return
        }
        pendingImportResult = result
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf("application/json", "text/plain", "application/octet-stream"))
        }
        try {
            startActivityForResult(intent, REQ_IMPORT_JSON)
        } catch (e: Exception) {
            pendingImportResult = null
            result.error("IMPORT_FAILED", e.localizedMessage ?: "Cannot open file picker", null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_EXPORT_JSON -> {
                val callback = pendingExportResult
                val payload = pendingExportContent
                pendingExportResult = null
                pendingExportContent = null
                if (callback == null) return
                if (resultCode != Activity.RESULT_OK || data?.data == null || payload == null) {
                    callback.success(false)
                    return
                }
                try {
                    val uri = data.data!!
                    contentResolver.openOutputStream(uri)?.use { stream ->
                        stream.write(payload.toByteArray(StandardCharsets.UTF_8))
                        stream.flush()
                    } ?: throw IllegalStateException("Unable to open output stream")
                    callback.success(true)
                } catch (e: Exception) {
                    callback.error("WRITE_ERROR", e.localizedMessage ?: "Failed to save backup file", null)
                }
            }
            REQ_IMPORT_JSON -> {
                val callback = pendingImportResult
                pendingImportResult = null
                if (callback == null) return
                if (resultCode != Activity.RESULT_OK || data?.data == null) {
                    callback.success(null)
                    return
                }
                try {
                    val uri = data.data!!
                    val content = contentResolver.openInputStream(uri)?.use { stream ->
                        BufferedReader(InputStreamReader(stream, StandardCharsets.UTF_8)).readText()
                    } ?: throw IllegalStateException("Unable to open selected file")
                    callback.success(content)
                } catch (e: Exception) {
                    callback.error("READ_ERROR", e.localizedMessage ?: "Failed to read backup file", null)
                }
            }
        }
    }
}
