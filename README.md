# PulseRemind

A smart **Chrome / Edge / Brave (Manifest V3) browser extension** that reminds you on time, **auto-opens & auto-plays** links in your browser or **native desktop app (only if installed!)**, lets you **show or hide thumbnails**, and packs genuinely useful everyday reminder features beyond just links.

## Key Features

### Auto-Open & Auto-Play (Smart App Routing)
- **Browser Auto-Play**: One-shot content script injected *only* into tabs launched by PulseRemind (never touches normal browsing):
  - **YouTube & YouTube Music** (`watch`, `youtu.be`, `shorts`, `music.youtube.com`)
  - **Spotify Web Player** (`open.spotify.com`)
  - **SoundCloud, Vimeo, Twitch**, and direct `.mp3` / `.mp4` / `.webm` / `.m4a` / `.ogg` links
  - Handles browser autoplay restrictions smoothly with a floating **Tap to unmute / Tap to play** pill if needed.
- **Native App Only If Installed** (Spotify, YouTube PWA, Apple Music, VLC, Zoom, Microsoft Teams, Discord, Slack, Telegram, WhatsApp):
  - **Automatic OS Detection (optional)**: Install the zero-dependency Python 3 **OS App Helper** (`companion/`) so PulseRemind genuinely checks whether an app is installed on Windows, macOS, or Linux, launches it, and sends a Play command (Spotify AppleScript / DBus MPRIS / media key, VLC stream launch).
  - **Pure Extension Mode**: Toggle which apps you have installed in **Settings → Installed Apps**. When triggered, PulseRemind tries the native app URI and automatically falls back to opening & auto-playing in the browser if the app doesn't respond.
  - Per-reminder choice: **Smart (app if installed)**, **Always browser + play**, or **Try native app first**.

### Optional Thumbnails ("Show if you want")
- **Global Toggle** right in the popup toolbar (one click to show or hide all thumbnails).
- **Per-Reminder Override**: `Follow global`, `Always show`, or `Hide`.
- **Smart Sources**: instant YouTube thumbnails, Spotify & Vimeo cover art (via public oEmbed), website favicons, custom image URLs, or **compressed local image upload** (great for non-link reminders too!).

### Useful Non-Link Reminder Features
- **Interactive Checklists / Subtasks** with inline progress bar right on each card.
- **Quick Notes & Copyable Snippets**.
- **Natural Language Quick-Add**: type `"Stretch every 2 hours"`, `"Pay rent tomorrow at 9:30am !high"`, or paste any URL.
- **Quick Countdown Presets**: `+5m`, `+15m`, `25m Focus`, `+1h`.
- **Flexible Recurrence**: Every X min, Every X hrs, Daily, Weekdays, Weekly, Monthly.
- **Smart Snooze** (`5m`, `15m`, `1h`, `Tomorrow 9am`) + **Persistent Nag Mode** (repeat until marked Done).
- **Pre-Reminder Alerts** (5 / 10 / 15 / 30 min warning before trigger).
- **Missed Reminder Catch-Up**: groups overdue reminders on a single clean page on browser restart instead of opening 10 tabs at once.
- **Quiet Hours (Do Not Disturb)** with overnight window support & optional High-priority override.
- **Reusable Templates**, **Habit Streaks & Stats**, **Synthesized Alert Sounds** (Web Audio API, zero external files), **Dark / Light / System Theme**, **Search**, and **JSON Backup / Restore**.

## Install the Extension (v1.0.0)

1. Download **`pulseremind-extension-v1.0.0.zip`** from the [Releases](https://github.com/Kasun018/my-project/releases) page and unzip it.
2. Open Chrome / Edge / Brave and go to `chrome://extensions` (or `edge://extensions`).
3. Turn on **Developer mode** (top-right toggle).
4. Click **Load unpacked** and select the unzipped folder containing `manifest.json`.
5. Pin **PulseRemind** to your toolbar (shortcut: `Alt+Shift+R`).

### Optional: Install the OS App Helper (Real App Detection)
1. Download **`pulseremind-companion-v1.0.0.zip`** from Releases and unzip it.
2. Copy your **Extension ID** from `chrome://extensions`.
3. Run the installer for your OS:
   - **Windows**: `install_windows.bat YOUR_EXTENSION_ID`
   - **macOS**: `./install_macos.sh YOUR_EXTENSION_ID`
   - **Linux**: `./install_linux.sh YOUR_EXTENSION_ID`
4. Open **PulseRemind → Settings → Check App Helper**.

## Development & Tests

```bash
# Regenerate PNG icons (requires Pillow)
python3 scripts/generate_icons.py

# Run unit tests
npm test

# Validate manifest, run tests, and build release ZIPs in release/
npm run build:release
```

## License
MIT © 2027 Kasun018
