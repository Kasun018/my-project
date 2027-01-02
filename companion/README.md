# PulseRemind Optional OS App Helper

Browsers do not allow websites or extensions to inspect which desktop apps are installed on your computer.
If you want **real automatic OS detection** (so PulseRemind opens **Spotify**, **YouTube PWA**, **VLC**, **Zoom**, **Teams**, **Discord**, **Slack**, **Telegram**, or **WhatsApp** *only* when installed on your machine and triggers desktop playback automatically), install this lightweight zero-dependency Python 3 helper.

> **Note:** The extension works great even *without* this helper — you can toggle your installed apps in **PulseRemind Settings**, and it uses smart blur-detection fallback to browser auto-play.

## Requirements
- Python 3.8+ (standard library only, no `pip install` needed)
- Your PulseRemind **Extension ID** from `chrome://extensions` (enable *Developer mode* to see the ID)

## Installation

### Windows
```bat
install_windows.bat YOUR_EXTENSION_ID
```

### macOS
```bash
chmod +x install_macos.sh pulseremind_host.py
./install_macos.sh YOUR_EXTENSION_ID
```

### Linux
```bash
chmod +x install_linux.sh pulseremind_host.py
./install_linux.sh YOUR_EXTENSION_ID
```

## Verify
Open **PulseRemind → Settings → Check App Helper**. It will show **Connected** along with a green **Detected** badge beside every app found on your computer.
