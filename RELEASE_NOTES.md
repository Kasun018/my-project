## LinkVault v1.3.0 (Android APK)

Smart reminders, installed-app-only auto-open & playback, and optional thumbnails.

### What's New
- **Auto-Open & Play on Reminder**: Toggle **Auto-open & play on reminder** on any scheduled link (plus **Once / Daily / Weekdays / Weekly** repeat rules). Notifications now include **Open & Play** and **Snooze 10m** actions right in the shade, and full-screen reminder intent support on locked screens.
- **Open & Play in Native App *Only If Installed***: Added a shared native Kotlin `AppRouter` that checks Android `PackageManager` before launching an app:
  - **Spotify** (`spotify:<type>:<id>:play` when installed — falls back to Chrome/browser otherwise)
  - **YouTube & YouTube Music** (opens native app if installed, else browser with `autoplay=1`)
  - **VLC, SoundCloud, Apple Music, Twitch, Zoom, Microsoft Teams, Discord, Slack, Telegram, WhatsApp**
  - View live **Detected Apps** badges inside **Settings → Open in native app if installed**.
- **Optional Thumbnails**:
  - One-tap **Show/Hide thumbnails** toggle button right in the home header and in **Settings**.
  - Per-link override (**Follow global / Always show / Hide**), live preview, and custom thumbnail URL field.
  - Auto-fetches YouTube thumbnails, Spotify artwork (via oEmbed), and OpenGraph preview images without sending cookies.

### Install / Upgrade
1. Download **`LinkVault-v1.3.0.apk`** below on your Android phone.
2. Open the file and allow **Install unknown apps** if prompted.
3. Tap **Install** (or **Update**) and open **LinkVault**.

> All existing saved links, folders, reminders, and Private Vault data remain encrypted locally on your device.
