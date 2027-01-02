# Changelog

## [1.0.0] - 2027-01-02
### Added
- **PulseRemind Manifest V3 Browser Extension** (Chrome, Edge, Brave, Opera, Chromium).
- **Auto-open & auto-play in browser** for YouTube, YouTube Music, Spotify Web, SoundCloud, Vimeo, Twitch, and direct MP3/MP4/WebM/audio/video links (one-shot content script with graceful unmute/play pill fallback).
- **Open & play in native app ONLY if installed** (Spotify, YouTube PWA, Apple Music, VLC, Zoom, Microsoft Teams, Discord, Slack, Telegram, WhatsApp) via:
  - Optional zero-dependency Python 3 **OS App Helper** (`companion/`) with real Windows/macOS/Linux app detection and desktop playback triggers.
  - Built-in manual **Installed Apps** checklist + smart blur-detection fallback to browser auto-play when the helper isn't installed.
- **Optional thumbnails** with global header toggle, per-reminder override (`Follow global / Always show / Hide`), instant YouTube thumbnails, Spotify/Vimeo oEmbed cover art, favicons, custom image URLs, and compressed local image uploads.
- **Useful non-link reminder features**: natural language quick-add parser, interactive checklists/subtasks with progress bars, notes/snippets, flexible recurrence (minutes, hourly, daily, weekdays, weekly, monthly), smart snooze, persistent nag mode, pre-reminder warnings, Quiet Hours (DND), missed reminder catch-up page, reusable templates, habit streaks & stats, synthesized Web Audio alert chimes, dark/light/system theme, search, and JSON backup/import.
- Automated unit tests (`node --test`), release packager (`scripts/build_release.sh`), and GitHub Actions CI.
