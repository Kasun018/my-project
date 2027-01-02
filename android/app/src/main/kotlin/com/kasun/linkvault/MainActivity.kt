package com.kasun.linkvault

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import androidx.biometric.BiometricManager
import androidx.biometric.BiometricPrompt
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationManagerCompat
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
                    val openMode = call.argument<String>("openMode") ?: "browser"
                    val autoPlay = call.argument<Boolean>("autoPlay") ?: true
                    val res = AppRouter.launchSmart(
                        context = this,
                        rawUrl = rawUrl,
                        openMode = openMode,
                        preferChrome = true,
                        autoPlay = autoPlay
                    )
                    result.success(
                        mapOf(
                            "opened" to res.opened,
                            "usedChrome" to res.usedChrome,
                            "usedNativeApp" to res.usedNativeApp,
                            "appName" to res.appName,
                            "error" to res.error
                        )
                    )
                }
                "openInDefaultBrowser" -> {
                    val rawUrl = call.argument<String>("url") ?: ""
                    val res = AppRouter.launchSmart(
                        context = this,
                        rawUrl = rawUrl,
                        openMode = "browser",
                        preferChrome = false,
                        autoPlay = true
                    )
                    result.success(
                        mapOf(
                            "opened" to res.opened,
                            "usedChrome" to res.usedChrome,
                            "usedNativeApp" to res.usedNativeApp,
                            "appName" to res.appName,
                            "error" to res.error
                        )
                    )
                }
                "openSmart" -> {
                    val rawUrl = call.argument<String>("url") ?: ""
                    val openMode = call.argument<String>("openMode") ?: "smart"
                    val preferChrome = call.argument<Boolean>("preferChrome") ?: true
                    val autoPlay = call.argument<Boolean>("autoPlay") ?: true
                    val res = AppRouter.launchSmart(
                        context = this,
                        rawUrl = rawUrl,
                        openMode = openMode,
                        preferChrome = preferChrome,
                        autoPlay = autoPlay
                    )
                    result.success(
                        mapOf(
                            "opened" to res.opened,
                            "usedChrome" to res.usedChrome,
                            "usedNativeApp" to res.usedNativeApp,
                            "appName" to res.appName,
                            "error" to res.error
                        )
                    )
                }
                "getInstalledApps" -> {
                    result.success(AppRouter.getInstalledAppsStatus(this))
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
                    val autoOpen = call.argument<Boolean>("autoOpen") ?: false
                    val openMode = call.argument<String>("openMode") ?: "smart"
                    val repeatRule = call.argument<String>("repeatRule") ?: "none"
                    ReminderReceiver.schedule(
                        context = this,
                        id = id,
                        title = title,
                        url = url,
                        triggerAtMs = triggerAtMs,
                        isPrivate = isPrivate,
                        autoOpen = autoOpen,
                        openMode = openMode,
                        repeatRule = repeatRule
                    )
                    result.success(true)
                }
                "cancelReminder" -> {
                    val id = call.argument<String>("id") ?: ""
                    ReminderReceiver.cancel(this, id)
                    result.success(true)
                }
                "getReminderPermissionStatus" -> {
                    result.success(getReminderPermissionStatus())
                }
                "openExactAlarmSettings" -> {
                    openExactAlarmSettings()
                    result.success(true)
                }
                "openOverlaySettings" -> {
                    openOverlaySettings()
                    result.success(true)
                }
                "openFullScreenIntentSettings" -> {
                    openFullScreenIntentSettings()
                    result.success(true)
                }
                "openBatteryOptimizationSettings" -> {
                    openBatteryOptimizationSettings()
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

    private fun getReminderPermissionStatus(): Map<String, Boolean> {
        val notifications = NotificationManagerCompat.from(this).areNotificationsEnabled()
        val exactAlarms = ReminderReceiver.canScheduleExact(this)
        val drawOverlays = Build.VERSION.SDK_INT < Build.VERSION_CODES.M || Settings.canDrawOverlays(this)
        val fullScreenIntent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.canUseFullScreenIntent()
        } else {
            true
        }
        val ignoringBatteryOptimizations = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.isIgnoringBatteryOptimizations(packageName)
        } else {
            true
        }
        return mapOf(
            "notifications" to notifications,
            "exactAlarms" to exactAlarms,
            "drawOverlays" to drawOverlays,
            "fullScreenIntent" to fullScreenIntent,
            "ignoringBatteryOptimizations" to ignoringBatteryOptimizations
        )
    }

    private fun openSettingsSafe(intent: Intent) {
        try {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
        } catch (_: Exception) {
            try {
                startActivity(
                    Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                        data = Uri.parse("package:$packageName")
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                )
            } catch (_: Exception) {
                // Ignore if device has no settings handler
            }
        }
    }

    private fun openExactAlarmSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            openSettingsSafe(
                Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM).apply {
                    data = Uri.parse("package:$packageName")
                }
            )
        } else {
            openSettingsSafe(
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:$packageName")
                }
            )
        }
    }

    private fun openOverlaySettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            openSettingsSafe(
                Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION).apply {
                    data = Uri.parse("package:$packageName")
                }
            )
        }
    }

    private fun openFullScreenIntentSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            openSettingsSafe(
                Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT).apply {
                    data = Uri.parse("package:$packageName")
                }
            )
        } else {
            openSettingsSafe(
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            )
        }
    }

    private fun openBatteryOptimizationSettings() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (!pm.isIgnoringBatteryOptimizations(packageName)) {
                openSettingsSafe(
                    Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                        data = Uri.parse("package:$packageName")
                    }
                )
                return
            }
        }
        openSettingsSafe(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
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
                val openMode = intent.getStringExtra(ReminderReceiver.EXTRA_OPEN_MODE) ?: "smart"
                val autoOpen = intent.getBooleanExtra(ReminderReceiver.EXTRA_AUTO_OPEN, false)
                if (url.isNotEmpty()) {
                    mapOf(
                        "type" to "open_reminder",
                        "text" to url,
                        "linkId" to linkId,
                        "isPrivate" to isPrivate.toString(),
                        "openMode" to openMode,
                        "autoOpen" to autoOpen.toString()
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
