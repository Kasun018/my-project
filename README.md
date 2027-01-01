# LinkVault (Android)

A clean, private, offline-first Android app built with Flutter to save, organize, search, and open your important website links directly in Google Chrome.

## Features

- **Save & Organize Links:** Save website URLs with custom titles, optional notes, and color-coded categories (`General`, `Work`, `Study`, `Personal`, `Media`, `Tools`, plus custom folders).
- **Open Directly in Chrome:** One-tap Chrome button on every link card (uses native Android Chrome intent with automatic fallback to your default browser if Chrome isn't installed).
- **Quick Save When Copying a Link:**
  1. **Share Sheet:** Tap **Share → Save to LinkVault** from Chrome, YouTube, WhatsApp, or any app.
  2. **Text Selection Menu:** Select any link text and choose **Save to LinkVault** right next to Copy.
  3. **Clipboard Auto-Detect:** Copy a link and open/return to LinkVault — a quick-save banner appears with **Save Link** and **Chrome** actions (toggleable in Settings).
  4. **App Shortcut:** Long-press the LinkVault icon on your home screen and tap **Save Copied**.
- **Search, Filter & Sort:** Instant search across titles, URLs, notes, and categories; filter by **All**, **Favorites**, or category; sort by pinned first, newest, oldest, A–Z, or most opened.
- **Favorites / Pinning:** Star important links to keep them pinned at the top.
- **Backup & Restore (JSON):** Export/import your entire library as a `.json` file via Android's Storage Access Framework, or copy/paste JSON directly.
- **Light & Dark Mode:** Supports System, Light, and Dark themes.
- **Privacy First:** All data stays locally on your phone (no accounts, no cloud tracking).

## Build from Source

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
```

The release APK is generated at:
`build/app/outputs/flutter-apk/app-release.apk`
