## LinkVault v1.3.1 (Android APK)

Reliable **exact-time auto-open reminders** on Android 10–15, even when the app is closed or the screen is locked.

### What's Fixed
- **Exact-time alarms (`setAlarmClock`)**: Switched away from inexact `setAndAllowWhileIdle` batching so reminders like **11:00 AM** fire right on time, even in Doze mode.
- **No more silent Android background-launch blocks**: Added `ReminderLaunchActivity` trampoline with `setFullScreenIntent` + `SYSTEM_ALERT_WINDOW` support so scheduled links actually auto-open on Android 10–15 (instead of silently failing in `BroadcastReceiver`).
- **Auto-open enabled by default**: New link reminders now turn **Auto-open & play on reminder** ON automatically (you can still toggle it off per link).
- **Survives phone reboot / updates**: Added `ReminderBootReceiver` with persistent native reminder storage so scheduled reminders stay armed after restart, update, or clock/timezone changes.
- **Auto-open permissions checker in Settings**: Check live status and grant **Exact alarms**, **Display over other apps**, **Full-screen alerts**, and **Unrestricted battery** with one tap.
- Notification taps now honor each link's **Open with** mode (`smart` / `browser` / `app`).

### Install / Upgrade
1. Download **`LinkVault-v1.3.1.apk`** below on your Android phone.
2. Open the file and allow **Install unknown apps** if prompted.
3. Tap **Install** (or **Update**) and open **LinkVault**.
4. For guaranteed background auto-open on Android 12–15 / Xiaomi / Samsung / Oppo / Vivo, open **Settings → Auto-open reminders** and allow **Display over other apps** and **Unrestricted battery**.

> All existing saved links, folders, reminders, and Private Vault data remain encrypted locally on your device.

