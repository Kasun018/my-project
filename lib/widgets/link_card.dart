import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';

class LinkCard extends StatelessWidget {
  final LinkItem item;
  final LinkCategory category;
  final bool openInChromeDefault;
  final VoidCallback onOpenPrimary;
  final VoidCallback onOpenChrome;
  final VoidCallback onOpenDefaultBrowser;
  final VoidCallback onToggleFavorite;
  final VoidCallback onTogglePrivate;
  final VoidCallback onSetReminder;
  final VoidCallback onCopyUrl;
  final VoidCallback onShare;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const LinkCard({
    super.key,
    required this.item,
    required this.category,
    required this.openInChromeDefault,
    required this.onOpenPrimary,
    required this.onOpenChrome,
    required this.onOpenDefaultBrowser,
    required this.onToggleFavorite,
    required this.onTogglePrivate,
    required this.onSetReminder,
    required this.onCopyUrl,
    required this.onShare,
    required this.onEdit,
    required this.onDelete,
  });

  String _formatReminder(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final targetDay = DateTime(dt.year, dt.month, dt.day);
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final minute = dt.minute.toString().padLeft(2, '0');
    final amPm = dt.hour >= 12 ? 'PM' : 'AM';
    final timeStr = '$hour12:$minute $amPm';
    final diff = targetDay.difference(today).inDays;
    if (diff == 0) return 'Today $timeStr';
    if (diff == 1) return 'Tomorrow $timeStr';
    return '${dt.month}/${dt.day} $timeStr';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final host = item.displayHost;
    final avatarColor = UrlHelper.avatarColorForHost(host);
    final initial = host.isNotEmpty ? host[0].toUpperCase() : 'L';
    final compactUrl = UrlHelper.compactDisplayUrl(item.url);
    final faviconUrl = UrlHelper.faviconUrl(item.url);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpenPrimary,
        onLongPress: onEdit,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 8, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: avatarColor.withValues(alpha: isDark ? 0.24 : 0.12),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: avatarColor.withValues(alpha: isDark ? 0.35 : 0.22),
                      ),
                    ),
                    alignment: Alignment.center,
                    clipBehavior: Clip.antiAlias,
                    child: faviconUrl.isNotEmpty
                        ? Image.network(
                            faviconUrl,
                            width: 24,
                            height: 24,
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => Text(
                              initial,
                              style: TextStyle(
                                color: isDark ? Colors.white : avatarColor,
                                fontWeight: FontWeight.w700,
                                fontSize: 18,
                              ),
                            ),
                          )
                        : Text(
                            initial,
                            style: TextStyle(
                              color: isDark ? Colors.white : avatarColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            if (item.isPrivate)
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  Icons.lock_rounded,
                                  size: 15,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          compactUrl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: item.isFavorite ? 'Remove pin' : 'Pin to favorites',
                    icon: Icon(
                      item.isFavorite
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: item.isFavorite
                          ? const Color(0xFFF59E0B)
                          : theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
                      size: 22,
                    ),
                    onPressed: onToggleFavorite,
                  ),
                  PopupMenuButton<String>(
                    padding: EdgeInsets.zero,
                    iconSize: 20,
                    icon: Icon(
                      Icons.more_vert_rounded,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'chrome':
                          onOpenChrome();
                        case 'browser':
                          onOpenDefaultBrowser();
                        case 'reminder':
                          onSetReminder();
                        case 'private':
                          onTogglePrivate();
                        case 'copy':
                          onCopyUrl();
                        case 'share':
                          onShare();
                        case 'edit':
                          onEdit();
                        case 'delete':
                          onDelete();
                      }
                    },
                    itemBuilder: (ctx) => [
                      const PopupMenuItem(
                        value: 'chrome',
                        child: Row(
                          children: [
                            Icon(Icons.open_in_browser_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Open in Chrome'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'browser',
                        child: Row(
                          children: [
                            Icon(Icons.language_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Open in Default Browser'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'reminder',
                        child: Row(
                          children: [
                            const Icon(Icons.notifications_active_outlined, size: 19),
                            const SizedBox(width: 10),
                            Text(item.hasActiveReminder
                                ? 'Edit / Clear reminder'
                                : 'Remind me later'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'private',
                        child: Row(
                          children: [
                            Icon(
                              item.isPrivate
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_outline_rounded,
                              size: 19,
                            ),
                            const SizedBox(width: 10),
                            Text(item.isPrivate
                                ? 'Move out of Private'
                                : 'Move to Private Vault'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'copy',
                        child: Row(
                          children: [
                            Icon(Icons.copy_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Copy link'),
                          ],
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'share',
                        child: Row(
                          children: [
                            Icon(Icons.share_rounded, size: 19),
                            SizedBox(width: 10),
                            Text('Share link'),
                          ],
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'edit',
                        child: Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 19),
                            SizedBox(width: 10),
                            Text('Edit'),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(
                              Icons.delete_outline_rounded,
                              size: 19,
                              color: theme.colorScheme.error,
                            ),
                            const SizedBox(width: 10),
                            Text(
                              'Delete',
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(left: 54, right: 8),
                  child: Text(
                    item.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                      height: 1.35,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 54, right: 6),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: category.color
                            .withValues(alpha: isDark ? 0.22 : 0.10),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            category.icon,
                            size: 13,
                            color: isDark
                                ? category.color.withValues(alpha: 0.95)
                                : category.color,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            category.name,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : category.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.hasActiveReminder) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.secondary
                              .withValues(alpha: isDark ? 0.22 : 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.alarm_rounded,
                              size: 12,
                              color: theme.colorScheme.secondary,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _formatReminder(item.reminderAt!),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? Colors.white
                                    : theme.colorScheme.secondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const Spacer(),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      tooltip: 'Copy link',
                      onPressed: onCopyUrl,
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 17,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 2),
                    FilledButton.tonalIcon(
                      onPressed: onOpenChrome,
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                      label: Text(
                        openInChromeDefault ? 'Chrome' : 'Open',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
