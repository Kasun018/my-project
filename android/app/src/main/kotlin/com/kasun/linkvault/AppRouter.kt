package com.kasun.linkvault

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build

data class AppRouteSpec(
    val appId: String,
    val appName: String,
    val packages: List<String>,
    val isMedia: Boolean = false
)

data class AppTarget(
    val appId: String?,
    val appName: String?,
    val candidatePackages: List<String>,
    val nativeUri: String?,
    val browserUrl: String,
    val browserAutoPlayUrl: String,
    val isMedia: Boolean
)

data class LaunchResult(
    val opened: Boolean,
    val usedNativeApp: Boolean,
    val appName: String?,
    val usedChrome: Boolean,
    val error: String?
)

/**
 * Shared smart URL router for LinkVault.
 * Opens links in their native Android app (Spotify, YouTube, YouTube Music, VLC,
 * SoundCloud, Apple Music, Twitch, Discord, Zoom, Teams, Slack, Telegram, WhatsApp)
 * ONLY if that app is actually installed on the device.
 * Otherwise opens seamlessly in Chrome (or the default browser) with autoplay=1 for media.
 */
object AppRouter {
    val supportedApps: List<AppRouteSpec> = listOf(
        AppRouteSpec("spotify", "Spotify", listOf("com.spotify.music", "com.spotify.lite"), true),
        AppRouteSpec("youtube", "YouTube", listOf("com.google.android.youtube"), true),
        AppRouteSpec("youtube_music", "YouTube Music", listOf("com.google.android.apps.youtube.music"), true),
        AppRouteSpec("apple_music", "Apple Music", listOf("com.apple.android.music"), true),
        AppRouteSpec("soundcloud", "SoundCloud", listOf("com.soundcloud.android"), true),
        AppRouteSpec("twitch", "Twitch", listOf("tv.twitch.android.app"), true),
        AppRouteSpec("vlc", "VLC", listOf("org.videolan.vlc"), true),
        AppRouteSpec("zoom", "Zoom", listOf("us.zoom.videomeetings"), false),
        AppRouteSpec("teams", "Microsoft Teams", listOf("com.microsoft.teams"), false),
        AppRouteSpec("discord", "Discord", listOf("com.discord"), false),
        AppRouteSpec("slack", "Slack", listOf("com.Slack"), false),
        AppRouteSpec("telegram", "Telegram", listOf("org.telegram.messenger"), false),
        AppRouteSpec("whatsapp", "WhatsApp", listOf("com.whatsapp"), false)
    )

    private val mediaExtRegex = Regex("""\.(mp3|m4a|wav|ogg|flac|aac|opus|mp4|webm|mov|m3u8)(\?|#|$)""", RegexOption.IGNORE_CASE)

    fun normalizeUrl(raw: String): String {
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

    fun isPackageInstalled(context: Context, packageName: String): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                context.packageManager.getPackageInfo(
                    packageName,
                    PackageManager.PackageInfoFlags.of(0)
                )
            } else {
                @Suppress("DEPRECATION")
                context.packageManager.getPackageInfo(packageName, 0)
            }
            true
        } catch (_: PackageManager.NameNotFoundException) {
            false
        } catch (_: Exception) {
            false
        }
    }

    fun getInstalledAppsStatus(context: Context): List<Map<String, Any>> {
        return supportedApps.map { spec ->
            val installedPkg = spec.packages.firstOrNull { isPackageInstalled(context, it) }
            mapOf(
                "id" to spec.appId,
                "name" to spec.appName,
                "installed" to (installedPkg != null),
                "isMedia" to spec.isMedia
            )
        }
    }

    private fun extractYouTubeId(uri: Uri): String? {
        val host = (uri.host ?: "").lowercase().removePrefix("www.").removePrefix("m.")
        if (host == "youtu.be") {
            return uri.pathSegments.firstOrNull()?.takeIf { it.length == 11 }
        }
        if (host == "youtube.com" || host == "music.youtube.com" || host == "youtube-nocookie.com") {
            uri.getQueryParameter("v")?.takeIf { it.length == 11 }?.let { return it }
            val segs = uri.pathSegments
            if (segs.size >= 2 && segs[0] in listOf("shorts", "embed", "live")) {
                return segs[1].takeIf { it.length == 11 }
            }
        }
        return null
    }

    private fun extractSpotifyNativeUri(uri: Uri): String? {
        val segs = uri.pathSegments.toMutableList()
        if (segs.isNotEmpty() && segs[0].lowercase().startsWith("intl-")) {
            segs.removeAt(0)
        }
        if (segs.size >= 2) {
            val type = segs[0].lowercase()
            val id = segs[1]
            if (type in listOf("track", "album", "playlist", "artist", "episode", "show") && id.isNotBlank()) {
                return if (type in listOf("track", "episode", "album", "playlist")) {
                    "spotify:$type:$id:play"
                } else {
                    "spotify:$type:$id"
                }
            }
        }
        return null
    }

    private fun appendAutoPlayParam(url: String): String {
        return try {
            val uri = Uri.parse(url)
            if (uri.getQueryParameter("autoplay") == "1") {
                url
            } else {
                uri.buildUpon().appendQueryParameter("autoplay", "1").build().toString()
            }
        } catch (_: Exception) {
            url
        }
    }

    fun resolveTarget(rawUrl: String): AppTarget {
        val normalized = normalizeUrl(rawUrl)
        if (normalized.isEmpty()) {
            return AppTarget(null, null, emptyList(), null, "", "", false)
        }
        val uri = try {
            Uri.parse(normalized)
        } catch (_: Exception) {
            return AppTarget(null, null, emptyList(), null, normalized, normalized, false)
        }
        val host = (uri.host ?: "").lowercase().removePrefix("www.").removePrefix("m.")

        // Spotify (native autoplay via :play URI when installed)
        if (host == "open.spotify.com" || host.endsWith(".spotify.com")) {
            return AppTarget(
                appId = "spotify",
                appName = "Spotify",
                candidatePackages = listOf("com.spotify.music", "com.spotify.lite"),
                nativeUri = extractSpotifyNativeUri(uri),
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = true
            )
        }

        // YouTube Music
        if (host == "music.youtube.com") {
            val ytId = extractYouTubeId(uri)
            return AppTarget(
                appId = "youtube_music",
                appName = "YouTube Music",
                candidatePackages = listOf("com.google.android.apps.youtube.music"),
                nativeUri = if (ytId != null) "https://music.youtube.com/watch?v=$ytId" else normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = appendAutoPlayParam(normalized),
                isMedia = true
            )
        }

        // YouTube
        if (host == "youtube.com" || host == "youtu.be" || host == "youtube-nocookie.com") {
            val ytId = extractYouTubeId(uri)
            return AppTarget(
                appId = "youtube",
                appName = "YouTube",
                candidatePackages = listOf("com.google.android.youtube"),
                nativeUri = if (ytId != null) "vnd.youtube:$ytId" else normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = appendAutoPlayParam(normalized),
                isMedia = true
            )
        }

        // Apple Music
        if (host == "music.apple.com") {
            return AppTarget(
                appId = "apple_music",
                appName = "Apple Music",
                candidatePackages = listOf("com.apple.android.music"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = true
            )
        }

        // SoundCloud
        if (host == "soundcloud.com" || host.endsWith(".soundcloud.com")) {
            return AppTarget(
                appId = "soundcloud",
                appName = "SoundCloud",
                candidatePackages = listOf("com.soundcloud.android"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = true
            )
        }

        // Twitch
        if (host == "twitch.tv" || host.endsWith(".twitch.tv")) {
            return AppTarget(
                appId = "twitch",
                appName = "Twitch",
                candidatePackages = listOf("tv.twitch.android.app"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = true
            )
        }

        // Vimeo (browser autoplay)
        if (host == "vimeo.com" || host.endsWith(".vimeo.com")) {
            return AppTarget(
                appId = null,
                appName = null,
                candidatePackages = emptyList(),
                nativeUri = null,
                browserUrl = normalized,
                browserAutoPlayUrl = appendAutoPlayParam(normalized),
                isMedia = true
            )
        }

        // Zoom
        if (host.endsWith("zoom.us")) {
            return AppTarget(
                appId = "zoom",
                appName = "Zoom",
                candidatePackages = listOf("us.zoom.videomeetings"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = false
            )
        }

        // Microsoft Teams
        if (host == "teams.microsoft.com" || host == "teams.live.com") {
            return AppTarget(
                appId = "teams",
                appName = "Microsoft Teams",
                candidatePackages = listOf("com.microsoft.teams"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = false
            )
        }

        // Discord
        if (host == "discord.com" || host == "discordapp.com") {
            return AppTarget(
                appId = "discord",
                appName = "Discord",
                candidatePackages = listOf("com.discord"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = false
            )
        }

        // Slack
        if (host == "app.slack.com" || host.endsWith(".slack.com")) {
            return AppTarget(
                appId = "slack",
                appName = "Slack",
                candidatePackages = listOf("com.Slack"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = false
            )
        }

        // Telegram
        if (host == "t.me" || host == "telegram.me") {
            return AppTarget(
                appId = "telegram",
                appName = "Telegram",
                candidatePackages = listOf("org.telegram.messenger"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = false
            )
        }

        // WhatsApp
        if (host == "wa.me" || host == "api.whatsapp.com") {
            return AppTarget(
                appId = "whatsapp",
                appName = "WhatsApp",
                candidatePackages = listOf("com.whatsapp"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = false
            )
        }

        // Direct audio/video file URL -> VLC if installed
        if (mediaExtRegex.containsMatchIn(uri.path ?: "")) {
            return AppTarget(
                appId = "vlc",
                appName = "VLC",
                candidatePackages = listOf("org.videolan.vlc"),
                nativeUri = normalized,
                browserUrl = normalized,
                browserAutoPlayUrl = normalized,
                isMedia = true
            )
        }

        return AppTarget(null, null, emptyList(), null, normalized, normalized, false)
    }

    /**
     * Launch URL using smart routing:
     * - openMode = "browser": skip native apps, open directly in Chrome/browser.
     * - openMode = "smart" or "app": open in native app ONLY if installed; else Chrome/browser.
     */
    fun launchSmart(
        context: Context,
        rawUrl: String,
        openMode: String = "smart",
        preferChrome: Boolean = true,
        autoPlay: Boolean = true
    ): LaunchResult {
        val target = resolveTarget(rawUrl)
        if (target.browserUrl.isEmpty()) {
            return LaunchResult(false, false, null, false, "URL is empty")
        }

        if (openMode != "browser" && target.candidatePackages.isNotEmpty()) {
            val installedPkg = target.candidatePackages.firstOrNull { isPackageInstalled(context, it) }
            if (installedPkg != null) {
                val uriCandidates = buildList {
                    if (autoPlay && !target.nativeUri.isNullOrBlank()) {
                        add(target.nativeUri)
                    }
                    if (!target.nativeUri.isNullOrBlank() && target.nativeUri != target.browserUrl) {
                        add(target.browserUrl)
                    } else if (target.nativeUri.isNullOrBlank()) {
                        add(target.browserUrl)
                    }
                }

                for (candidate in uriCandidates) {
                    try {
                        val intent = Intent(Intent.ACTION_VIEW, Uri.parse(candidate)).apply {
                            setPackage(installedPkg)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            if (target.appId == "vlc") {
                                val isVideo = Regex("""\.(mp4|webm|mov|m3u8)(\?|#|$)""", RegexOption.IGNORE_CASE)
                                    .containsMatchIn(candidate)
                                setDataAndType(Uri.parse(candidate), if (isVideo) "video/*" else "audio/*")
                            }
                        }
                        context.startActivity(intent)
                        return LaunchResult(
                            opened = true,
                            usedNativeApp = true,
                            appName = target.appName,
                            usedChrome = false,
                            error = null
                        )
                    } catch (_: Exception) {
                        // Try next URI candidate or fall back cleanly to browser.
                    }
                }
            }
        }

        // Fallback / browser mode
        val browserUrl = if (autoPlay) target.browserAutoPlayUrl else target.browserUrl
        val uri = try {
            Uri.parse(browserUrl)
        } catch (_: Exception) {
            return LaunchResult(false, false, null, false, "Invalid URL")
        }

        if (preferChrome) {
            val chromePackages = listOf("com.android.chrome", "com.chrome.beta", "com.chrome.dev")
            for (pkg in chromePackages) {
                try {
                    val chromeIntent = Intent(Intent.ACTION_VIEW, uri).apply {
                        setPackage(pkg)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    context.startActivity(chromeIntent)
                    return LaunchResult(true, false, null, true, null)
                } catch (_: ActivityNotFoundException) {
                    // Try next Chrome channel
                } catch (_: Exception) {
                    // Fall through to default browser
                }
            }
        }

        return try {
            val defaultIntent = Intent(Intent.ACTION_VIEW, uri).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            context.startActivity(defaultIntent)
            LaunchResult(true, false, null, false, null)
        } catch (e: Exception) {
            LaunchResult(
                opened = false,
                usedNativeApp = false,
                appName = null,
                usedChrome = false,
                error = e.localizedMessage ?: "No browser app found to open this link"
            )
        }
    }
}
