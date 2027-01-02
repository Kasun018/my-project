import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';
import '../services/native_service.dart';

class SettingsSheet extends StatefulWidget {
  final ThemeMode themeMode;
  final bool clipboardAutoDetect;
  final bool openInChromeByDefault;
  final bool preferNativeApps;
  final bool showThumbnails;
  final bool cleanTrackingUrls;
  final bool autoFetchTitle;
  final bool appLockEnabled;
  final bool privacyScreenEnabled;
  final AutoLockTimeout autoLockTimeout;
  final int totalLinks;
  final int privateLinks;
  final int totalCategories;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function(bool) onClipboardAutoDetectChanged;
  final Future<void> Function(bool) onOpenInChromeChanged;
  final Future<void> Function(bool) onPreferNativeAppsChanged;
  final Future<void> Function(bool) onShowThumbnailsChanged;
  final Future<void> Function(bool) onCleanTrackingChanged;
  final Future<void> Function(bool) onAutoFetchTitleChanged;
  final Future<bool> Function(bool) onAppLockChanged;
  final Future<void> Function(bool) onPrivacyScreenChanged;
  final Future<void> Function(AutoLockTimeout) onAutoLockTimeoutChanged;
  final VoidCallback onExportEncryptedBackup;
  final VoidCallback onExportJsonFile;
  final VoidCallback onCopyBackupJson;
  final VoidCallback onImportJsonFile;
  final VoidCallback onPasteBackupJson;
  final VoidCallback onManageCategories;
  final VoidCallback onClearAllLinks;

  const SettingsSheet({
    super.key,
    required this.themeMode,
    required this.clipboardAutoDetect,
    required this.openInChromeByDefault,
    required this.preferNativeApps,
    required this.showThumbnails,
    required this.cleanTrackingUrls,
    required this.autoFetchTitle,
    required this.appLockEnabled,
    required this.privacyScreenEnabled,
    required this.autoLockTimeout,
    required this.totalLinks,
    required this.privateLinks,
    required this.totalCategories,
    required this.onThemeModeChanged,
    required this.onClipboardAutoDetectChanged,
    required this.onOpenInChromeChanged,
    required this.onPreferNativeAppsChanged,
    required this.onShowThumbnailsChanged,
    required this.onCleanTrackingChanged,
    required this.onAutoFetchTitleChanged,
    required this.onAppLockChanged,
    required this.onPrivacyScreenChanged,
    required this.onAutoLockTimeoutChanged,
    required this.onExportEncryptedBackup,
    required this.onExportJsonFile,
    required this.onCopyBackupJson,
    required this.onImportJsonFile,
    required this.onPasteBackupJson,
    required this.onManageCategories,
    required this.onClearAllLinks,
  });

  @override
  State<SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<SettingsSheet>
    with WidgetsBindingObserver {
  late ThemeMode _themeMode;
  late bool _clipboardAutoDetect;
  late bool _openInChromeByDefault;
  late bool _preferNativeApps;
  late bool _showThumbnails;
  late bool _cleanTrackingUrls;
  late bool _autoFetchTitle;
  late bool _appLockEnabled;
  late bool _privacyScreenEnabled;
  late AutoLockTimeout _autoLockTimeout;
  List<InstalledAppStatus> _installedApps = const [];
  ReminderPermissionStatus? _permStatus;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeMode = widget.themeMode;
    _clipboardAutoDetect = widget.clipboardAutoDetect;
    _openInChromeByDefault = widget.openInChromeByDefault;
    _preferNativeApps = widget.preferNativeApps;
    _showThumbnails = widget.showThumbnails;
    _cleanTrackingUrls = widget.cleanTrackingUrls;
    _autoFetchTitle = widget.autoFetchTitle;
    _appLockEnabled = widget.appLockEnabled;
    _privacyScreenEnabled = widget.privacyScreenEnabled;
    _autoLockTimeout = widget.autoLockTimeout;
    _loadInstalledApps();
    _loadPermissionStatus();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadPermissionStatus();
    }
  }

  Future<void> _loadInstalledApps() async {
    final apps = await NativeService.instance.getInstalledApps();
    if (!mounted) return;
    setState(() => _installedApps = apps);
  }

  Future<void> _loadPermissionStatus() async {
    final status = await NativeService.instance.getReminderPermissionStatus();
    if (!mounted) return;
    setState(() => _permStatus = status);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summaryParts = [
      '${widget.totalLinks} ${widget.totalLinks == 1 ? 'link' : 'links'}',
      if (widget.privateLinks > 0) '${widget.privateLinks} private',
      '${widget.totalCategories} folders',
    ].join(' · ');

    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, controller) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 12),
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outline,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Settings', style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(
                      '$summaryParts · Saved privately on this phone',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const Divider(),
              Expanded(
                child: ListView(
                  controller: controller,
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
                  children: [
                    // Privacy & lock
              _SectionHeading(title: 'Privacy & lock'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _appLockEnabled,
                      onChanged: (enable) async {
                        final applied = await widget.onAppLockChanged(enable);
                        if (!mounted || !applied) return;
                        setState(() {
                          _appLockEnabled = enable;
                          if (enable) _privacyScreenEnabled = true;
                        });
                      },
                      secondary: const Icon(Icons.fingerprint_rounded),
                      title: const Text(
                        'Lock with fingerprint or PIN',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Ask before opening LinkVault',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (_appLockEnabled) ...[
                      const Divider(indent: 56),
                      ListTile(
                        leading: const Icon(Icons.timer_outlined),
                        title: const Text(
                          'Lock after leaving app',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: DropdownButton<AutoLockTimeout>(
                          value: _autoLockTimeout,
                          underline: const SizedBox.shrink(),
                          onChanged: (val) async {
                            if (val == null) return;
                            setState(() => _autoLockTimeout = val);
                            await widget.onAutoLockTimeoutChanged(val);
                          },
                          items: AutoLockTimeout.values
                              .map(
                                (t) => DropdownMenuItem(
                                  value: t,
                                  child: Text(t.label),
                                ),
                              )
                              .toList(),
                        ),
                      ),
                    ],
                    const Divider(indent: 56),
                    SwitchListTile(
                      value: _privacyScreenEnabled,
                      onChanged: (val) async {
                        setState(() => _privacyScreenEnabled = val);
                        await widget.onPrivacyScreenChanged(val);
                      },
                      secondary: const Icon(Icons.visibility_off_outlined),
                      title: const Text(
                        'Hide previews & screenshots',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Blurs recent apps and blocks screen captures',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // Appearance
              _SectionHeading(title: 'Appearance'),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('Match phone'),
                    icon: Icon(Icons.brightness_auto_rounded, size: 17),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_outlined, size: 17),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_outlined, size: 17),
                  ),
                ],
                selected: {_themeMode},
                onSelectionChanged: (set) {
                  if (set.isEmpty) return;
                  final next = set.first;
                  setState(() => _themeMode = next);
                  widget.onThemeModeChanged(next);
                },
              ),
              const SizedBox(height: 22),

              // Browsing & smart helpers
              _SectionHeading(title: 'Browsing & helpful tools'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: _showThumbnails,
                      onChanged: (val) async {
                        setState(() => _showThumbnails = val);
                        await widget.onShowThumbnailsChanged(val);
                      },
                      secondary: const Icon(Icons.image_outlined),
                      title: const Text(
                        'Show thumbnails',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Display YouTube, Spotify & web preview images',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(indent: 56),
                    SwitchListTile(
                      value: _preferNativeApps,
                      onChanged: (val) async {
                        setState(() => _preferNativeApps = val);
                        await widget.onPreferNativeAppsChanged(val);
                      },
                      secondary: const Icon(Icons.apps_rounded),
                      title: const Text(
                        'Open in native app if installed',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Plays Spotify, YouTube, VLC & more in their app when installed; else browser',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    if (_installedApps.isNotEmpty) ...[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(56, 0, 16, 12),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: _installedApps.map((app) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: app.installed
                                    ? theme.colorScheme.primaryContainer
                                    : theme.colorScheme.surfaceContainer,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                app.installed ? '✓ ${app.name}' : app.name,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: app.installed
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                  color: app.installed
                                      ? theme.colorScheme.onPrimaryContainer
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                    const Divider(indent: 56),
                    SwitchListTile(
                      value: _openInChromeByDefault,
                      onChanged: (val) async {
                        setState(() => _openInChromeByDefault = val);
                        await widget.onOpenInChromeChanged(val);
                      },
                      secondary: const Icon(Icons.open_in_browser_rounded),
                      title: const Text(
                        'Open in Chrome by default',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Uses your regular browser if Chrome isn’t installed',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(indent: 56),
                    SwitchListTile(
                      value: _clipboardAutoDetect,
                      onChanged: (val) async {
                        setState(() => _clipboardAutoDetect = val);
                        await widget.onClipboardAutoDetectChanged(val);
                      },
                      secondary: const Icon(Icons.content_paste_go_rounded),
                      title: const Text(
                        'Spot copied links',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Quietly offers to save links you copied when you return',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(indent: 56),
                    SwitchListTile(
                      value: _cleanTrackingUrls,
                      onChanged: (val) async {
                        setState(() => _cleanTrackingUrls = val);
                        await widget.onCleanTrackingChanged(val);
                      },
                      secondary: const Icon(Icons.cleaning_services_rounded),
                      title: const Text(
                        'Clean messy tracking links',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Removes extra ad tags like utm, fbclid, and gclid',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(indent: 56),
                    SwitchListTile(
                      value: _autoFetchTitle,
                      onChanged: (val) async {
                        setState(() => _autoFetchTitle = val);
                        await widget.onAutoFetchTitleChanged(val);
                      },
                      secondary: const Icon(Icons.title_rounded),
                      title: const Text(
                        'Fill in page titles automatically',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Checks the page title privately without sending cookies',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    const Divider(indent: 56),
                    ListTile(
                      leading: const Icon(Icons.folder_outlined),
                      title: const Text(
                        'Manage folders',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${widget.totalCategories} folders',
                        style: theme.textTheme.bodySmall,
                      ),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onManageCategories();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              if (_permStatus != null) ...[
                _SectionHeading(title: 'Auto-open reminders'),
                Card(
                  child: Column(
                    children: [
                      _PermissionRow(
                        icon: Icons.alarm_on_rounded,
                        title: 'Exact reminder timing',
                        subtitle: 'Fires right on time (even in Doze)',
                        granted: _permStatus!.exactAlarms,
                        onFix: () =>
                            NativeService.instance.openExactAlarmSettings(),
                      ),
                      const Divider(indent: 56),
                      _PermissionRow(
                        icon: Icons.layers_outlined,
                        title: 'Display over other apps',
                        subtitle: 'Allows auto-opening links from background',
                        granted: _permStatus!.drawOverlays,
                        onFix: () =>
                            NativeService.instance.openOverlaySettings(),
                      ),
                      const Divider(indent: 56),
                      _PermissionRow(
                        icon: Icons.fullscreen_rounded,
                        title: 'Full-screen alerts',
                        subtitle: 'Wakes screen to open links when locked',
                        granted: _permStatus!.fullScreenIntent,
                        onFix: () => NativeService.instance
                            .openFullScreenIntentSettings(),
                      ),
                      const Divider(indent: 56),
                      _PermissionRow(
                        icon: Icons.battery_saver_rounded,
                        title: 'Unrestricted battery',
                        subtitle: 'Stops phone from delaying reminders',
                        granted: _permStatus!.ignoringBatteryOptimizations,
                        onFix: () => NativeService.instance
                            .openBatteryOptimizationSettings(),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
              ],

              // Shortcuts
              _SectionHeading(title: 'Faster ways to save'),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TipRow(
                        icon: Icons.share_outlined,
                        text: 'Tap Share → Save to LinkVault from Chrome or any app.',
                      ),
                      SizedBox(height: 10),
                      _TipRow(
                        icon: Icons.text_fields_rounded,
                        text: 'Select a link in text and choose Save to LinkVault.',
                      ),
                      SizedBox(height: 10),
                      _TipRow(
                        icon: Icons.dashboard_customize_outlined,
                        text: 'Add the “Save Copied” tile to Quick Settings.',
                      ),
                      SizedBox(height: 10),
                      _TipRow(
                        icon: Icons.touch_app_outlined,
                        text: 'Long-press the LinkVault icon for a quick save.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 22),

              // Backups
              _SectionHeading(title: 'Backups'),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.enhanced_encryption_outlined,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text(
                        'Encrypted backup',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        'Password-protected .lvault file (recommended)',
                        style: theme.textTheme.bodySmall,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onExportEncryptedBackup();
                      },
                    ),
                    const Divider(indent: 56),
                    ListTile(
                      leading: const Icon(Icons.upload_file_outlined),
                      title: const Text(
                        'Plain JSON backup',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Unencrypted copy for moving between devices',
                        style: theme.textTheme.bodySmall,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onExportJsonFile();
                      },
                    ),
                    const Divider(indent: 56),
                    ListTile(
                      leading: const Icon(Icons.copy_all_outlined),
                      title: const Text(
                        'Copy backup text',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Copy your links as JSON to clipboard',
                        style: theme.textTheme.bodySmall,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onCopyBackupJson();
                      },
                    ),
                    const Divider(indent: 56),
                    ListTile(
                      leading: const Icon(Icons.download_outlined),
                      title: const Text(
                        'Restore from a file',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Merges .lvault or .json without losing current links',
                        style: theme.textTheme.bodySmall,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onImportJsonFile();
                      },
                    ),
                    const Divider(indent: 56),
                    ListTile(
                      leading: const Icon(Icons.assignment_returned_outlined),
                      title: const Text(
                        'Restore from pasted text',
                        style: TextStyle(fontWeight: FontWeight.w500),
                      ),
                      subtitle: Text(
                        'Paste backup JSON directly',
                        style: theme.textTheme.bodySmall,
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        widget.onPasteBackupJson();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),
              if (widget.totalLinks > 0)
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onClearAllLinks();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(
                      color: theme.colorScheme.error.withValues(alpha: 0.4),
                    ),
                    minimumSize: const Size.fromHeight(48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Delete all saved links'),
                ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'LinkVault v1.3.1 · Encrypted on your phone',
                  style: theme.textTheme.bodySmall,
                ),
              ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PermissionRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool granted;
  final VoidCallback onFix;

  const _PermissionRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.granted,
    required this.onFix,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(
        icon,
        color: granted
            ? theme.colorScheme.primary
            : theme.colorScheme.onSurfaceVariant,
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
      subtitle: Text(subtitle, style: theme.textTheme.bodySmall),
      trailing: granted
          ? Icon(
              Icons.check_circle_rounded,
              color: theme.colorScheme.primary,
              size: 22,
            )
          : TextButton(
              onPressed: onFix,
              child: const Text('Allow'),
            ),
      onTap: granted ? null : onFix,
    );
  }
}

class _SectionHeading extends StatelessWidget {
  final String title;

  const _SectionHeading({required this.title});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: theme.textTheme.labelMedium?.copyWith(
          fontSize: 13,
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _TipRow extends StatelessWidget {
  final IconData icon;
  final String text;

  const _TipRow({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 17, color: theme.colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurface,
              fontSize: 13.5,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
