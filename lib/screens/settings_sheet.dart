import 'package:material_ui/material_ui.dart';

class SettingsSheet extends StatelessWidget {
  final ThemeMode themeMode;
  final bool clipboardAutoDetect;
  final bool openInChromeByDefault;
  final int totalLinks;
  final int totalCategories;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final ValueChanged<bool> onClipboardAutoDetectChanged;
  final ValueChanged<bool> onOpenInChromeChanged;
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
    required this.totalLinks,
    required this.totalCategories,
    required this.onThemeModeChanged,
    required this.onClipboardAutoDetectChanged,
    required this.onOpenInChromeChanged,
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
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.94,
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
                'Settings & Backup',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                '$totalLinks saved links across $totalCategories categories',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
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
              Text(
                'QUICK SAVE & BROWSER',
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
              Text(
                'HOW TO SAVE WHEN COPYING',
                style: theme.textTheme.labelSmall?.copyWith(
                  letterSpacing: 1.1,
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TipRow(
                        icon: Icons.share_rounded,
                        text: 'In Chrome or any app, tap Share -> Save to LinkVault.',
                      ),
                      const SizedBox(height: 8),
                      _TipRow(
                        icon: Icons.text_fields_rounded,
                        text: 'Select a link anywhere and tap Save to LinkVault from the copy popup.',
                      ),
                      const SizedBox(height: 8),
                      _TipRow(
                        icon: Icons.content_paste_rounded,
                        text: 'Copy any link and open LinkVault — a quick Save banner appears automatically.',
                      ),
                      const SizedBox(height: 8),
                      _TipRow(
                        icon: Icons.touch_app_rounded,
                        text: 'Long-press the LinkVault app icon for the "Save Copied" shortcut.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                'BACKUP & RESTORE (JSON)',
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
                      leading: const Icon(Icons.upload_file_rounded),
                      title: const Text(
                        'Export backup file (.json)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Save all links and categories'),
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
                        'Import backup file (.json)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: const Text('Restore & merge links from a JSON file'),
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
                  'LinkVault v1.0.0 · Local & private on your phone',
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
