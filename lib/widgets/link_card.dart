import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../models/link_item.dart';
import '../services/link_intelligence.dart';
import '../theme/app_theme.dart';

class LinkCard extends StatelessWidget {
  final LinkItem item;
  final LinkCategory category;
  final bool openInChromeDefault;
  final bool showThumbnails;
  final bool preferNativeApps;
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
    this.showThumbnails = true,
    this.preferNativeApps = true,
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final host = item.displayHost;
    final avatarColor = UrlHelper.avatarColorForHost(host);
    final initial = host.isNotEmpty ? host[0].toUpperCase() : 'L';
    final faviconUrl = UrlHelper.faviconUrl(item.url);
    final savedTime = LinkIntelligence.friendlyRelativeTime(item.createdAt);
    final pinColor = AppTheme.pinColor(context);
    final thumbUrl = item.shouldDisplayThumbnail(showThumbnails)
        ? item.resolvedThumbnailUrl
        : null;
    final isMedia = UrlHelper.isMediaUrl(item.url);
    final platformName = UrlHelper.detectPlatformName(item.url);

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onOpenPrimary();
        },
        onLongPress: () {
          HapticFeedback.mediumImpact();
          onEdit();
        },
        borderRadius: BorderRadius.circular(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (thumbUrl != null)
              Stack(
                children: [
                  AspectRatio(
                    aspectRatio: 16 / 8.5,
                    child: Image.network(
                      thumbUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                  if (isMedia || platformName != null)
                    Positioned(
                      right: 10,
                      bottom: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.72),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isMedia
                                  ? Icons.play_arrow_rounded
                                  : Icons.open_in_new_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                            if (platformName != null) ...[
                              const SizedBox(width: 4),
                              Text(
                                platformName,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 10, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Clean borderless domain mark
                      Container(
                        width: 40,
                        height: 40,
                        margin: const EdgeInsets.only(top: 1),
                        decoration: BoxDecoration(
                          color: isDark
                              ? const Color(0xFF272422)
                              : const Color(0xFFF3F0EA),
                          borderRadius: BorderRadius.circular(11),
                        ),
                        alignment: Alignment.center,
                        clipBehavior: Clip.antiAlias,
                        child: faviconUrl.isNotEmpty
                            ? Image.network(
                                faviconUrl,
                                width: 22,
                                height: 22,
                                fit: BoxFit.contain,
                                errorBuilder: (_, _, _) => Text(
                                  initial,
                                  style: TextStyle(
                                    color: isDark
                                        ? theme.colorScheme.onSurface
                                        : avatarColor,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                              )
                            : Text(
                                initial,
                                style: TextStyle(
                                  color: isDark
                                      ? theme.colorScheme.onSurface
                                      : avatarColor,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                      ),
                      const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15.2,
                                  height: 1.3,
                                ),
                              ),
                            ),
                            if (item.isPrivate)
                              Padding(
                                padding: const EdgeInsets.only(left: 6, top: 2),
                                child: Tooltip(
                                  message: 'Private link',
                                  child: Icon(
                                    Icons.lock_rounded,
                                    size: 14,
                                    color: theme.colorScheme.primary,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$host · $savedTime',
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
                  // Generous thumb targets (Fitts's Law)
                  IconButton(
                    constraints: const BoxConstraints(
                      minWidth: 42,
                      minHeight: 42,
                    ),
                    tooltip: item.isFavorite ? 'Unpin link' : 'Pin link',
                    icon: Icon(
                      item.isFavorite
                          ? Icons.star_rounded
                          : Icons.star_outline_rounded,
                      color: item.isFavorite
                          ? pinColor
                          : theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.65),
                      size: 21,
                    ),
                    onPressed: () {
                      HapticFeedback.selectionClick();
                      onToggleFavorite();
                    },
                  ),
                  PopupMenuButton<String>(
                    tooltip: 'More options',
                    constraints: const BoxConstraints(minWidth: 196),
                    icon: Icon(
                      Icons.more_horiz_rounded,
                      size: 21,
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
                        value: 'edit',
                        child: _MenuRow(
                          icon: Icons.edit_outlined,
                          label: 'Edit link',
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'copy',
                        child: _MenuRow(
                          icon: Icons.copy_rounded,
                          label: 'Copy address',
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'share',
                        child: _MenuRow(
                          icon: Icons.share_outlined,
                          label: 'Share',
                        ),
                      ),
                      const PopupMenuDivider(),
                      const PopupMenuItem(
                        value: 'chrome',
                        child: _MenuRow(
                          icon: Icons.open_in_browser_rounded,
                          label: 'Open in Chrome',
                        ),
                      ),
                      const PopupMenuItem(
                        value: 'browser',
                        child: _MenuRow(
                          icon: Icons.public_rounded,
                          label: 'Open in browser',
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'reminder',
                        child: _MenuRow(
                          icon: item.hasActiveReminder
                              ? Icons.notifications_active_outlined
                              : Icons.notifications_none_rounded,
                          label: item.hasActiveReminder
                              ? 'Change reminder'
                              : 'Remind me later',
                        ),
                      ),
                      PopupMenuItem(
                        value: 'private',
                        child: _MenuRow(
                          icon: item.isPrivate
                              ? Icons.lock_open_rounded
                              : Icons.lock_outline_rounded,
                          label: item.isPrivate
                              ? 'Make public'
                              : 'Keep private',
                        ),
                      ),
                      const PopupMenuDivider(),
                      PopupMenuItem(
                        value: 'delete',
                        child: _MenuRow(
                          icon: Icons.delete_outline_rounded,
                          label: 'Remove',
                          color: theme.colorScheme.error,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (item.note.isNotEmpty) ...[
                const SizedBox(height: 9),
                Padding(
                  padding: const EdgeInsets.only(left: 53, right: 12),
                  child: Text(
                    item.note,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.78),
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.only(left: 53, right: 4),
                child: Row(
                  children: [
                    // Quiet folder tag with subtle colored dot (no rainbow box soup)
                    Flexible(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: category.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              category.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (item.hasActiveReminder) ...[
                      const SizedBox(width: 10),
                      Flexible(
                        child: InkWell(
                          onTap: onSetReminder,
                          borderRadius: BorderRadius.circular(8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.softAccentSurface(context),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  item.reminderAutoOpen
                                      ? Icons.play_circle_outline_rounded
                                      : Icons.schedule_rounded,
                                  size: 12,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    [
                                      LinkIntelligence.friendlyReminderLabel(
                                        item.reminderAt!,
                                      ),
                                      if (item.reminderRepeat != 'none')
                                        item.reminderRepeat,
                                    ].join(' · '),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const Spacer(),
                    IconButton(
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 38,
                      ),
                      tooltip: 'Copy address',
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onCopyUrl();
                      },
                      icon: Icon(
                        Icons.copy_rounded,
                        size: 16.5,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 2),
                    TextButton.icon(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        onOpenPrimary();
                      },
                      style: TextButton.styleFrom(
                        backgroundColor: isDark
                            ? const Color(0xFF272422)
                            : const Color(0xFFF1EEE8),
                        foregroundColor: theme.colorScheme.onSurface,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        minimumSize: const Size(0, 36),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      icon: Icon(
                        isMedia
                            ? Icons.play_arrow_rounded
                            : Icons.open_in_new_rounded,
                        size: 14,
                      ),
                      label: Text(
                        (preferNativeApps &&
                                item.openMode != 'browser' &&
                                platformName != null)
                            ? (isMedia ? 'Play' : platformName)
                            : (openInChromeDefault ? 'Chrome' : 'Open'),
                        style: const TextStyle(
                          fontSize: 12.5,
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
      ],
    ),
  ),
);
  }
}

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color? color;

  const _MenuRow({
    required this.icon,
    required this.label,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveColor = color ?? Theme.of(context).colorScheme.onSurface;
    return Row(
      children: [
        Icon(icon, size: 19, color: effectiveColor.withValues(alpha: 0.85)),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: effectiveColor,
          ),
        ),
      ],
    );
  }
}
