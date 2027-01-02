# LinkVault (Android)

A calm, private, offline-first Android app built with Flutter to save, organize, search, and open your important website links directly in Google Chrome.

## Features

- **Calm, Human-Centered UI (HCI):** Warm paper-stone light theme and espresso-charcoal dark theme, high-contrast typography, borderless site icons, quiet folder dots, generous touch targets, and friendly everyday language.
- **On-Device Smart Helpers (Private & Local):**
  - **Smart Folder Suggestions:** Quietly suggests the best folder when saving or pasting a link (including your custom folders) — always asks, never forces.
  - **Clean Page Titles:** Trims noisy trailing suffixes like ` - YouTube` or ` | Medium` while fetching titles without cookies.
  - **Natural Search:** Understands everyday words like `today`, `yesterday`, `pinned`, `reminder`, and `notes` alongside titles, domains, notes, and folders.
  - **Human Timestamps & Transparent Cleanup:** Shows friendly dates (`Just now`, `Today`, `Yesterday`) and clearly tells you when tracking tags (`utm_*`, `fbclid`, `gclid`, `si`) are removed.
- **Open Directly in Chrome:** One-tap Chrome button on every link card (with automatic fallback to your default browser if Chrome isn't installed).
- **Quick Save When Copying a Link:**
  1. **Share Sheet:** Tap **Share → Save to LinkVault** from Chrome, YouTube, WhatsApp, or any app.
  2. **Text Selection Menu:** Select any link text and choose **Save to LinkVault** right next to Copy.
  3. **Clipboard Auto-Detect:** Copy a link and return to LinkVault — a gentle suggestion banner appears with **Save it** and **Open in Chrome**.
  4. **Quick Settings Tile & App Shortcut:** Add the **Save Copied** tile or long-press the app icon.
- **Private Vault & Security:** Android Keystore AES-256 encryption, optional biometric/PIN App Lock, auto-lock timeout, private links with a one-tap **Lock now** bar, and screenshot/recents hiding.
- **Read-Later Reminders:** Quick reminder chips (**In 1 hour**, **Tonight, 8 PM**, **Tomorrow, 9 AM**, or custom time) with clear confirmation.
- **Encrypted Backup & Restore:** Password-protected `.lvault` backups or plain `.json` export/import and copy/paste merge.

## Build from Source

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The release APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`
