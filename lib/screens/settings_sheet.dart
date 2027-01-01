import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';

class SettingsSheet extends StatelessWidget {
  final ThemeMode themeMode;
  final bool clipboardAutoDetect;
  final bool openInChromeByDefault;
  final bool cleanTrackingUrls;
  final bool autoFetchTitle;
  final bool appLockEnabled;
  final bool privacyScreenEnabled;
  final AutoLockTimeout autoLockTimeout;
  final int totalLinks;
  final int privateLinks;
  final int totalCategories;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<bool> onClipboardAutoDetectChanged;
  final ValueChanged<bool> onOpenInChromeChanged;
  final ValueChanged<bool> onCleanTrackingChanged;
  final ValueChanged<bool> onAutoFetchTitleChanged;
  final ValueChanged<bool> onAppLockChanged;
  final ValueChanged<bool> onPrivacyScreenChanged;
  final ValueChanged<AutoLockTimeout> onAutoLockTimeoutChanged;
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
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, controller) {
          return ListView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.outlineVariant,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Settings & Security',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$totalLinks saved links ($privateLinks private) · $totalCategories folders · AES-256 Keystore encrypted',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),

              // SECURITY & PRIVACY
              Text(
                'SECURITY & PRIVACY',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: appLockEnabled,
                      onChanged: onAppLockChanged,
                      secondary: const Icon(Icons.fingerprint_rounded),
                      title: const Text(
                        'App Lock (Fingerprint / PIN)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Require biometric or screen lock to open LinkVault',
                      ),
                    ),
                    if (appLockEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.timer_outlined),
                        title: const Text(
                          'Auto-lock timeout',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: DropdownButton<AutoLockTimeout>(
                          value: autoLockTimeout,
                          underline: const SizedBox.shrink(),
                          onChanged: (val) {
                            if (val != null) onAutoLockTimeoutChanged(val);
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
                    const Divider(height: 1),
                    SwitchListTile(
                      value: privacyScreenEnabled,
                      onChanged: onPrivacyScreenChanged,
                      secondary: const Icon(Icons.security_rounded),
                      title: const Text(
                        'Block Screenshots & Recents',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Prevents screenshots, screen recording & app preview leaks',
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // APPEARANCE
              Text(
                'APPEARANCE',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              SegmentedButton<ThemeMode>(
                segments: const [
                  ButtonSegment(
                    value: ThemeMode.system,
                    label: Text('System'),
                    icon: Icon(Icons.brightness_auto_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: ThemeMode.light,
                    label: Text('Light'),
                    icon: Icon(Icons.light_mode_rounded, size: 18),
                  ),
                  ButtonSegment(
                    value: ThemeMode.dark,
                    label: Text('Dark'),
                    icon: Icon(Icons.dark_mode_rounded, size: 18),
                  ),
                ],
                selected: {themeMode},
                onSelectionChanged: (set) {
                  if (set.isNotEmpty) onThemeModeChanged(set.first);
                },
              ),
              const SizedBox(height: 20),

              // SMART LINK TOOLS
              Text(
                'SMART LINK TOOLS',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: openInChromeByDefault,
                      onChanged: onOpenInChromeChanged,
                      secondary: const Icon(Icons.open_in_browser_rounded),
                      title: const Text(
                        'Open links in Chrome',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Falls back to default browser if Chrome is missing',
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      value: clipboardAutoDetect,
                      onChanged: onClipboardAutoDetectChanged,
                      secondary: const Icon(Icons.content_paste_go_rounded),
                      title: const Text(
                        'Detect copied links',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Offers to save a copied URL when you open LinkVault',
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      value: cleanTrackingUrls,
                      onChanged: onCleanTrackingChanged,
                      secondary: const Icon(Icons.cleaning_services_rounded),
                      title: const Text(
                        'Strip tracking parameters',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Removes fbclid, utm_*, si & gclid when saving links',
                      ),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      value: autoFetchTitle,
                      onChanged: onAutoFetchTitleChanged,
                      secondary: const Icon(Icons.auto_awesome_rounded),
                      title: const Text(
                        'Auto-fetch page title',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text(
                        'Fetches website title without sending cookies',
                      ),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.folder_copy_outlined),
                      title: const Text(
                        'Manage categories',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text('$totalCategories categories'),
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () {
                        Navigator.of(context).pop();
                        onManageCategories();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // HOW TO SAVE WHEN COPYING
              Text(
                'QUICK SAVE SHORTCUTS',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TipRow(
                        icon: Icons.share_rounded,
                        text: 'In Chrome or any app, tap Share -> Save to LinkVault.',
                      ),
                      SizedBox(height: 8),
                      _TipRow(
                        icon: Icons.text_fields_rounded,
                        text: 'Select a link anywhere and tap Save to LinkVault next to Copy.',
                      ),
                      SizedBox(height: 8),
                      _TipRow(
                        icon: Icons.dashboard_customize_rounded,
                        text: 'Add the "Save Copied" tile to your Quick Settings notification panel.',
                      ),
                      SizedBox(height: 8),
                      _TipRow(
                        icon: Icons.touch_app_rounded,
                        text: 'Long-press the LinkVault app icon for the "Save Copied" shortcut.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // BACKUP & RESTORE
              Text(
                'ENCRYPTED BACKUP & RESTORE',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: Icon(
                        Icons.enhanced_encryption_rounded,
                        color: theme.colorScheme.primary,
                      ),
                      title: const Text(
                        'Export encrypted backup (.lvault)',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: const Text(
                        'Password-protected AES-256-GCM file (Recommended)',
                      ),
                      onTap: () {
                        Navigator.of(context).pop();
                        onExportEncryptedBackup();
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.upload_file_rounded),
                      title: const Text(
                        'Export plain JSON (.json)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Unencrypted backup file'),
                      onTap: () {
                        Navigator.of(context).pop();
                        onExportJsonFile();
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.copy_all_rounded),
                      title: const Text(
                        'Copy backup JSON',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Copy backup data to clipboard'),
                      onTap: () {
                        Navigator.of(context).pop();
                        onCopyBackupJson();
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.download_rounded),
                      title: const Text(
                        'Import backup (.lvault / .json)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Restore & merge encrypted or plain backups'),
                      onTap: () {
                        Navigator.of(context).pop();
                        onImportJsonFile();
                      },
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.assignment_returned_outlined),
                      title: const Text(
                        'Import from pasted JSON',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Paste backup JSON directly'),
                      onTap: () {
                        Navigator.of(context).pop();
                        onPasteBackupJson();
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (totalLinks > 0)
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pop();
                    onClearAllLinks();
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: theme.colorScheme.error,
                    side: BorderSide(
                      color: theme.colorScheme.error.withValues(alpha: 0.45),
                    ),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.delete_sweep_outlined),
                  label: const Text('Clear all links'),
                ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  'LinkVault v1.1.0 · Hardware-encrypted local vault',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          );
        },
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
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: theme.textTheme.bodySmall?.copyWith(height: 1.35),
          ),
        ),
      ],
    );
  }
}
