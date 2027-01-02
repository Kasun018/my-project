#!/usr/bin/env python3
"""
PulseRemind Optional Native Messaging Host (OS App Detector & Launcher)
-----------------------------------------------------------------------
Cross-platform, zero-dependency Python 3 helper that:
1. Detects which supported desktop apps are actually installed on Windows, macOS, or Linux
   (Spotify, YouTube PWA, Apple Music, VLC, Zoom, Teams, Discord, Slack, Telegram, WhatsApp).
2. Opens supported links ONLY if that app is installed, and sends a Play command
   for Spotify / VLC when autoPlay is requested.
3. Returns {"launched": false} if the app is missing so PulseRemind automatically
   falls back to opening and auto-playing in the browser.
"""
import json
import os
import platform
import shutil
import struct
import subprocess
import sys
import time
from pathlib import Path
from typing import Dict, Optional

VERSION = "1.0.0"
SYSTEM = platform.system().lower()  # 'windows', 'darwin', 'linux'


def read_message() -> Optional[dict]:
    raw_len = sys.stdin.buffer.read(4)
    if not raw_len or len(raw_len) < 4:
        return None
    msg_len = struct.unpack("<I", raw_len)[0]
    if msg_len == 0 or msg_len > 10 * 1024 * 1024:
        return None
    raw = sys.stdin.buffer.read(msg_len)
    return json.loads(raw.decode("utf-8"))


def send_message(payload: dict) -> None:
    encoded = json.dumps(payload).encode("utf-8")
    sys.stdout.buffer.write(struct.pack("<I", len(encoded)))
    sys.stdout.buffer.write(encoded)
    sys.stdout.buffer.flush()


def _exists_any(paths) -> bool:
    for p in paths:
        if p and Path(os.path.expandvars(os.path.expanduser(p))).exists():
            return True
    return False


def _which_any(names) -> bool:
    return any(shutil.which(n) for n in names)


def _win_protocol_exists(scheme: str) -> bool:
    if SYSTEM != "windows":
        return False
    try:
        import winreg
        with winreg.OpenKey(winreg.HKEY_CLASSES_ROOT, scheme):
            return True
    except OSError:
        return False


def _mac_app_exists(app_names) -> bool:
    if SYSTEM != "darwin":
        return False
    bases = [Path("/Applications"), Path.home() / "Applications"]
    for base in bases:
        for name in app_names:
            if (base / name).exists():
                return True
    return False


def _linux_desktop_exists(keywords) -> bool:
    if SYSTEM != "linux":
        return False
    dirs = [
        Path("/usr/share/applications"),
        Path("/usr/local/share/applications"),
        Path.home() / ".local/share/applications",
        Path("/var/lib/flatpak/exports/share/applications"),
        Path.home() / ".local/share/flatpak/exports/share/applications",
    ]
    for d in dirs:
        if not d.is_dir():
            continue
        for f in d.glob("*.desktop"):
            low = f.name.lower()
            if any(k in low for k in keywords):
                return True
    return False


def _youtube_pwa_exists() -> bool:
    """Detect Chrome/Edge installed YouTube Web App (PWA) if present."""
    if SYSTEM == "darwin":
        return _mac_app_exists(["YouTube.app", "YouTube Music.app"]) or _exists_any([
            "~/Applications/Chrome Apps.localized/YouTube.app",
            "~/Applications/Edge Apps.localized/YouTube.app",
        ])
    if SYSTEM == "windows":
        return _exists_any([
            "%APPDATA%/Microsoft/Windows/Start Menu/Programs/Chrome Apps/YouTube.lnk",
            "%APPDATA%/Microsoft/Windows/Start Menu/Programs/Edge Apps/YouTube.lnk",
            "%APPDATA%/Microsoft/Windows/Start Menu/Programs/Chrome Apps/YouTube Music.lnk",
            "%APPDATA%/Microsoft/Windows/Start Menu/Programs/Edge Apps/YouTube Music.lnk",
        ])
    if SYSTEM == "linux":
        return _linux_desktop_exists(["youtube"]) or _which_any(["youtube-music", "freetube"])
    return False


def detect_installed_apps() -> Dict[str, bool]:
    if SYSTEM == "windows":
        return {
            "spotify": _win_protocol_exists("spotify") or _exists_any([
                "%APPDATA%/Spotify/Spotify.exe",
                "%LOCALAPPDATA%/Microsoft/WindowsApps/Spotify.exe",
            ]),
            "youtube": _youtube_pwa_exists(),
            "apple_music": _win_protocol_exists("music") or _exists_any([
                "%LOCALAPPDATA%/Microsoft/WindowsApps/AppleMusic.exe",
            ]),
            "vlc": _exists_any([
                "%ProgramFiles%/VideoLAN/VLC/vlc.exe",
                "%ProgramFiles(x86)%/VideoLAN/VLC/vlc.exe",
            ]) or _which_any(["vlc"]),
            "zoom": _win_protocol_exists("zoommtg") or _exists_any(["%APPDATA%/Zoom/bin/Zoom.exe"]),
            "teams": _win_protocol_exists("msteams") or _exists_any([
                "%LOCALAPPDATA%/Microsoft/Teams/current/Teams.exe",
                "%LOCALAPPDATA%/Microsoft/WindowsApps/ms-teams.exe",
            ]),
            "discord": _win_protocol_exists("discord") or _exists_any(["%LOCALAPPDATA%/Discord/Update.exe"]),
            "slack": _win_protocol_exists("slack") or _exists_any(["%LOCALAPPDATA%/slack/slack.exe"]),
            "telegram": _win_protocol_exists("tg") or _exists_any(["%APPDATA%/Telegram Desktop/Telegram.exe"]),
            "whatsapp": _win_protocol_exists("whatsapp") or _exists_any([
                "%LOCALAPPDATA%/WhatsApp/WhatsApp.exe",
            ]),
        }

    if SYSTEM == "darwin":
        return {
            "spotify": _mac_app_exists(["Spotify.app"]),
            "youtube": _youtube_pwa_exists(),
            "apple_music": _exists_any(["/System/Applications/Music.app"]) or _mac_app_exists(["Music.app"]),
            "vlc": _mac_app_exists(["VLC.app"]),
            "zoom": _mac_app_exists(["zoom.us.app"]),
            "teams": _mac_app_exists(["Microsoft Teams.app", "Microsoft Teams (work or school).app"]),
            "discord": _mac_app_exists(["Discord.app"]),
            "slack": _mac_app_exists(["Slack.app"]),
            "telegram": _mac_app_exists(["Telegram.app"]),
            "whatsapp": _mac_app_exists(["WhatsApp.app"]),
        }

    # Linux
    return {
        "spotify": _which_any(["spotify"]) or _linux_desktop_exists(["spotify"]),
        "youtube": _youtube_pwa_exists(),
        "apple_music": _linux_desktop_exists(["apple-music", "cider"]),
        "vlc": _which_any(["vlc"]) or _linux_desktop_exists(["vlc"]),
        "zoom": _which_any(["zoom"]) or _linux_desktop_exists(["zoom"]),
        "teams": _which_any(["teams", "teams-for-linux"]) or _linux_desktop_exists(["teams"]),
        "discord": _which_any(["discord"]) or _linux_desktop_exists(["discord"]),
        "slack": _which_any(["slack"]) or _linux_desktop_exists(["slack"]),
        "telegram": _which_any(["telegram-desktop"]) or _linux_desktop_exists(["telegram"]),
        "whatsapp": _linux_desktop_exists(["whatsapp"]),
    }


def _trigger_spotify_play() -> None:
    """Best-effort play trigger after launching Spotify URI."""
    time.sleep(1.1)
    try:
        if SYSTEM == "darwin":
            subprocess.run(
                ["osascript", "-e", 'tell application "Spotify" to play'],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        elif SYSTEM == "linux":
            subprocess.run(
                [
                    "dbus-send",
                    "--print-reply",
                    "--dest=org.mpris.MediaPlayer2.spotify",
                    "/org/mpris/MediaPlayer2",
                    "org.mpris.MediaPlayer2.Player.Play",
                ],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
        elif SYSTEM == "windows":
            # Send media Play/Pause only via harmless PowerShell WScript key
            # (Spotify desktop usually auto-starts track URIs, but this helps when paused)
            ps = (
                "$w = New-Object -ComObject WScript.Shell; "
                "$w.SendKeys([char]179)"
            )
            subprocess.run(
                ["powershell", "-NoProfile", "-WindowStyle", "Hidden", "-Command", ps],
                check=False,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
            )
    except Exception:
        pass


def open_native_app(app_id: str, native_uri: str, browser_url: str, auto_play: bool) -> dict:
    installed = detect_installed_apps()
    if not installed.get(app_id, False):
        return {"launched": False, "reason": "app_not_installed", "appId": app_id}

    try:
        if app_id == "vlc" and browser_url:
            if SYSTEM == "windows":
                for cand in (
                    "%ProgramFiles%/VideoLAN/VLC/vlc.exe",
                    "%ProgramFiles(x86)%/VideoLAN/VLC/vlc.exe",
                ):
                    exe = Path(os.path.expandvars(cand))
                    if exe.exists():
                        subprocess.Popen([str(exe), "--play-and-exit", browser_url])
                        return {"launched": True, "appId": app_id}
            elif SYSTEM == "darwin":
                subprocess.Popen(["open", "-a", "VLC", browser_url])
                return {"launched": True, "appId": app_id}
            else:
                vlc = shutil.which("vlc")
                if vlc:
                    subprocess.Popen([vlc, browser_url], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                    return {"launched": True, "appId": app_id}

        if SYSTEM == "windows":
            os.startfile(native_uri)  # type: ignore[attr-defined]
        elif SYSTEM == "darwin":
            subprocess.Popen(["open", native_uri], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            subprocess.Popen(["xdg-open", native_uri], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

        if app_id == "spotify" and auto_play:
            _trigger_spotify_play()

        return {"launched": True, "appId": app_id}
    except Exception as exc:
        return {"launched": False, "reason": str(exc), "appId": app_id}


def main() -> None:
    while True:
        msg = read_message()
        if msg is None:
            break
        action = msg.get("action")
        if action == "detect_apps":
            send_message({
                "ok": True,
                "version": VERSION,
                "platform": SYSTEM,
                "installedApps": detect_installed_apps(),
            })
        elif action == "open_app":
            res = open_native_app(
                app_id=str(msg.get("appId") or ""),
                native_uri=str(msg.get("nativeUri") or ""),
                browser_url=str(msg.get("browserUrl") or ""),
                auto_play=bool(msg.get("autoPlay")),
            )
            send_message({"ok": True, **res})
        elif action == "ping":
            send_message({"ok": True, "version": VERSION, "platform": SYSTEM})
        else:
            send_message({"ok": False, "error": f"Unknown action: {action}"})


if __name__ == "__main__":
    main()
