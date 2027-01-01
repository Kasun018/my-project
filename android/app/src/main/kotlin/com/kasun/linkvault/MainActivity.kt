package com.kasun.linkvault

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader
import java.nio.charset.StandardCharsets

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.kasun.linkvault/native"
        private const val REQ_EXPORT_JSON = 4101
        private const val REQ_IMPORT_JSON = 4102
        const val ACTION_QUICK_SAVE_CLIPBOARD = "com.kasun.linkvault.QUICK_SAVE_CLIPBOARD"
    }

    private var methodChannel: MethodChannel? = null
    private var initialIncoming: Map<String, String>? = null
    private var pendingExportResult: MethodChannel.Result? = null
    private var pendingExportContent: String? = null
    private var pendingImportResult: MethodChannel.Result? = null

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
                else -> result.notImplemented()
            }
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
